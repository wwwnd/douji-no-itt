extends Control
## ゲームの本体の入口(タイトルの「部屋を作る」「部屋に入る」・招待のリンクで来る。RoomScreen.launch)。部屋の画面(scripts/room_screen.gd)→ 章の地図(scripts/run_screen.gd)⇄ 戦いの画面(scripts/battle/battle_screen.gd)
## → 勝ち負け →「次へ」(ごほうび・地図)/「もう一度」(章のはじめから)・「タイトルへ」でタイトル。相棒が出たら知らせてタイトル。
## オープニングとのつなぎで、することは 4 つ(テンプレートの決まり):
##  1. Keys.ensure() を最初に呼ぶ(操作の割り当て)。
##  2. Loading・タイトルの背景と環境音(/root/BootAmbience)は、部屋の画面のあいだは止めない(作者の決定 2026-12-14:部屋はタイトルの延長。
##     背景の 3D の世界・題字・タイトルの曲の上に部屋を出す)。地図・戦いへ幕を閉じるときに fade_out。--local(戦いへ直接)だけ stop_now()。
##     題字が部屋の字に重なるので、BootAmbience に title_dock があれば呼ぶ(題字を小さく上へよける・グラフィックの担当が足す)。
##  3. SaveGame.start_mode("new" / "continue")を見て、始め方を決める(いまは 1 戦だけなので、どちらも部屋の画面から)。
##  4. メニュー(SettingsPanel・in_game = true)の「タイトルに戻る」で res://title.tscn へ、「ゲームを終わる」で保存して終わる。
## 試し用の引数:--server=ws://…(つなぐ先)/--auto=create|join|link と --auto-code=ファイル(自動で部屋を作る・入る・リンクで入る・カードを出す。--room=1234 = 招待のリンクのかわり)/
##   --auto-quit(勝ち負けが出たら終わる)/--local(通信なしで、手もとのルールと自動の相棒で 1 戦)/--shot=ファイル(勝ち負けで画面を撮る)/--shot-battle=ファイル(戦いの途中の画面)/
##   --auto-input=touch|keys(自動の手を、画面へのタッチ・キーボードの入力として送る。クロスプレイの試し)/--device=touch|pc(端末の種類を決め打ち)/
##   --auto-again(勝ち負けのあと「もう一度」を押し、2 戦目が始まったら --shot-again=ファイル を撮って終わる)/--lose(自動の手がわざと負ける。--local なら相棒も)/
##   --auto-stages=n(--auto-again のとき:n 戦目が始まるまで「次へ」「もう一度」と地図を押しつづける)/--stage=戦いの名前(--local のはじめ。chapter_data の BATTLES・"map2" = 2 章の地図)
##   --fresh-cards(はじめての札の説明を全部もう一度出す)/--prologue(試しでも はじめの話を出す。自動の手は 1 行ずつ進める)/--fresh-story(見た話をわすれる)

var settings: SettingsPanel
var _wipe: ScreenWipe     # 画面の切り替わりの幕(scripts/fx/screen_wipe.gd)
var _covered := true
var room: RoomScreen
var battle: BattleScreen
var run_screen: RunScreen
var prologue: Prologue     # はじめの話(1 章の地図の上にかぶせる。scripts/ui/prologue.gd)
var _args := {}
var _round := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if _args.has("auto") or _args.has("local"): Gfx.no_save = true    # 自動の試しは設定を書かない・窓のまま
	if _args.has("fresh-cards") or _args.has("auto"): CardBook.forget()    # はじめての札の説明を全部出す(試しは毎回)
	if _args.has("fresh-story") or _args.has("prologue"): StoryBook.forget()
	Keys.ensure()
	var amb := _amb()
	if amb and _args.has("local"): amb.call("stop_now"); amb = null    # 戦いへ直接入る試しは、いまのまま止める
	Gfx.ensure_loaded(); I18n.set_lang(str(Gfx.settings.lang))   # 画面の字を作る前に言葉を決める
	Gfx.apply(get_tree())                                         # 画質はゲームに入るときに当てる(タイトルでは当てない)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	SaveGame.start_mode = "auto"
	settings = SettingsPanel.new(); settings.in_game = true; add_child(settings)
	settings.title_requested.connect(_to_title)
	settings.quit_requested.connect(_quit)
	get_tree().auto_accept_quit = false       # 窓の×・Alt+F4 でも保存してから終わる
	print("[device] %s %s" % ["touch" if Device.touch() else "pc", get_viewport().get_visible_rect().size])
	add_child(NarrowNotice.new())                   # 縦に細い窓・縦持ち:「横長にしてください」
	_wipe = ScreenWipe.new(); add_child(_wipe)      # はじめは うまった幕から明ける(タイトルの延長のときは幕なし)
	_covered = not (amb and amb.is_on())
	_wipe.set_progress(1.0 if _covered else 0.0)
	if _args.has("local"): _start_local()
	else: _open_room(); _reveal()
	for arg in OS.get_cmdline_user_args():     # 試し用:--game-menu=秒 でメニューを開く/--game-title=秒 でタイトルに戻る
		if arg.begins_with("--game-menu="):
			get_tree().create_timer(float(arg.substr(12))).timeout.connect(settings.toggle)
		if arg.begins_with("--game-title="):
			get_tree().create_timer(float(arg.substr(13))).timeout.connect(_to_title)

## Loading・タイトルの背景と環境音(入口の部品。名前で探して call する)。無い・止まっているときは null
func _amb() -> Node:
	var a := get_node_or_null("/root/BootAmbience")
	return a if a and a.has_method("fade_out") else null

## 題字を小さく上へよける(on)/もどす。BootAmbience に title_dock が無い版では何もしない
func _dock_title(on: bool) -> void:
	var a := _amb()
	if a and a.has_method("title_dock"): a.call("title_dock", on)

func _open_room(note := "") -> void:
	var amb := _amb()
	if amb and not _args.has("local"):     # 部屋はタイトルの延長:背景の世界とタイトルの曲の上に出す(戦いのあとに戻ったときも)
		if not amb.call("is_on"): amb.call("fade_in", 0.6)
		Bgm.play(self, "title")
		_dock_title(true)
	Nest.new_partner()          # 新しい待ち合い:前の相棒の部屋をまぜない(scripts/nest.gd)
	BattleWarm.begin(self)      # 部屋にいるあいだに、戦いのシェーダーを 1 つずつ組み立てておく(ブラウザ版で入るときに止まらない)
	room = RoomScreen.new()
	room.over_title = amb != null
	room.first_notice = note
	room.start_as = RoomScreen.launch
	room.link_code = RoomScreen.launch_code
	if _args.has("auto"):     # 試し:作る側は作る・入る側は数字で入る(--auto-room=link なら招待のリンク)
		room.start_as = "join" if _args["auto"] == "join" else ("link" if _args["auto"] == "link" else "create")
	room.auto = _args.get("auto", "")
	room.auto_code_file = _args.get("auto-code", "")
	room.auto_input = str(_args.get("auto-input", ""))
	room.started.connect(_route)
	room.back_requested.connect(func(note: String): _to_title(note))
	add_child(room); move_child(room, 0)

## 幕でうめる(もう うまっていれば そのまま)/あける
func _cover() -> void:
	if _covered: return
	_covered = true
	await _wipe.cover()

func _reveal() -> void:
	if not _covered: return
	_covered = false
	await _wipe.reveal()

## サーバーの "run"(地図など)か "start"(戦い)で、次の画面へ
func _route(net, seat: int, msg: Dictionary) -> void:
	if msg.get("t", "") == "run": _start_run(net, seat, msg)
	else: _start_battle(net, seat, msg)

## 部屋の画面から地図・戦いへ:タイトルの背景と音を消しながら幕を閉じる
func _leave_title() -> void:
	var amb := _amb()
	if amb and amb.call("is_on"): amb.call("fade_out", 0.6)

func _start_run(net, seat: int, msg: Dictionary) -> void:
	print("[go] run")      # 切り替わりのはじまり(tools/test_web_stall.sh が止まりを測る目印)
	_leave_title()
	await _cover()
	if room: room.queue_free(); room = null
	if battle: battle.queue_free(); battle = null
	if run_screen: run_screen.queue_free(); run_screen = null
	run_screen = RunScreen.new()
	run_screen.auto = _args.has("auto") or _args.has("local")
	run_screen.auto_input = str(_args.get("auto-input", ""))
	run_screen.battle_started.connect(_start_battle)
	run_screen.finished.connect(_battle_done)
	run_screen.menu_requested.connect(settings.toggle)
	add_child(run_screen); move_child(run_screen, 0)
	run_screen.start(net, seat, msg)
	_drop_prologue()
	var auto_any := _args.has("auto") or _args.has("local")
	if Prologue.wanted(msg["run"]) and (_args.has("prologue") or not auto_any):
		_open_prologue()          # 曲はタイトルのまま。読み終えたら地図の曲
	else:
		Bgm.play(self, "explore")      # 地図・ごほうび・休む・店・ふしぎ
	_reveal()
	print("AUTO RUN %s chapter %d" % [msg["run"]["phase"], int(msg["run"]["chapter"])])
	if _args.has("shot-run") and str(msg["run"]["phase"]) == str(_args.get("shot-run-phase", "map")):
		await get_tree().create_timer(1.0).timeout
		if run_screen: get_viewport().get_texture().get_image().save_png(_args["shot-run"])

## はじめの話を地図の上にかぶせる。地図は 2 人が同じマスを押すまで進まないので、読み終えた人は地図で相棒を待つ
func _open_prologue() -> void:
	prologue = Prologue.new()
	prologue.seat = run_screen.seat
	var rs := run_screen
	var was_auto := rs.auto
	rs.auto = false           # 話のあいだは自動の手も止める
	prologue.finished.connect(func(skipped: bool):
		print("AUTO PROLOGUE %s" % ("skip" if skipped else "read"))
		_drop_prologue()
		if is_instance_valid(rs): rs.auto = was_auto
		Bgm.play(self, "explore"))
	add_child(prologue); move_child(prologue, 1)    # 地図(0)の上・メニューと幕の下
	if was_auto: _auto_prologue(prologue)

## 試し:1 行ずつ進める
func _auto_prologue(p: Prologue) -> void:
	while is_instance_valid(p) and not p.is_queued_for_deletion():
		await get_tree().create_timer(0.4).timeout
		if is_instance_valid(p): p.next()

func _drop_prologue() -> void:
	if prologue: prologue.queue_free(); prologue = null

func _start_battle(net, seat: int, msg: Dictionary) -> void:
	print("[go] battle")
	_drop_prologue()
	_leave_title()
	await _cover()
	WebBusy.show(true)                # 幕の裏で止まる間も、右下のマークは回る
	await BattleWarm.finish(self)     # 温め終わっていなければ、残りを幕の裏で
	if room: room.queue_free(); room = null
	if battle: battle.queue_free(); battle = null
	if run_screen: run_screen.queue_free(); run_screen = null
	_round += 1
	battle = BattleScreen.new()
	battle.auto = _args.has("auto") or _args.has("local")
	battle.auto_lose = _args.has("lose")
	battle.auto_input = str(_args.get("auto-input", ""))     # クロスプレイの試し:touch(スマホ)/keys(パソコン)
	battle.finished.connect(_battle_done)
	battle.rematch.connect(_route)
	battle.menu_requested.connect(settings.toggle)
	add_child(battle); move_child(battle, 0)
	await get_tree().process_frame      # 幕の裏で 2 フレームに分ける(作る・置く。ブラウザ版で 1 フレームが長くならない)
	battle.start(net, seat, msg)
	WebBusy.show(false)
	_reveal()
	var st: Dictionary = msg.get("state", {})
	var stage := int(st.get("stage", 1))
	if str(st.get("kind", "")) == "boss": Bgm.play(self, "boss")
	else: Bgm.play(self, "battle")
	print("AUTO STAGE %d round %d chapter %d" % [stage, _round, int(st.get("chapter", 1))])
	if _args.has("auto-again") and _round < int(_args.get("auto-stages", "0")): _watch_result()   # 試し:n 戦目まで進める
	elif _round >= 2 and _args.has("auto-again"): _watch_rematch()
	elif _args.has("auto-quit") or _args.has("shot"): _watch_result()
	if _args.has("shot-battle"):      # 試し:戦いが始まって少しあとの画面
		await get_tree().create_timer(float(_args.get("shot-battle-sec", "2.0"))).timeout
		if battle: get_viewport().get_texture().get_image().save_png(_args["shot-battle"])

func _start_local() -> void:
	var LocalNet := load("res://scripts/battle/local_net.gd")
	var st := str(_args.get("stage", "c2_march" if _args.has("lose") else ""))
	var n = LocalNet.new(int(_args.get("seed", "7")), 0, st, [DollLook.of("tomoshi"), DollLook.of("hariko")])
	n.lose = _args.has("lose")
	n.turn_seconds = RoomScreen.turn_seconds()
	BattleWarm.begin(self)      # 部屋を通らない試しでも、部屋にいるときと同じく先に温める
	while not BattleWarm.is_done(self): await get_tree().process_frame
	_route(n, 0, n.start_msg())

func _watch_result() -> void:
	while battle != null and battle.result_action == "":
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.8).timeout
	if _args.has("shot"):
		get_viewport().get_texture().get_image().save_png(_args["shot"])
	print("AUTO RESULT ", battle.result_action if battle else "none")
	if _args.has("auto-again") and battle and battle.result_action in ["win", "lose"]:
		battle.press_again()     # 2 人とも押すと 2 戦目(_watch_rematch)
		return
	if _args.has("auto-quit"): get_tree().quit(0 if battle and battle.result_action in ["win", "lose"] else 1)

## 試し:2 戦目が始まったら少し待って撮り、終わる
func _watch_rematch() -> void:
	await get_tree().create_timer(2.5).timeout
	if _args.has("shot-again") and battle: get_viewport().get_texture().get_image().save_png(_args["shot-again"])
	print("AUTO REMATCH START round %d turn %d stage %d chapter %d" % [_round, battle.turn if battle else -1, int(battle.state.get("stage", 0)) if battle else -1, int(battle.state.get("chapter", 0)) if battle else -1])
	if _args.has("auto-quit"): get_tree().quit(0 if battle and battle.result_action == "" else 1)

func _battle_done(_action: String) -> void:
	var note := battle.leave_note if battle else (run_screen.leave_note if run_screen else "")
	await _cover()
	_drop_prologue()
	if battle: battle.queue_free(); battle = null
	if run_screen: run_screen.queue_free(); run_screen = null
	_to_title(note)      # 「タイトルへ」も、相棒が出た・時間切れも タイトルへ(知らせはタイトルに出る。部屋を作る・入るはそこから)

func _save() -> void:
	SaveGame.write({"version": 1})     # いまは 1 戦だけ(持ちこす物はまだ無い)

func _to_title(note := "") -> void:
	_save()
	preload("res://scripts/title.gd").notice = note
	var amb := _amb()
	if room and amb and amb.call("is_on"):      # 部屋から:タイトルの延長なので、幕も曲の切りかえもなしで戻る
		_dock_title(false)
		preload("res://scripts/title.gd").skip_intro = true
		get_tree().auto_accept_quit = true
		get_tree().change_scene_to_file("res://title.tscn")
		return
	Bgm.stop(self)
	await _cover()
	get_tree().auto_accept_quit = true
	get_tree().change_scene_to_file("res://title.tscn")

func _quit() -> void:
	_save()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: _quit()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		settings.toggle()
		get_viewport().set_input_as_handled()

extends Control
## ゲームの本体の入口(タイトルの「部屋を作る」「部屋に入る」・招待のリンクで来る。scripts/handoff.gd)。部屋の画面(scripts/room_screen.gd)→ 章の地図(scripts/run_screen.gd)⇄ 戦いの画面(scripts/battle/battle_screen.gd)
## → 勝ち負け →「次へ」(ごほうび・地図)/「もう一度」(章のはじめから)・「タイトルへ」でタイトル。相棒が出たら知らせてタイトル。
## オープニングとのつなぎで、することは 3 つ(テンプレートの決まり):
##  1. Keys.ensure() を最初に呼ぶ(操作の割り当て)。
##  2. Loading・タイトルの背景と環境音(/root/BootAmbience)は、部屋の画面のあいだは止めない(作者の決定 2026-12-14:部屋はタイトルの延長。
##     背景の 3D の世界・題字・タイトルの曲の上に部屋を出す)。地図・戦いへ幕を閉じるときに fade_out。--local(戦いへ直接)だけ stop_now()。
##     題字が部屋の字に重なるので、BootAmbience に title_dock があれば呼ぶ(題字を小さく上へよける・グラフィックの担当が足す)。
##  3. メニュー(SettingsPanel・in_game = true)の「タイトルに戻る」で res://title.tscn へ、「ゲームを終わる」で終わる(続きは 2 人のセーブ scripts/pair_save.gd が地図などに来るたびに残す)。
## 作者の手もとの試し(--local など)の引数は scripts/dev_args.gd、その動きは scripts/dev_driver.gd(引数があるときだけ足す)。

const Dev := preload("res://scripts/dev_args.gd")
const Handoff := preload("res://scripts/handoff.gd")
const DevDriver := preload("res://scripts/dev_driver.gd")
const BattleBot := preload("res://scripts/battle/battle_bot.gd")
const T := preload("res://scripts/ui/battle_theme.gd")

var settings: SettingsPanel
var _wipe: ScreenWipe     # 画面の切り替わりの幕(scripts/fx/screen_wipe.gd)
var _covered := true
var room: RoomScreen
var battle: BattleScreen
var run_screen: RunScreen
var prologue: Prologue     # はじめの話(1 章の地図の上にかぶせる。scripts/ui/prologue.gd)
var _dev: DevDriver          # 試しのときだけ(null = ふつうに遊ぶ)

func _ready() -> void:
	if Dev.auto(): Gfx.no_save = true    # 自動の試しは設定を書かない・窓のまま
	if Dev.has("fresh-cards") or Dev.has("auto"): CardBook.forget()    # はじめての札の説明を全部出す(試しは毎回)
	if Dev.has("fresh-story") or Dev.has("prologue"): StoryBook.forget()
	Keys.ensure()
	var amb := _amb()
	if amb and Dev.has("local"): amb.call("stop_now"); amb = null    # 戦いへ直接入る試しは、いまのまま止める
	Gfx.ensure_loaded(); I18n.set_lang(str(Gfx.settings.lang))   # 画面の字を作る前に言葉を決める
	Gfx.apply(get_tree())                                         # 画質はゲームに入るときに当てる(タイトルでは当てない)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	settings = SettingsPanel.new(); settings.in_game = true; add_child(settings)
	settings.title_requested.connect(_to_title)
	settings.quit_requested.connect(get_tree().quit)
	get_tree().auto_accept_quit = false       # 窓の×・Alt+F4 は _notification で終わる
	print("[device] %s %s" % ["touch" if Device.touch() else "pc", get_viewport().get_visible_rect().size])
	add_child(NarrowNotice.new())                   # 縦に細い窓・縦持ち:「横長にしてください」
	_wipe = ScreenWipe.new(); add_child(_wipe)      # はじめは うまった幕から明ける(タイトルの延長のときは幕なし)
	_covered = not (amb and amb.is_on())
	_wipe.set_progress(1.0 if _covered else 0.0)
	if not OS.get_cmdline_user_args().is_empty():
		_dev = DevDriver.new()
		_dev.menu_wanted.connect(settings.toggle)
		_dev.title_wanted.connect(_to_title)
		add_child(_dev)
	if Dev.has("local"): _start_local()
	else: _open_room(); _reveal()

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
	var over := amb != null and not Dev.has("local")
	if over:     # 部屋はタイトルの延長:背景の世界とタイトルの曲の上に出す(戦いのあとに戻ったときも)
		if not amb.call("is_on"): amb.call("fade_in", 0.6)
		Bgm.play(self, "title")
	Nest.new_partner()          # 新しい待ち合い:前の相棒の部屋をまぜない(scripts/nest.gd)
	BattleWarm.begin(self)      # 部屋にいるあいだに、戦いのシェーダーを 1 つずつ組み立てておく(ブラウザ版で入るときに止まらない)
	room = RoomScreen.new()
	room.over_title = amb != null
	room.first_notice = note
	room.start_as = Handoff.join_how
	room.link_code = Handoff.invite_code
	if Dev.has("auto"):     # 試し:作る側は作る・入る側は数字で入る(--auto=link なら招待のリンク)
		room.start_as = Dev.value("auto") if Dev.value("auto") in ["join", "link"] else "create"
	room.auto = Dev.value("auto")
	room.auto_code_file = Dev.value("auto-code")
	room.started.connect(_route)
	room.back_requested.connect(func(note: String): _to_title(note))
	# 作った部屋は はじめ見せずに数フレーム待つ(右下に「通信中…」)。字・枠・幕の組み立てを ここで済ませてから、題字の動きと部屋を いっしょに出す
	# (作者 2026-12-16「押した瞬間ラグい・通信中を出して その間に準備してから動き出すように」)
	WebBusy.show(true)
	var r := room
	r.modulate.a = 0.0
	add_child(r); move_child(r, 0)
	for i in T.ROOM_SETTLE_FRAMES: await get_tree().process_frame
	if not is_instance_valid(r) or not r.is_inside_tree(): return
	WebBusy.show(r.mode == RoomScreen.Mode.CONNECTING)    # つないでいる間は そのまま回す(room_screen.gd が つながったら消す)
	if over: _dock_title(true)
	create_tween().tween_property(r, "modulate:a", 1.0, T.ROOM_IN_SEC)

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
	_leave_title()
	await _cover()
	if room: room.queue_free(); room = null
	if battle: battle.queue_free(); battle = null
	if run_screen: run_screen.queue_free(); run_screen = null
	run_screen = RunScreen.new()
	run_screen.auto = Dev.auto()
	run_screen.battle_started.connect(_start_battle)
	run_screen.finished.connect(_battle_done)
	run_screen.menu_requested.connect(settings.toggle)
	add_child(run_screen); move_child(run_screen, 0)
	run_screen.start(net, seat, msg)
	_drop_prologue()
	if Prologue.wanted(msg["run"]) and (Dev.has("prologue") or not Dev.auto()):
		_open_prologue()          # 曲はタイトルのまま。読み終えたら地図の曲
	else:
		Bgm.play(self, "explore")      # 地図・ごほうび・休む・店・ふしぎ
	_reveal()

## はじめの話を地図の上にかぶせる。地図は 2 人が同じマスを押すまで進まないので、読み終えた人は地図で相棒を待つ
func _open_prologue() -> void:
	prologue = Prologue.new()
	prologue.seat = run_screen.seat
	var rs := run_screen
	var was_auto := rs.auto
	rs.auto = false           # 話のあいだは自動の手も止める
	prologue.finished.connect(func(_skipped: bool):
		_drop_prologue()
		if is_instance_valid(rs): rs.auto = was_auto
		Bgm.play(self, "explore"))
	add_child(prologue); move_child(prologue, 1)    # 地図(0)の上・メニューと幕の下
	if was_auto and _dev: _dev.read_prologue(prologue)

func _drop_prologue() -> void:
	if prologue: prologue.queue_free(); prologue = null

func _start_battle(net, seat: int, msg: Dictionary) -> void:
	_drop_prologue()
	_leave_title()
	await _cover()
	WebBusy.show(true)                # 幕の裏で止まる間も、右下のマークは回る
	await BattleWarm.finish(self)     # 温め終わっていなければ、残りを幕の裏で
	if room: room.queue_free(); room = null
	if battle: battle.queue_free(); battle = null
	if run_screen: run_screen.queue_free(); run_screen = null
	battle = BattleScreen.new()
	if Dev.auto(): battle.add_child(BattleBot.new(battle, Dev.has("lose")))    # 試し:自動の手(scripts/battle/battle_bot.gd)
	battle.finished.connect(_battle_done)
	battle.rematch.connect(_route)
	battle.menu_requested.connect(settings.toggle)
	add_child(battle); move_child(battle, 0)
	await get_tree().process_frame      # 幕の裏で 2 フレームに分ける(作る・置く。ブラウザ版で 1 フレームが長くならない)
	battle.start(net, seat, msg)
	WebBusy.show(false)
	_reveal()
	var st: Dictionary = msg.get("state", {})
	if str(st.get("kind", "")) == "boss": Bgm.play(self, "boss")
	else: Bgm.play(self, "battle")
	if _dev: _dev.battle_started(battle)

func _start_local() -> void:
	var LocalNet := load("res://scripts/battle/local_net.gd")
	var st := Dev.value("stage", "c2_march" if Dev.has("lose") else "")
	var n = LocalNet.new(int(Dev.value("seed", "7")), 0, st, [DollLook.of("tomoshi"), DollLook.of("hariko")])
	n.lose = Dev.has("lose")
	n.turn_seconds = RoomScreen.turn_seconds()
	BattleWarm.begin(self)      # 部屋を通らない試しでも、部屋にいるときと同じく先に温める
	while not BattleWarm.is_done(self): await get_tree().process_frame
	_route(n, 0, n.start_msg())

func _battle_done(_action: String) -> void:
	var note := battle.leave_note if battle else (run_screen.leave_note if run_screen else "")
	await _cover()
	_drop_prologue()
	if battle: battle.queue_free(); battle = null
	if run_screen: run_screen.queue_free(); run_screen = null
	_to_title(note)      # 「タイトルへ」も、相棒が出た・時間切れも タイトルへ(知らせはタイトルに出る。部屋を作る・入るはそこから)

func _to_title(note := "") -> void:
	Handoff.title_notice = note
	var amb := _amb()
	if room and amb and amb.call("is_on"):      # 部屋から:タイトルの延長なので、幕も曲の切りかえもなしで戻る
		_dock_title(false)
		Handoff.title_skip_intro = true
		get_tree().auto_accept_quit = true
		get_tree().change_scene_to_file("res://title.tscn")
		return
	Bgm.stop(self)
	await _cover()
	get_tree().auto_accept_quit = true
	get_tree().change_scene_to_file("res://title.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: get_tree().quit()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		settings.toggle()
		get_viewport().set_input_as_handled()

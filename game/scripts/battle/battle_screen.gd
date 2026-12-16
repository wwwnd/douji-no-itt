extends Control
class_name BattleScreen
## 戦いの画面 — 案 2「タロットの扇」(docs/設計図/画面とボタン.md)。サーバーが正:選んだカードを送り、届いた {state, events} を見せるだけ。
##  まん中:3D の盤(横いっぱい。マスをタップしてねらう)/下のまん中:手札の扇/右下のはし:決定(決めたあとは「取り消す」)/
##  左下:↶ 戻す・山札/上:左に自分(顔・HP・力のランタン)とその下に「見える物・相棒に聞く物」、まん中にステージと残り秒、右に相棒とメニュー。
##  見える情報は 2 人で分ける(rules/seat_view.gd。サーバーが席ごとに送る):ランタ = 予告のマス/ツムギ = 次のダメージ・ねらう人・ほつれ。
##  見えない所は「?」。相棒の札は見えない(「選んでいる…」「✓ 決めた」だけ)。
##  盤の上(世界の UI):敵の頭の上に HP と次のダメージ(とねらう人・ほつれ)、予告のマスに敵の種類ごとの形の印、
##  自分の立つマスが予告なら受けるダメージの数。窓(勝ち負け・つながらない・山札)は大きなタロットの札。
## net は net/net_client.gd(本番)か scripts/battle/local_net.gd(通信なしの試し)。どちらも poll()・send_plays()・send_preview()・seat を持つ。
## 色・大きさ・置き方の数字は scripts/ui/battle_theme.gd(T)。盤の 3D は board_view.gd(公開の関数だけ使う)。

signal finished(action: String)     # "title"(タイトルへ)/"room"(相棒が出た・部屋が閉じた → 部屋の画面。わけは leave_note)
signal rematch(net, seat: int, msg: Dictionary)   # 2 人とも「次へ」/「もう一度」→ 同じ部屋の次の "run"(ごほうび・地図)
signal menu_requested

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const Setup := preload("res://rules/battle_setup.gd")
const NetData := preload("res://net/net_data.gd")
const EnemyAI := preload("res://rules/enemy_ai.gd")
const AutoPlayer := preload("res://scripts/battle/auto_player.gd")
const PIXEL_SHADER := preload("res://shaders/battle_pixel.gdshader")
const BC := preload("res://scripts/battle/board_config.gd")

const DIR_NAME := {Vector2i.UP: "上", Vector2i.DOWN: "下", Vector2i.LEFT: "左", Vector2i.RIGHT: "右"}
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const Layout := preload("res://scripts/battle/battle_layout.gd")
const Hud := preload("res://scripts/battle/battle_hud.gd")
const Events := preload("res://scripts/battle/battle_events.gd")
const Ending := preload("res://scripts/battle/battle_end.gd")
const Auto := preload("res://scripts/battle/battle_auto.gd")
const Widgets := preload("res://scripts/battle/battle_widgets.gd")
const Face := Widgets.Face
const Bar := Widgets.Bar
const Lanterns := Widgets.Lanterns
const CardTop := Widgets.CardTop
const TarotCard := Widgets.TarotCard
const HitEdge := Widgets.HitEdge
const WorldUiScript := preload("res://scripts/battle/battle_world_ui.gd")
const WorldUi := WorldUiScript.WorldUi

var net
var seat := 0
var state := {}            # 見せている状態(できごとの途中は少しずつ書きかえる)
var turn := 1
var turn_seconds := float(Data.TURN_SECONDS)   # この部屋の 1 ターンの秒(部屋を作った人が決める)
var seconds_left := float(Data.TURN_SECONDS)
var decided := [false, false]
var busy := false          # できごとを見せている間
var plays := []            # 選んだカード [{card, dir?, target?, idx}](idx = 手札の何枚目)
var pending := {}          # 向き・ねらいを待っているカード {card, idx, need: "dir"/"target"/"shift_dir", target?}
var partner_n := 0         # 相棒が選んでいる枚数(札は見えない)
var auto := false          # 自動の手(試し)
var auto_lose := false     # 自動の手を「わざと負ける」に(--lose)
var auto_input := ""       # 自動の手の入れ方(--auto-input):"" = 関数を呼ぶ・"touch" = 画面にタッチを送る・"keys" = キーボードを送る(クロスプレイの試し)
var auto_inputs := 0       # 送った入力の数・効かなくて関数で代わりにした数(試しが見る)
var auto_fallbacks := 0
var leave_note := ""       # 部屋の画面に出す知らせ(相棒が出た など)
var again_sent := false
var _rematch_msg := {}
var auto_delay := 0.25
var log_lines: Array[String] = []
var result_action := ""    # 試し用:勝ち負けの画面が出たら "win"/"lose"
var _queue := []           # 見せている間に届いたメッセージ
var _auto_busy := false
var _closed_why := ""
var _warned := -1          # 残り秒の知らせを出した秒(10・5)
var _ticked := -1          # 残り秒の時計の音(tick)を鳴らした秒
var _timeout_note := 0.0   # 「時間切れ」を出している残り秒
var _hit_times: Array[float] = []   # 画面のふちを出した時刻(1 秒 2 回まで)
var _fan_k := 0.0          # 扇の下げ具合(0 = ふつう・1 = マスを選ぶあいだ)
var _text_scale := -1.0
var _strong_marks := false
var cursor := Vector2i(-1, -1)   # パソコン:キー(矢印・WASD)かマウスで選んでいるマス(Enter/Space・クリックで決める)
var _hover_card := -1            # パソコン:マウスが乗っている札
var _hold_n := 0                 # 札の長押し:押すたびに増やし、時間がたっても同じなら説明を出す
var _hold_from := Vector2.ZERO
var _long_fired := false         # 長押しで説明を出した札は、指をはなしても選ばない
var lbl_keys: Label              # パソコン:画面のすみのキーの案内(タッチの端末では出さない)

# 部品
var board: BoardView
var view: TextureRect
var hud: Control
var me_face: Face; var lbl_me: Label; var me_hp: Bar; var lbl_me_hp: Label; var lanterns: Lanterns; var lbl_energy: Label; var lbl_block: Label
var mate_face: Face; var lbl_partner: Label; var mate_hp: Bar; var lbl_mate_hp: Label; var lbl_mate_state: Label
var lbl_timer: Label; var timer_bar: Bar; var lbl_timer_note: Label; var lbl_stage: Label
var info_box: VBoxContainer; var lbl_talk: Label; var lbl_see: Label; var lbl_unknown: Label; var lbl_ask: Label; var info_plate: Panel
var banner: Label
var timer_plate: Panel; var banner_plate: Panel; var note_plate: Panel   # 上の字の下地(奥の列の敵の頭が字にかかっても読める)
var lbl_hint: Label; var lbl_steps: Label; var hint_box: VBoxContainer
var world: WorldUi
var cards: Array[Button] = []
var btn_decide: Button; var btn_undo: Button; var btn_deck: Button; var btn_menu: Button
var deck_card: TarotCard
var floats: Control
var hit_edge: HitEdge
var result_layer: Control; var result_card: TarotCard; var lbl_result: Label; var lbl_result_sub: Label
var btn_again: Button; var btn_title: Button
var wait_layer: Control; var wait_card: TarotCard; var btn_wait_leave: Button; var btn_wait_ok: Button
var _wait_until := -1.0
var new_layer: Control; var new_card: TarotCard; var btn_new_ok: Button   # はじめて手札に出た札の説明の窓
var new_face: Button       # その窓の左にそえる札の顔
var _new_queue: Array = []
var new_shown: Array = []   # 試し用:出した説明の窓(札の名前)
var _banner_tw: Tween
var _reconnect_at := 0.0
var _reconnect_until := -1.0

func _ready() -> void:
	_use_text_size()
	board = BoardView.new()
	add_child(board)
	view = TextureRect.new()
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new(); mat.shader = PIXEL_SHADER
	mat.set_shader_parameter("sky_top", T.C_SKY_TOP); mat.set_shader_parameter("sky_mid", T.C_SKY_MID)
	mat.set_shader_parameter("sky_low", T.C_SKY_LOW); mat.set_shader_parameter("levels", BC.COLOR_LEVELS)
	mat.set_shader_parameter("dither", BC.DITHER); mat.set_shader_parameter("saturation", BC.SATURATION)
	mat.set_shader_parameter("vignette", BC.VIGNETTE)
	view.texture = board.set_post(mat)      # 仕上げはドットの大きさで描く(board_view.gd)。演出(色がもどる・ゆれ)は盤が仕上げに入れる
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_on_view_input)
	add_child(view)
	world = WorldUi.new(); world.screen = self; world.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(world)
	_build_hud()
	_build_hand()
	floats = Control.new(); floats.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(floats)
	hit_edge = HitEdge.new(); hit_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(hit_edge)
	_build_deck()
	_build_wait()
	_build_result()
	_build_new()
	get_viewport().size_changed.connect(_layout)
	_layout()

## 戦いを始める。msg = サーバーの "start" か "state"
func start(n, my_seat: int, msg: Dictionary) -> void:
	net = n; seat = my_seat
	_queue = msg.get("_queue", [])
	_apply_state_msg(msg)
	board.intro()            # マスが下から上がる・人形が立つ
	_log("戦いが始まった。あなたは %s" % _doll_name(seat))
	_show_banner(tr("ターン %d") % turn)

static func reduce_motion() -> bool:
	return bool(Gfx.settings.get("reduce_motion", false))

func _use_text_size() -> void:
	T.use_text_size(str(Gfx.settings.get("text_size", "small")))
	_text_scale = T.font_scale

# ---- 置き方と部品を作る(battle_layout.gd)----
func _layout() -> void: Layout._layout(self)
func _fan_bottom() -> float: return Layout._fan_bottom(self)
func _layout_fan() -> void: Layout._layout_fan(self)
func _build_hud() -> void: Layout._build_hud(self)
func _build_hand() -> void: Layout._build_hand(self)
func _build_deck() -> void: Layout._build_deck(self)
func _build_wait() -> void: Layout._build_wait(self)
func _build_result() -> void: Layout._build_result(self)
func _build_new() -> void: Layout._build_new(self)
func _check_new_cards() -> void: Layout._check_new_cards(self)
func _show_new() -> void: Layout._show_new(self)
func press_new_ok() -> void: Layout.press_new_ok(self)

# ---- 押せる物の一覧(点検のテストが使う) ----
func tappables() -> Array:
	if new_layer.visible:
		return [btn_new_ok]
	if result_layer.visible:
		return [btn_again, btn_title]
	if wait_layer.visible:
		return [btn_wait_leave, btn_wait_ok]
	var out := []
	for c in fan_cards(): out.append(c)
	out.append_array([btn_decide, btn_undo, btn_deck, btn_menu])
	return out

## いま押せる扇の札(マスを選ぶあいだは扇を下げてうすくし、押せない。やめるのは ↶ 戻す)
func fan_cards() -> Array:
	var out := []
	for c in cards:
		if c.visible and c.mouse_filter != Control.MOUSE_FILTER_IGNORE: out.append(c)
	return out

# ---- 毎フレーム ----
func _process(dt: float) -> void:
	if not is_equal_approx(_text_scale, T.TEXT_SIZES.get(str(Gfx.settings.get("text_size", "small")), 1.0)):
		_use_text_size(); T.refont(self); _layout(); _refresh()
	if _strong_marks != bool(Gfx.settings.get("strong_marks", false)):      # 設定「予告の模様を濃く」はすぐ盤に
		_strong_marks = not _strong_marks; _refresh()
	var want := 1.0 if not pending.is_empty() and can_choose() else 0.0
	if not is_equal_approx(_fan_k, want):
		_fan_k = want if reduce_motion() else move_toward(_fan_k, want, dt / 0.15)
		_layout_fan()
		for c in cards: c.modulate.a = lerpf(c.modulate.a, _card_alpha(), 1.0) if c.visible else 1.0
	world.queue_redraw()
	if _wait_until > 0.0 and wait_layer.visible:
		wait_card.body.text = _wait_text()
	if net == null: return
	if not busy and state.get("result", "") == "" and timed():
		seconds_left = maxf(0.0, seconds_left - dt)
		_refresh_timer()
	if _timeout_note > 0.0:
		_timeout_note -= dt
		if _timeout_note <= 0.0: lbl_timer_note.text = ""
	if note_plate.visible != (lbl_timer_note.text != "") or note_plate.get_meta("t", "") != lbl_timer_note.text:
		_hug_plate(lbl_timer_note, note_plate)
	for msg in net.poll():
		if _rematch_msg.is_empty() and not (busy and msg["t"] in ["turn", "state", "start", "run"]): _handle(msg)
		else: _queue.append(msg)
	if not busy and not _queue.is_empty() and _rematch_msg.is_empty():
		_handle(_queue.pop_front())
	if not _rematch_msg.is_empty():     # 2 戦目:あとに届いた分は次の画面へ渡す
		var m := _rematch_msg
		m["_queue"] = _queue.duplicate()
		var n = net
		net = null; _queue.clear(); _rematch_msg = {}
		rematch.emit(n, seat, m)
		return
	if net.has_method("is_closed") and net.is_closed() and state.get("result", "") == "" and _closed_why == "":
		_lost_connection()
	if auto and not busy and not _auto_busy: _auto_step()

func _handle(msg: Dictionary) -> void:
	match msg["t"]:
		"start", "state", "run":
			if msg["t"] in ["start", "run"] and result_action != "":   # もう一度:同じ部屋の 2 戦目(_process で次の画面へ)
				_rematch_msg = msg
				return
			if msg["t"] == "run": return
			_apply_state_msg(msg)
		"again":
			if msg["seat"] != seat and result_action != "":
				lbl_result_sub.text = tr("相棒は「%s」を押した") % tr(_again_word())
				_log("相棒は「%s」を押した" % _again_word())
		"turn":
			_play_turn(msg)
		"decided":
			if msg["turn"] == turn: decided[msg["seat"]] = true
			if msg["seat"] != seat:
				_log("相棒が決めた")
				Sfx.play(self, "partner_decide")
			_refresh()
		"undecided":
			if msg["turn"] == turn: decided[msg["seat"]] = false
			_refresh()
		"preview":
			if msg["seat"] != seat: partner_n = int(msg.get("n", 0)); _refresh()
		"partner":
			if msg["status"] == "left": _show_wait(tr("%s との つながりが切れました。\nつなぎ直すのを待っています…") % tr(_doll_name(1 - seat)), NetData.REJOIN_SECONDS)
			else:
				wait_layer.visible = false; _wait_until = -1.0
				_show_banner(tr("相棒がもどった"))
		"closed":
			_closed_why = str(msg.get("why", ""))
			wait_layer.visible = false
			if result_action in ["win", "lose"]: _partner_gone()
			else: _show_result("closed")
		"room":
			pass
		"error":
			_log(tr("サーバー:%s") % str(msg.get("why", "")))

func _apply_state_msg(msg: Dictionary) -> void:
	state = msg["state"]
	for e in state["enemies"]:     # ツムギには予告のマスが来ない(見えない = 空)
		if not e.has("intent"): e["intent"] = []
	turn = int(msg.get("turn", state.get("turn", 1)))
	turn_seconds = float(msg.get("turn_seconds", turn_seconds))
	seconds_left = float(msg.get("seconds_left", turn_seconds))
	decided = msg.get("decided", [false, false]).duplicate()
	plays.clear(); pending.clear(); partner_n = 0
	_warned = -1; _ticked = -1
	if board.set_state(state): _layout()     # 敵の頭の高さが分かったら盤を置き直す(奥の敵が見切れない)
	_refresh()
	if state.get("result", "") != "": _show_result(state["result"])
	else: _check_new_cards()

# ---- 選ぶ(タップ) ----
func _me() -> Dictionary:
	return state["players"][seat]

func can_choose() -> bool:
	return net != null and not busy and not (new_layer != null and new_layer.visible) and state.get("result", "") == "" and not decided[seat] and _me()["hp"] > 0

func _energy_left() -> int:
	var e: int = _me()["energy"]
	for p in plays: e -= Data.card(p["card"])["cost"]
	if not pending.is_empty(): e -= Data.card(pending["card"])["cost"]
	return e

func _used(i: int) -> bool:
	if not pending.is_empty() and pending["idx"] == i: return true
	for p in plays: if p["idx"] == i: return true
	return false

## 手札の何枚目 → 選んだ順(1 から)
func _order() -> Dictionary:
	var order := {}
	for n in plays.size(): order[plays[n]["idx"]] = n + 1
	if not pending.is_empty(): order[pending["idx"]] = plays.size() + 1
	return order

func tap_card(i: int) -> void:
	if _long_fired:
		_long_fired = false; return
	if not can_choose(): return
	var hand: Array = _me()["hand"]
	if i >= hand.size(): return
	if not pending.is_empty() and pending["idx"] == i:
		pending.clear()                     # もう一度で外す
		Sfx.play(self, "card_unselect")
	elif _used(i):
		for k in plays.size():
			if plays[k]["idx"] == i: plays.remove_at(k); break
		Sfx.play(self, "card_unselect")
	else:
		pending.clear()                     # ほかのカードの向き待ちはやめる
		var card: String = hand[i]
		if _energy_left() < Data.card(card)["cost"]: return
		var kind: String = Data.card(card)["kind"]
		var p := {"card": card, "idx": i}
		match kind:
			"move": pending = {"card": card, "idx": i, "need": "dir"}
			"attack", "shift":
				var alive := _alive_enemies()
				if alive.size() == 1:
					p["target"] = alive[0]
					if kind == "shift": pending = {"card": card, "idx": i, "need": "shift_dir", "target": alive[0]}
				elif alive.size() > 1:
					pending = {"card": card, "idx": i, "need": "target"}
				else: return
		if pending.is_empty(): plays.append(p)
		Sfx.play(self, "card_select")
	_changed()

func tap_tile(t: Vector2i) -> void:
	if not can_choose() or pending.is_empty(): return
	var choices := _choices()
	if not choices.has(t):
		# ずらすの向きを待つあいだに ほかの敵を押したら、その敵に選び直す(作者 2026-12-15「戻すを押すまで選び直せない」)
		var other := _enemy_at(t)
		if pending["need"] == "shift_dir" and other >= 0 and other != int(pending["target"]) and _alive_enemies().has(other):
			pending["target"] = other
			Sfx.play(self, "ui_tap")
			_changed()
		return
	match pending["need"]:
		"dir":
			plays.append({"card": pending["card"], "idx": pending["idx"], "dir": t - _planned_pos(seat, plays)})
			pending.clear()
		"target":
			var k := _enemy_at(t)
			if Data.card(pending["card"])["kind"] == "shift":
				pending["need"] = "shift_dir"; pending["target"] = k
			else:
				plays.append({"card": pending["card"], "idx": pending["idx"], "target": k})
				pending.clear()
		"shift_dir":
			var c := _intent_center(pending["target"])
			plays.append({"card": pending["card"], "idx": pending["idx"], "target": pending["target"], "dir": t - c})
			pending.clear()
	Sfx.play(self, "ui_tap")
	_changed()

## ↶ 戻す:選びかけの札をやめる → なければ最後に選んだ札を 1 つ戻す
func press_undo() -> void:
	if not can_choose(): return
	if pending.is_empty() and plays.is_empty(): return
	if not pending.is_empty(): pending.clear()
	elif not plays.is_empty(): plays.pop_back()
	Sfx.play(self, "ui_back")
	_changed()

## 決定(右下)。決めたあと相棒を待つあいだは「取り消す」(サーバーに unselect)
func press_decide() -> void:
	if decided[seat] and not busy and state.get("result", "") == "" and net != null:
		if net.has_method("send_unselect"):
			net.send_unselect(turn)
			decided[seat] = false
			Sfx.play(self, "ui_back")
			_log("決定を取り消した")
			_changed()
		return
	if not can_choose(): return
	pending.clear()
	net.send_plays(turn, _wire_plays(plays))
	decided[seat] = true
	Sfx.play(self, "card_decide")
	_log("決定した(%d 枚)" % plays.size())
	_refresh()

## 相棒には「選んでいる」ことと枚数だけ送る(札は見せない)
func _changed() -> void:
	if net: net.send_preview(plays.size() + (0 if pending.is_empty() else 1))
	_refresh()

static func _wire_plays(ps: Array) -> Array:
	var out := []
	for p in ps:
		var w := {"card": p["card"]}
		if p.has("dir"): w["dir"] = p["dir"]
		if p.has("target"): w["target"] = p["target"]
		out.append(w)
	return out

## いま選べるマス
func _choices() -> Array:
	var out := []
	if pending.is_empty(): return out
	match pending["need"]:
		"dir":
			var pos := _planned_pos(seat, plays)
			for d in DIRS:
				var n: Vector2i = pos + d
				if EnemyAI.inside(n) and _enemy_at(n) < 0: out.append(n)
		"target":
			for k in _alive_enemies(): out.append(state["enemies"][k]["pos"])
		"shift_dir":
			var c := _intent_center(pending["target"])
			for d in DIRS:
				if EnemyAI.inside(c + d): out.append(c + d)
	return out

func _alive_enemies() -> Array:
	var out := []
	for k in state["enemies"].size():
		if state["enemies"][k]["hp"] > 0: out.append(k)
	return out

func _enemy_at(t: Vector2i) -> int:
	return EnemyAI.enemy_at(state, t) if not state.is_empty() else -1

func _intent_center(k: int) -> Vector2i:
	var tiles: Array = state["enemies"][k]["intent"]
	if tiles.is_empty(): return state["enemies"][k]["pos"]
	var s := Vector2.ZERO
	for t in tiles: s += Vector2(t)
	s /= tiles.size()
	return Vector2i(roundi(s.x), roundi(s.y))

## 歩くカードを順に当てたあとの場所(盤の外と敵のマスには入れない)
func _planned_pos(who: int, ps: Array) -> Vector2i:
	var pos: Vector2i = state["players"][who]["pos"]
	for p in ps:
		if Data.card(p["card"])["kind"] != "move" or not p.has("dir"): continue
		for k in Data.card(p["card"])["steps"]:
			var n: Vector2i = pos + p["dir"]
			if EnemyAI.inside(n) and _enemy_at(n) < 0: pos = n
	return pos

## そのマスに立つと敵の一撃で受けるダメージ(予告に入っている敵の合計)。数が見えない(ランタ)なら -1
func intent_damage_at(t: Vector2i) -> int:
	var dmg := 0
	for e in state["enemies"]:
		if e["hp"] > 0 and e["intent"].has(t):
			if not e.has("dmg"): return -1
			dmg += int(e["dmg"])
	return dmg

## 敵の頭の札の 2 行目:ツムギは「次 8→あなた」(ねらいなし は「→どこか」・ためている「ため あと 1」・将軍「ねじを巻く」)/ランタ(数が見えない)は「次 ?」
func next_text(e: Dictionary) -> String:
	if not e.has("dmg"): return tr("次 ?")
	if e.get("winding", false): return tr("ねじを巻く")
	if int(e.get("wait", 0)) > 0: return tr("ため あと %d") % int(e["wait"])
	var aim: int = e.get("aim", -1)
	var who := tr("どこか") if aim < 0 else (tr("あなた") if aim == seat else tr("相棒"))
	return tr("次 %d→%s") % [int(e["dmg"]), who]

## 敵の予告の模様(盤の しま 0 / 格子 1)と形の印(rules/data の ENEMIES の mark・shape)。種類で決める(番号ではない)
static func mark_of(e: Dictionary) -> int:
	return int(Data.ENEMIES[e["kind"]].get("mark", 0))

static func shape_of(e: Dictionary) -> String:
	return str(Data.ENEMIES[e["kind"]].get("shape", "circle"))

## ツムギだけ:頭の札の 3 行目(ねじまで あと n)
func wind_text(e: Dictionary) -> String:
	if not e.has("wind_in") or e.get("winding", false) or int(e["wind_in"]) < 0: return ""
	return tr("ねじまで あと %d") % int(e["wind_in"])

## このステージは時間を数えるか(サーバーの turn_seconds が 0 = 練習:時間なし)
func timed() -> bool:
	return turn_seconds > 0.0

## 勝ち負けのあとのボタンの字:勝てば「次へ」(ごほうび)、負けは「もう一度」(この章のはじめから)
func _again_word() -> String:
	return "次へ" if state.get("result", "") == "win" else "もう一度"

func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var t := board.tile_at(e.position, size)
		if t.x >= 0: tap_tile(t)
	elif e is InputEventMouseMotion and not pending.is_empty():     # パソコン:選べるマスに乗ると枠(キーの枠と同じ)
		var t := board.tile_at(e.position, size)
		var c := t if _choices().has(t) else Vector2i(-1, -1)
		if c != cursor: cursor = c; view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if c.x >= 0 else Control.CURSOR_ARROW
	# ホイールは何もしない(盤を回したり近づけたりしない)

## ---- パソコン:マウスの右クリック・キーボード(タッチの端末でも、つないだキーボードなら効く) ----
## 右クリック:選びかけ → 最後の札 の順に 1 つ外す(↶ 戻す と同じ)。札やボタンの上でも効くよう _input で受ける
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and is_visible_in_tree():
		if can_choose() and (not pending.is_empty() or not plays.is_empty()):
			press_undo()
			get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo: return
	var k: Key = e.physical_keycode
	var done := true
	if new_layer.visible:
		if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]: press_new_ok()
		else: done = false
	elif result_layer.visible:
		if k in [KEY_ENTER, KEY_KP_ENTER] and not btn_again.disabled: press_again()
		else: done = false
	elif wait_layer.visible:
		if k in [KEY_ENTER, KEY_KP_ENTER]: wait_layer.visible = false
		else: done = false
	elif k in T.KEYS_CARD or k in T.KEYS_CARD_KP:
		var i := T.KEYS_CARD.find(k) if k in T.KEYS_CARD else T.KEYS_CARD_KP.find(k)
		if i < cards.size() and cards[i].visible and not decided[seat]: tap_card(i)
	elif T.KEYS_DIR.has(k) and not pending.is_empty():
		move_cursor(T.KEYS_DIR[k])
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not pending.is_empty():
		var ch := _choices()
		if cursor.x < 0 and ch.size() == 1: cursor = ch[0]
		if cursor.x >= 0: tap_tile(cursor)
	elif k in [KEY_ENTER, KEY_KP_ENTER]:
		if can_choose() or decided[seat]: press_decide()
	elif k == KEY_BACKSPACE:
		if decided[seat]: press_decide()     # 決めたあとは「取り消す」
		else: press_undo()
	else: done = false
	if done: get_viewport().set_input_as_handled()

## キーでマスを動かす:向き・ずらす向きは「もとのマス + 向き」、敵をねらうときは左右(上下)で敵を順に
func move_cursor(d: Vector2i) -> void:
	var ch := _choices()
	if ch.is_empty(): return
	match pending["need"]:
		"dir", "shift_dir":
			var o := _planned_pos(seat, plays) if pending["need"] == "dir" else _intent_center(pending["target"])
			if ch.has(o + d): cursor = o + d
		_:
			var i := ch.find(cursor)
			var step := 1 if d in [Vector2i.RIGHT, Vector2i.DOWN] else -1
			cursor = ch[(i + step + ch.size()) % ch.size()] if i >= 0 else ch[0]
	Sfx.play(self, "ui_tap")
	_refresh()

## キーの案内の右はしを決定の右にそろえる(字の幅で広がっても画面の外に出さない)
func _place_keys() -> void:
	if not lbl_keys.has_meta("right"): return
	lbl_keys.size.x = maxf(maxf(btn_decide.size.x, T.px(T.KEY_HINT_W_PT)), lbl_keys.get_combined_minimum_size().x)
	lbl_keys.position.x = float(lbl_keys.get_meta("right")) - lbl_keys.size.x

## キーの案内(パソコンだけ)。いまの手順で使うキーだけを 2〜3 行
func _key_hint() -> String:
	if not Device.pc(): return ""
	var lines := [tr("1〜5 札"), tr("Enter 決定"), tr("Backspace 戻す"), tr("右クリック 外す"), tr("Esc メニュー")]
	if state.get("result", "") != "": lines = [tr("Enter %s") % tr(_again_word()), tr("Esc メニュー")]
	elif not pending.is_empty(): lines = [tr("矢印・WASD マス"), tr("Enter・Space 決める"), tr("Backspace やめる"), tr("Esc メニュー")]
	elif decided[seat]: lines = [tr("Backspace 取り消す"), tr("Esc メニュー")]
	return "\n".join(lines)

## マスの画面の上のまん中(自動の手・テストがタップするため)
func tile_center(t: Vector2i) -> Vector2:
	return board.tile_rect(t, size).get_center()

# ---- 見せる:上の帯・扇の札・字・知らせ(battle_hud.gd)----
func _refresh() -> void: Hud._refresh(self)
func _card_alpha() -> float: return Hud._card_alpha(self)
func _refresh_timer() -> void: Hud._refresh_timer(self)
func _refresh_marks() -> void: Hud._refresh_marks(self)
func _stage_text() -> String: return Hud._stage_text(self)
func _card_name(card: Dictionary) -> String: return Hud._card_name(self, card)
func _refresh_info() -> void: Hud._refresh_info(self)
func _place_info() -> void: Hud._place_info(self)
func _place_hint() -> void: Hud._place_hint(self)
func _hint() -> Array: return Hud._hint(self)
func _card_desc(card: Dictionary) -> String: return Hud._card_desc(self, card)
func _play_text(p: Dictionary) -> String: return Hud._play_text(self, p)
func _doll_name(i: int) -> String: return Hud._doll_name(self, i)
func _log(s: String) -> void: Hud._log(self, s)
func _plate(parent: Control) -> Panel: return Hud._plate(self, parent)
func _hug_plate(l: Label, p: Panel) -> void: Hud._hug_plate(self, l, p)
func _show_banner(s: String) -> void: Hud._show_banner(self, s)
func _float(world_pos: Vector3, s: String, c: Color, sub := "") -> void: Hud._float(self, world_pos, s, c, sub)
func _hit_edge() -> void: Hud._hit_edge(self)

# ---- サーバーのできごとを順に見せる(battle_events.gd)----
func _play_turn(msg: Dictionary) -> void: await Events._play_turn(self, msg)
func _play_event(ev: Dictionary) -> float: return Events._play_event(self, ev)

# ---- 勝ち負け・待つ・つなぎ直す(battle_end.gd)----
func _show_result(r: String) -> void: await Ending._show_result(self, r)
func _down_text() -> String: return Ending._down_text(self)
func _show_wait(why: String, sec: float) -> void: Ending._show_wait(self, why, sec)
func _wait_text() -> String: return Ending._wait_text(self)
func press_again() -> void: Ending.press_again(self)
func press_title() -> void: Ending.press_title(self)
func _partner_gone() -> void: await Ending._partner_gone(self)
func _lost_connection() -> void: Ending._lost_connection(self)
func _wait_open_rejoin() -> void: await Ending._wait_open_rejoin(self)

# ---- 自動の手(試し)(battle_auto.gd)----
func _auto_step() -> void: await Auto._auto_step(self)
func _auto_card(idx: int) -> void: await Auto._auto_card(self, idx)
func _auto_tile(t: Vector2i) -> void: await Auto._auto_tile(self, t)
func _send_touch(p: Vector2) -> void: await Auto._send_touch(self, p)
func _send_key(k: Key) -> void: await Auto._send_key(self, k)
func _auto_tap(t: Vector2i) -> void: Auto._auto_tap(self, t)

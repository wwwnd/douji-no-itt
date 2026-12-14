extends Control
class_name BattleScreen
## 戦いの画面(docs/設計図/画面とボタン.md の置き方)。サーバーが正:選んだカードを送り、届いた {state, events} を見せるだけ。
##  左:3D の盤(マスをタップしてねらう)/下:手札 5 枚/右下:決定/左下:取り消し・山札/上の帯:HP・力・残り秒・相棒の選んでいる札。
## net は net/net_client.gd(本番)か scripts/battle/local_net.gd(通信なしの試し)。どちらも poll()・send_plays()・send_preview()・seat を持つ。
## 色・大きさ・置き方の数字は scripts/ui/battle_theme.gd(T)、盤の 3D は scripts/battle/board_config.gd。

signal finished(action: String)     # "title"(タイトルへ)/"room"(相棒が出た・部屋が閉じた → 部屋の画面。わけは leave_note)
signal rematch(net, seat: int, msg: Dictionary)   # 2 人とも「もう一度」→ 同じ部屋の 2 戦目の "start"
signal menu_requested

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const EnemyAI := preload("res://rules/enemy_ai.gd")
const AutoPlayer := preload("res://scripts/battle/auto_player.gd")
const PIXEL_SHADER := preload("res://shaders/battle_pixel.gdshader")
const BC := preload("res://scripts/battle/board_config.gd")

const KIND_NAME := {"move": "移動", "guard": "守り", "shift": "ずらす", "attack": "攻撃"}
const DIR_NAME := {Vector2i.UP: "上", Vector2i.DOWN: "下", Vector2i.LEFT: "左", Vector2i.RIGHT: "右"}
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var net
var seat := 0
var state := {}            # 見せている状態(できごとの途中は少しずつ書きかえる)
var turn := 1
var seconds_left := float(Data.TURN_SECONDS)
var decided := [false, false]
var busy := false          # できごとを見せている間
var plays := []            # 選んだカード [{card, dir?, target?, idx}](idx = 手札の何枚目)
var pending := {}          # 向き・ねらいを待っているカード {card, idx, need: "dir"/"target"/"shift_dir", target?}
var partner_plays := []
var auto := false          # 自動の手(試し)
var auto_lose := false     # 自動の手を「わざと負ける」に(--lose)
var leave_note := ""       # 部屋の画面に出す知らせ(相棒が出た など)
var again_sent := false
var _rematch_msg := {}
var auto_delay := 0.25
var log_lines: Array[String] = []
var result_action := ""    # 試し用:勝ち負けの画面が出たら "win"/"lose"
var _queue := []           # 見せている間に届いたメッセージ
var _auto_busy := false
var _closed_why := ""

# 部品
var board: BoardView
var view: TextureRect
var band: Panel
var lbl_me: Label; var lbl_timer: Label; var lbl_partner: Label; var lbl_energy: Label
var side: PanelContainer
var lbl_enemies: VBoxContainer
var lbl_hint: Label; var lbl_log: Label
var cards: Array[Button] = []
var btn_decide: Button; var btn_undo: Button; var btn_deck: Button; var btn_menu: Button
var deck_panel: PanelContainer; var lbl_deck: Label
var banner: Label
var floats: Control
var result_layer: Control; var lbl_result: Label; var lbl_result_sub: Label
var btn_again: Button; var btn_title: Button

func _ready() -> void:
	board = BoardView.new()
	add_child(board)
	view = TextureRect.new()
	view.texture = board.get_texture()
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new(); mat.shader = PIXEL_SHADER
	mat.set_shader_parameter("sky_top", T.C_SKY_TOP); mat.set_shader_parameter("sky_mid", T.C_SKY_MID)
	mat.set_shader_parameter("sky_low", T.C_SKY_LOW); mat.set_shader_parameter("levels", BC.COLOR_LEVELS)
	mat.set_shader_parameter("dither", BC.DITHER); mat.set_shader_parameter("saturation", BC.SATURATION)
	mat.set_shader_parameter("vignette", BC.VIGNETTE)
	view.material = mat
	board.set_post(mat)      # 演出(色がもどる・ゆれ)は盤が仕上げに入れる
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_on_view_input)
	add_child(view)
	floats = Control.new(); floats.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(floats)
	_build_band()
	_build_side()
	_build_hand()
	_build_result()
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

# ---- 置き方(画面の大きさが変わるたび) ----
func _layout() -> void:
	var W := get_viewport_rect().size.x
	var H := get_viewport_rect().size.y
	size = Vector2(W, H)
	var side_px := T.px(T.SAFE_SIDE_PT + T.EDGE_PT)
	var bottom := H - T.px(T.SAFE_BOTTOM_PT + T.EDGE_PT)
	var gap := T.px(T.TAP_GAP_PT)
	var R := W - side_px
	view.position = Vector2.ZERO; view.size = Vector2(W, H)
	board.fit(W / H)
	# 上の帯
	var bh := T.px(T.BAND_H_PT)
	band.position = Vector2(0, 0); band.size = Vector2(W, bh)
	var row: HBoxContainer = band.get_child(0)
	row.position = Vector2(side_px, 0); row.size = Vector2(R - side_px, bh)
	# 下:手札 5 枚(右寄せ。右の親指のところ)
	var csz := Vector2(T.px(T.CARD_PT.x), T.px(T.CARD_PT.y))
	var hand_w := csz.x * Data.HAND_SIZE + gap * (Data.HAND_SIZE - 1)
	var hx := R - hand_w
	for i in cards.size():
		cards[i].size = csz
		cards[i].position = Vector2(hx + i * (csz.x + gap), bottom - csz.y)
	# 右下:決定(手札の右はしの上。右の親指の届く円の中)
	var dsz := Vector2(T.px(T.DECIDE_PT.x), T.px(T.DECIDE_PT.y))
	btn_decide.size = dsz; btn_decide.position = Vector2(R - dsz.x, bottom - csz.y - gap - dsz.y)
	# 左下:取り消し・山札
	var s := T.px(T.SIDE_BTN_PT)
	btn_undo.size = Vector2(s * 1.6, s); btn_undo.position = Vector2(side_px, bottom - s)
	btn_deck.size = Vector2(s * 1.6, s); btn_deck.position = Vector2(side_px + s * 1.6 + gap, bottom - s)
	# 盤:左の、帯の下〜左下のボタンの上。手札の左まで
	var board_area := Rect2(side_px, bh + gap, hx - gap * 2 - side_px, bottom - s - gap * 2 - bh)
	board.frame(board_area, Vector2(W, H))
	set_meta("board_area", board_area)
	# 右の上:メニュー(右上のすみ)・敵とヒントとできごとの欄(その左〜決定の上)
	btn_menu.size = Vector2(s * 1.9, s)
	btn_menu.position = Vector2(R - btn_menu.size.x, bh + gap)
	side.position = Vector2(hx, bh + gap)
	side.size = Vector2(btn_menu.position.x - gap - hx, btn_decide.position.y - gap - side.position.y)
	deck_panel.position = Vector2(side_px, bh + gap * 2)
	deck_panel.size = Vector2(T.px(220), 0)
	banner.size = Vector2(board_area.size.x, T.px(T.FS_HEAD_PT * 1.6)); banner.position = board_area.get_center() - banner.size * 0.5
	floats.position = Vector2.ZERO; floats.size = Vector2(W, H)
	result_layer.position = Vector2.ZERO; result_layer.size = Vector2(W, H)
	var rb := Vector2(T.px(140), T.px(T.TAP_PT))
	btn_title.size = rb; btn_title.position = Vector2(side_px, bottom - rb.y)
	btn_again.size = rb; btn_again.position = Vector2(R - rb.x, bottom - rb.y)

# ---- 部品を作る ----
func _build_band() -> void:
	band = Panel.new(); band.add_theme_stylebox_override("panel", T.band_box())
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", int(T.px(14)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(row)
	lbl_me = T.label("", T.FS_BODY_PT, T.C_TEXT)
	lbl_energy = T.label("", T.FS_BODY_PT, T.C_TEXT_WARM)
	lbl_timer = T.label("", T.FS_BODY_PT, T.C_TEXT)
	lbl_partner = T.label("", T.FS_BODY_PT, T.C_PARTNER)
	lbl_partner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_partner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_partner.clip_text = true
	lbl_partner.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for l in [lbl_me, lbl_energy, lbl_timer, lbl_partner]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_FILL
		row.add_child(l)
	banner = T.label("", T.FS_HEAD_PT, T.C_TEXT_HI)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.modulate.a = 0.0
	add_child(banner)

func _build_side() -> void:
	side = PanelContainer.new(); side.add_theme_stylebox_override("panel", T.box(T.C_BAND, Color(0, 0, 0, 0), 0, 8.0))
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", int(T.px(4)))
	side.add_child(col)
	lbl_enemies = VBoxContainer.new(); lbl_enemies.add_theme_constant_override("separation", int(T.px(2)))
	col.add_child(lbl_enemies)
	lbl_hint = T.label("", T.FS_BODY_PT, T.C_TEXT_WARM)
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(lbl_hint)
	lbl_log = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB)
	lbl_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	col.add_child(lbl_log)
	btn_menu = T.button("メニュー", Vector2(T.TAP_PT * 1.9, T.TAP_PT))
	btn_menu.pressed.connect(func(): menu_requested.emit())
	add_child(btn_menu)
	deck_panel = PanelContainer.new(); deck_panel.add_theme_stylebox_override("panel", T.panel_box())
	deck_panel.visible = false; deck_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_deck = T.label("", T.FS_BODY_PT, T.C_TEXT, false)
	deck_panel.add_child(lbl_deck)
	add_child(deck_panel)

func _build_hand() -> void:
	for i in Data.HAND_SIZE:
		var b := T.button("", T.CARD_PT)
		b.clip_contents = true
		var col := VBoxContainer.new(); col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.set_anchors_preset(Control.PRESET_FULL_RECT)
		col.add_theme_constant_override("separation", 0)
		var strip := ColorRect.new(); strip.custom_minimum_size.y = T.px(5); strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(strip)
		for k in [[T.FS_SMALL_PT, T.C_TEXT_SUB], [T.FS_HEAD_PT, T.C_TEXT], [T.FS_SMALL_PT, T.C_TEXT_SUB], [T.FS_SMALL_PT, T.C_TEXT_WARM]]:
			var l := T.label("", k[0], k[1], false)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			if k[0] == T.FS_HEAD_PT: l.size_flags_vertical = Control.SIZE_EXPAND_FILL
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			col.add_child(l)
		b.add_child(col)
		b.pressed.connect(tap_card.bind(i))
		add_child(b)
		cards.append(b)
	btn_decide = T.button("決定", T.DECIDE_PT, true)
	btn_decide.add_theme_font_size_override("font_size", int(T.px(T.FS_HEAD_PT)))
	btn_decide.pressed.connect(press_decide)
	add_child(btn_decide)
	btn_undo = T.button("取り消し", Vector2(T.SIDE_BTN_PT * 1.6, T.SIDE_BTN_PT))
	btn_undo.pressed.connect(press_undo)
	add_child(btn_undo)
	btn_deck = T.button("山札", Vector2(T.SIDE_BTN_PT * 1.6, T.SIDE_BTN_PT))
	btn_deck.toggle_mode = true
	btn_deck.toggled.connect(func(on): deck_panel.visible = on; T.set_selected(btn_deck, on); _refresh())
	add_child(btn_deck)

func _build_result() -> void:
	result_layer = Control.new(); result_layer.visible = false
	add_child(result_layer)
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(dim)
	var col := VBoxContainer.new(); col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH; col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	result_layer.add_child(col)
	lbl_result = T.label("", T.FS_RESULT_PT, T.C_TEXT_HI)
	lbl_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_result_sub = T.label("", T.FS_BODY_PT, T.C_TEXT)
	lbl_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(lbl_result); col.add_child(lbl_result_sub)
	btn_again = T.button("もう一度", Vector2(140, T.TAP_PT), true)
	btn_again.pressed.connect(press_again)
	btn_title = T.button("タイトルへ", Vector2(140, T.TAP_PT))
	btn_title.pressed.connect(press_title)
	result_layer.add_child(btn_again); result_layer.add_child(btn_title)

# ---- 押せる物の一覧(点検のテストが使う) ----
func tappables() -> Array:
	var out := []
	if result_layer.visible:
		return [btn_again, btn_title]
	for c in cards: if c.visible: out.append(c)
	out.append_array([btn_decide, btn_undo, btn_deck, btn_menu])
	return out

## 盤のマスの画面での四角(点検のテストが使う)
func tile_rects() -> Array:
	var out := []
	for y in Data.BOARD_H:
		for x in Data.BOARD_W:
			out.append(board.tile_rect(Vector2i(x, y), size))
	return out

# ---- 毎フレーム ----
func _process(dt: float) -> void:
	if net == null: return
	if not busy and state.get("result", "") == "":
		seconds_left = maxf(0.0, seconds_left - dt)
		lbl_timer.text = tr("ターン %d・残り %d 秒") % [turn, ceili(seconds_left)]
	for msg in net.poll():
		if _rematch_msg.is_empty() and not (busy and msg["t"] in ["turn", "state", "start"]): _handle(msg)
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
		"start", "state":
			if msg["t"] == "start" and result_action != "":   # もう一度:同じ部屋の 2 戦目(_process で次の画面へ)
				_rematch_msg = msg
				return
			_apply_state_msg(msg)
		"again":
			if msg["seat"] != seat and result_action != "":
				lbl_result_sub.text = tr("相棒は「もう一度」を押した")
				_log("相棒は「もう一度」を押した")
		"turn":
			_play_turn(msg)
		"decided":
			if msg["turn"] == turn: decided[msg["seat"]] = true
			if msg["seat"] != seat: _log("相棒が決めた")
			_refresh()
		"preview":
			if msg["seat"] != seat: partner_plays = msg["plays"]; _refresh()
		"partner":
			_show_banner(tr("相棒の通信が切れた(%d 秒まで待つ)") % 60 if msg["status"] == "left" else tr("相棒がもどった"))
		"closed":
			_closed_why = str(msg.get("why", ""))
			if result_action in ["win", "lose"]: _partner_gone()
			else: _show_result("closed")
		"room":
			pass
		"error":
			_log(tr("サーバー:%s") % str(msg.get("why", "")))

func _apply_state_msg(msg: Dictionary) -> void:
	state = msg["state"]
	turn = int(msg.get("turn", state.get("turn", 1)))
	seconds_left = float(msg.get("seconds_left", Data.TURN_SECONDS))
	decided = msg.get("decided", [false, false]).duplicate()
	plays.clear(); pending.clear(); partner_plays.clear()
	board.set_state(state)
	_refresh()
	if state.get("result", "") != "": _show_result(state["result"])

# ---- 選ぶ(タップ) ----
func _me() -> Dictionary:
	return state["players"][seat]

func can_choose() -> bool:
	return net != null and not busy and state.get("result", "") == "" and not decided[seat] and _me()["hp"] > 0

func _energy_left() -> int:
	var e: int = _me()["energy"]
	for p in plays: e -= Data.CARDS[p["card"]]["cost"]
	if not pending.is_empty(): e -= Data.CARDS[pending["card"]]["cost"]
	return e

func _used(i: int) -> bool:
	if not pending.is_empty() and pending["idx"] == i: return true
	for p in plays: if p["idx"] == i: return true
	return false

func tap_card(i: int) -> void:
	if not can_choose(): return
	var hand: Array = _me()["hand"]
	if i >= hand.size(): return
	if not pending.is_empty() and pending["idx"] == i:
		pending.clear()                     # もう一度で外す
	elif _used(i):
		for k in plays.size():
			if plays[k]["idx"] == i: plays.remove_at(k); break
	else:
		pending.clear()                     # ほかのカードの向き待ちはやめる
		var card: String = hand[i]
		if _energy_left() < Data.CARDS[card]["cost"]: return
		var kind: String = Data.CARDS[card]["kind"]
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
	_changed()

func tap_tile(t: Vector2i) -> void:
	if not can_choose() or pending.is_empty(): return
	var choices := _choices()
	if not choices.has(t): return
	match pending["need"]:
		"dir":
			plays.append({"card": pending["card"], "idx": pending["idx"], "dir": t - _planned_pos(seat, plays)})
			pending.clear()
		"target":
			var k := _enemy_at(t)
			if Data.CARDS[pending["card"]]["kind"] == "shift":
				pending["need"] = "shift_dir"; pending["target"] = k
			else:
				plays.append({"card": pending["card"], "idx": pending["idx"], "target": k})
				pending.clear()
		"shift_dir":
			var c := _intent_center(pending["target"])
			plays.append({"card": pending["card"], "idx": pending["idx"], "target": pending["target"], "dir": t - c})
			pending.clear()
	_changed()

func press_undo() -> void:
	if not can_choose(): return
	if not pending.is_empty(): pending.clear()
	elif not plays.is_empty(): plays.pop_back()
	_changed()

func press_decide() -> void:
	if not can_choose(): return
	pending.clear()
	net.send_plays(turn, _wire_plays(plays))
	decided[seat] = true
	_log("決定した(%d 枚)" % plays.size())
	_refresh()

func _changed() -> void:
	if net: net.send_preview(_wire_plays(plays))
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
	for k in state["enemies"].size():
		var e: Dictionary = state["enemies"][k]
		if e["hp"] > 0 and e["pos"] == t: return k
	return -1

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
		if Data.CARDS[p["card"]]["kind"] != "move" or not p.has("dir"): continue
		for k in Data.CARDS[p["card"]]["steps"]:
			var n: Vector2i = pos + p["dir"]
			if EnemyAI.inside(n) and _enemy_at(n) < 0: pos = n
	return pos

func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var t := board.tile_at(e.position, size)
		if t.x >= 0: tap_tile(t)

## マスの画面の上のまん中(自動の手・テストがタップするため)
func tile_center(t: Vector2i) -> Vector2:
	return board.tile_rect(t, size).get_center()

# ---- 見せる ----
func _refresh() -> void:
	if state.is_empty(): return
	var me: Dictionary = _me()
	var pa: Dictionary = state["players"][1 - seat]
	lbl_me.text = tr("%s(あなた)HP %d/%d 守り %d") % [tr(_doll_name(seat)), me["hp"], Data.DOLLS[me["doll"]]["hp"], me["block"]]
	var el := _energy_left()
	lbl_energy.text = "%s %d/%d" % [tr(T.WORD_POWER), maxi(el, 0), Data.ENERGY]
	lbl_timer.text = tr("ターン %d・残り %d 秒") % [turn, ceili(seconds_left)]
	var pp := []
	for p in partner_plays: pp.append(_play_text(p))
	var ptxt := tr("相棒 %s HP %d") % [tr(_doll_name(1 - seat)), pa["hp"]]
	if decided[1 - seat]: ptxt += tr("・決めた")
	if not pp.is_empty(): ptxt += ":" + "・".join(pp)
	lbl_partner.text = ptxt
	# 敵の欄(色と模様の見本 + 名前 + HP + ねらい)
	for c in lbl_enemies.get_children(): c.queue_free()
	for k in state["enemies"].size():
		var e: Dictionary = state["enemies"][k]
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", int(T.px(6)))
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sw := Swatch.new(); sw.k = k; sw.clip_contents = true; sw.custom_minimum_size = Vector2(T.px(18), T.px(18))
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sw)
		var info: Dictionary = Data.ENEMIES[e["kind"]]
		var txt := tr("%s HP %d/%d") % [tr(info["name"]), e["hp"], info["hp"]]
		if e["hp"] > 0: txt += tr("・次 %d ダメージ") % info["damage"]
		else: txt += tr("・たおした")
		row.add_child(T.label(txt, T.FS_SMALL_PT, T.C_TEXT if e["hp"] > 0 else T.C_TEXT_SUB))
		lbl_enemies.add_child(row)
	lbl_hint.text = _hint()
	lbl_log.text = "\n".join(log_lines.slice(maxi(0, log_lines.size() - 2)))
	# 手札
	var hand: Array = me["hand"]
	var order := {}
	for n in plays.size(): order[plays[n]["idx"]] = n + 1
	if not pending.is_empty(): order[pending["idx"]] = plays.size() + 1
	for i in cards.size():
		var b := cards[i]
		b.visible = i < hand.size()
		if not b.visible: continue
		var card: Dictionary = Data.CARDS[hand[i]]
		var col: VBoxContainer = b.get_child(0)
		(col.get_child(0) as ColorRect).color = T.C_KIND[card["kind"]]
		var sel := order.has(i)
		(col.get_child(1) as Label).text = tr(KIND_NAME[card["kind"]])
		(col.get_child(2) as Label).text = tr(card["name"])
		(col.get_child(3) as Label).text = _card_desc(card)
		(col.get_child(4) as Label).text = (tr("%d 番め") % order[i]) if sel else "%s %d" % [tr(T.WORD_POWER), card["cost"]]
		T.set_selected(b, sel)
		b.disabled = not can_choose() or (not sel and el < card["cost"])
		for l in [col.get_child(1), col.get_child(2), col.get_child(3)]:
			l.add_theme_color_override("font_color", T.C_TEXT_OFF if b.disabled else (T.C_TEXT_HI if sel else T.C_TEXT))
	btn_decide.disabled = not can_choose()
	btn_decide.text = tr("待つ…") if decided[seat] and state["result"] == "" else tr("決定")
	btn_undo.disabled = not can_choose() or (plays.is_empty() and pending.is_empty())
	btn_deck.disabled = false
	if deck_panel.visible:
		var counts := {}
		for c in me["discard"]: counts[c] = counts.get(c, 0) + 1
		var dl := []
		for c in counts: dl.append("%s×%d" % [tr(Data.CARDS[c]["name"]), counts[c]])
		lbl_deck.text = tr("山札 %d 枚\n捨て札 %d 枚\n%s") % [me.get("draw_count", 0), me["discard"].size(), " ".join(dl)]
	_refresh_marks()

func _refresh_marks() -> void:
	var marks := {}
	var put := func(t: Vector2i, key: String, v) -> void:
		if not marks.has(t): marks[t] = {"intent": [false, false]}
		marks[t][key] = v
	for k in state["enemies"].size():
		var e: Dictionary = state["enemies"][k]
		if e["hp"] <= 0: continue
		put.call(e["pos"], "enemy", k)
		for t in e["intent"]:
			if not marks.has(t): marks[t] = {"intent": [false, false]}
			marks[t]["intent"][mini(k, 1)] = true
	if state["players"][seat]["hp"] > 0: put.call(state["players"][seat]["pos"], "me", true)
	if not busy:
		var goal := _planned_pos(seat, plays)
		if goal != state["players"][seat]["pos"]: put.call(goal, "plan", true)
		var pg := _planned_pos(1 - seat, partner_plays)
		if pg != state["players"][1 - seat]["pos"]: put.call(pg, "partner", true)
		for t in _choices(): put.call(t, "pick", true)
	board.set_marks(marks)

func _hint() -> String:
	if state["result"] != "": return ""
	if busy: return tr("みんなが動いている…")
	if _me()["hp"] <= 0: return tr("倒れている。相棒を見守る")
	if decided[seat]: return tr("相棒を待っている")
	if not pending.is_empty():
		match pending["need"]:
			"dir": return tr("動く先:光るマスをタップ")
			"target": return tr("ねらう敵:光るマスをタップ")
			"shift_dir": return tr("予告をずらす向き:光るマスをタップ")
	return tr("カードをタップ(もう一度で外す)→ 決定")

func _card_desc(card: Dictionary) -> String:
	match card["kind"]:
		"move": return tr("%d マス動く") % card["steps"]
		"guard": return tr("守り %d") % card["block"]
		"shift": return tr("予告を\nずらす %d") % card["tiles"]
		"attack": return tr("%d ダメージ") % card["damage"]
	return ""

func _play_text(p: Dictionary) -> String:
	var s := tr(Data.CARDS[p["card"]]["name"])
	if p.has("target") and p["target"] is int and p["target"] < state["enemies"].size():
		s += "→" + tr(Data.ENEMIES[state["enemies"][p["target"]]["kind"]]["name"])
	if p.has("dir") and DIR_NAME.has(p["dir"]): s += "→" + tr(DIR_NAME[p["dir"]])
	return s

func _doll_name(i: int) -> String:
	return Data.DOLLS[state["players"][i]["doll"]]["name"] if not state.is_empty() else ""

func _log(s: String) -> void:
	log_lines.append(tr(s) if not s.contains("%") else s)
	if log_lines.size() > 30: log_lines.pop_front()
	print("[battle %d] %s" % [seat, s])

func _show_banner(s: String) -> void:
	banner.text = s
	var tw := create_tween()
	banner.modulate.a = 1.0
	tw.tween_interval(0.9)
	tw.tween_property(banner, "modulate:a", 0.0, 0.4)

func _float(world: Vector3, s: String, c: Color) -> void:
	var l := T.label(s, T.FS_HEAD_PT, c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	floats.add_child(l)
	l.size = Vector2(T.px(160), T.px(T.FS_HEAD_PT * 1.5))
	var p := board.to_screen(world + Vector3(0, 1.1, 0), size) - Vector2(l.size.x * 0.5, l.size.y)
	l.position = p
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", p.y - T.px(T.FLOAT_RISE_PT), T.FLOAT_SEC)
	tw.tween_property(l, "modulate:a", 0.0, T.FLOAT_SEC).set_delay(T.FLOAT_SEC * 0.5)
	tw.chain().tween_callback(l.queue_free)

# ---- サーバーのできごとを順に見せる(1 つ EV_MAX 秒以内) ----
func _play_turn(msg: Dictionary) -> void:
	busy = true
	plays.clear(); pending.clear(); partner_plays.clear()
	_refresh()
	for ev in msg["events"]:
		var d := _play_event(ev)
		if d > 0.0: await get_tree().create_timer(minf(d, T.EV_MAX)).timeout
		if not is_inside_tree(): return
	busy = false
	_apply_state_msg(msg)
	if state["result"] == "": _show_banner(tr("ターン %d") % turn)

func _play_event(ev: Dictionary) -> float:
	var ps: Array = state["players"]
	var es: Array = state["enemies"]
	match ev["type"]:
		"move":
			ps[ev["who"]]["pos"] = ev["to"]
			_refresh()
			return board.anim_move(ev["who"], ev["to"], T.EV_MOVE)
		"bump":
			for w in ev["who"]: board.anim_bump(w, T.EV_SHORT)
			_log("ぶつかって、その場に")
			return T.EV_SHORT
		"guard":
			ps[ev["who"]]["block"] = ev["block"]
			_float(board.dolls[ev["who"]].position, tr("守り %d") % ev["block"], T.C_TEXT_GOOD)
			_refresh()
			return T.EV_SHORT
		"shift":
			es[ev["enemy"]]["intent"] = ev["intent"]
			_log(tr("%s が予告をずらした") % tr(_doll_name(ev["who"])))
			_refresh()
			return T.EV_SHORT
		"attack":
			var e: Dictionary = es[ev["enemy"]]
			e["hp"] = maxi(0, e["hp"] - ev["damage"])
			var s := "-%d" % ev["damage"]
			if ev["combo"]: s = tr("連携 %s") % s
			board.anim_attack(ev["who"], ev["enemy"], T.EV_HIT)
			_float(board.enemies[ev["enemy"]].position, s, T.C_TEXT_WARM)
			_refresh()
			return T.EV_HIT
		"enemy_down":
			_log(tr("%s をたおした") % tr(Data.ENEMIES[es[ev["enemy"]]["kind"]]["name"]))
			return board.anim_enemy_down(ev["enemy"], T.EV_HIT)
		"enemy_attack":
			board.anim_enemy_strike(ev["enemy"], T.EV_HIT)
			var tw := create_tween()
			tw.tween_method(func(v): view.material.set_shader_parameter("flash", v), 0.6, 0.0, T.EV_HIT)
			for h in ev["hits"]:
				var p: Dictionary = ps[h["who"]]
				p["hp"] = maxi(0, p["hp"] - h["damage"])
				p["block"] = maxi(0, p["block"] - h["blocked"])
				board.anim_player_hit(h["who"], false, T.EV_HIT)
				var s := "-%d" % h["damage"]
				if h["blocked"] > 0: s += tr("(守り %d)") % h["blocked"]
				_float(board.dolls[h["who"]].position, s, T.C_TEXT_BAD)
			_refresh()
			return T.EV_HIT
		"player_down":
			_log(tr("%s が倒れた") % tr(_doll_name(ev["who"])))
			return board.anim_player_hit(ev["who"], true, T.EV_HIT)
		"intent":
			es[ev["enemy"]]["intent"] = ev["tiles"]
			_refresh()
			return T.EV_SHORT * 0.5
		"skip":
			_log(tr("%s:出せないカード(%s)") % [tr(_doll_name(ev["who"])), ev["why"]])
	return 0.0

# ---- 勝ち負け・切れた ----
func _show_result(r: String) -> void:
	var first := result_action == ""
	result_action = r
	var show_after := 0.0
	if first: show_after = board.restore_colors() if r == "win" else (board.night_falls() if r == "lose" else 0.0)
	if show_after > 0.0: await get_tree().create_timer(show_after).timeout   # 色がもどる所を窓で隠さない
	if not is_inside_tree(): return
	result_layer.visible = true
	match r:
		"win":
			lbl_result.text = tr("勝ち")
			lbl_result.add_theme_color_override("font_color", T.C_TEXT_WARM)
			lbl_result_sub.text = tr("色が少しだけ もどった(ターン %d)") % turn
		"lose":
			lbl_result.text = tr("負け")
			lbl_result.add_theme_color_override("font_color", T.C_TEXT_BAD)
			lbl_result_sub.text = tr("2 人とも倒れた")
		_:
			lbl_result.text = tr("おしまい")
			lbl_result.add_theme_color_override("font_color", T.C_TEXT_SUB)
			lbl_result_sub.text = tr("相棒がもどらなかった") if _closed_why == "partner_timeout" else tr("サーバーとの通信が切れた")
	print("[battle %d] RESULT %s" % [seat, r])
	_refresh()

## 勝ち負けのあと:もう一度(相棒も押すと同じ部屋で 2 戦目)
func press_again() -> void:
	if again_sent: return
	if net == null or not net.has_method("send_again") or _closed_why != "":
		finished.emit("room"); return
	again_sent = true
	net.send_again()
	btn_again.disabled = true
	lbl_result_sub.text = tr("相棒を待っている")
	_log("もう一度を押した")

func press_title() -> void:
	if net != null and net.has_method("leave") and net.is_open():
		net.leave(); net.close()
	net = null
	finished.emit("title")

## 勝ち負けのあとに相棒が出た・部屋が閉じた → 知らせて部屋の画面へ
func _partner_gone() -> void:
	leave_note = tr("相棒がタイトルへもどった") if _closed_why == "partner_left" else tr("時間が過ぎて部屋が閉じた")
	lbl_result_sub.text = leave_note
	btn_again.disabled = true
	_log(leave_note)
	if net: net.close()
	net = null
	await get_tree().create_timer(T.NOTE_SEC).timeout
	if is_inside_tree(): finished.emit("room")

var _reconnect_at := 0.0
var _reconnect_until := -1.0

func _lost_connection() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _reconnect_until < 0.0:
		_reconnect_until = now + 60.0
		_show_banner(tr("通信が切れた。つなぎ直している…"))
	if now > _reconnect_until:
		_closed_why = "lost"; _show_result("closed"); return
	if now >= _reconnect_at and net.has_method("open"):
		_reconnect_at = now + 2.0
		net.open(net.url)
		_wait_open_rejoin()

func _wait_open_rejoin() -> void:
	for k in 40:
		await get_tree().create_timer(0.05).timeout
		net.poll()
		if net.is_open():
			net.rejoin(); _reconnect_until = -1.0
			_log("つなぎ直した")
			return

# ---- 自動の手(試し):人と同じく、カード → マス → 決定 の順にタップする ----
func _auto_step() -> void:
	if not can_choose(): return
	_auto_busy = true
	var plan := AutoPlayer.plan(state, seat, auto_lose)
	for p in plan:
		await get_tree().create_timer(auto_delay).timeout
		if not can_choose(): break
		var hand: Array = _me()["hand"]
		var idx := -1
		for i in hand.size():
			if hand[i] == p["card"] and not _used(i): idx = i; break
		if idx < 0: continue
		tap_card(idx)
		if not pending.is_empty() and pending["need"] == "target":
			_auto_tap(state["enemies"][p["target"]]["pos"])
		if not pending.is_empty() and pending["need"] == "dir":
			_auto_tap(_planned_pos(seat, plays) + p["dir"])
		if not pending.is_empty() and pending["need"] == "shift_dir":
			_auto_tap(_intent_center(pending["target"]) + p.get("dir", Vector2i.UP))
		if not pending.is_empty(): press_undo()
	await get_tree().create_timer(auto_delay).timeout
	if can_choose(): press_decide()
	_auto_busy = false

## 画面の点で盤をタップする(本物のタップと同じ道を通す)
func _auto_tap(t: Vector2i) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true
	ev.position = tile_center(t)
	_on_view_input(ev)

## 敵の予告の見本(右の欄):盤と同じ色 + しまの向き
class Swatch extends Control:
	var k := 0
	func _draw() -> void:
		var c: Color = BattleTheme.C_INTENT[mini(k, 1)]
		draw_rect(Rect2(Vector2.ZERO, size), Color(c, BattleTheme.INTENT_FILL_A + 0.3))
		var n := 4
		for i in range(-n, n + 1):
			var x := size.x * float(i) / float(n)
			var a := Vector2(x, size.y) if k % 2 == 0 else Vector2(x, 0)
			var b := Vector2(x + size.x, 0) if k % 2 == 0 else Vector2(x + size.x, size.y)
			draw_line(a, b, c.lightened(0.35), 2.0)
		draw_rect(Rect2(Vector2.ZERO, size), c.lightened(0.35), false, 2.0)

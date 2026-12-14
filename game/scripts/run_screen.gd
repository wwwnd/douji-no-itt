extends Control
class_name RunScreen
## 戦いのあいだの画面:章の地図・ごほうび・宝・休む・店・ふしぎ・章の終わり・全部クリア(docs/設計図/画面とボタン_章.md)。
## サーバーが正:選び("choose" {step, pick})を送り、届いた "run"(席ごとの形 rules/run.gd の view_for)を見せるだけ。戦いが始まると "start" → battle_started。
## 見た目は案 2(タロットの札)と scripts/ui/battle_theme.gd(T)の数字。押せる物 44 pt 以上・字 11 pt 以上・色だけで伝えない(字の札「あなた」「相棒」)。
## パソコン:数字キー 1〜9 で選ぶ・Enter でいちばん目立つボタン・マウス(画面とボタン_PC.md)。

signal battle_started(net, seat: int, msg: Dictionary)
signal finished(action: String)     # "title"/"room"(相棒が出た・部屋が閉じた。わけは leave_note)
signal menu_requested

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const CD := preload("res://rules/data/chapter_data.gd")
const Run := preload("res://rules/run.gd")
const LocalNet := preload("res://scripts/battle/local_net.gd")
const NetData := preload("res://net/net_data.gd")

const KIND_LABEL := {"battle": "戦い", "elite": "強い敵", "treasure": "宝", "event": "ふしぎ", "shop": "店", "rest": "休む", "boss": "ボス"}
const KIND_ICON := {"battle": "needle", "elite": "needle", "boss": "needle", "treasure": "lantern", "rest": "lantern", "event": "rays", "shop": "foot"}

var net
var seat := 0
var run := {}
var auto := false
var auto_input := ""
var auto_delay := 0.35
var leave_note := ""
var sub_mode := ""         # 休む:"up"(強くする札を選ぶ)・店:"remove"(けす札を選ぶ)
var _queue := []
var _auto_busy := false
var _closed_why := ""
var _again_sent := false
var log_lines: Array[String] = []

var lbl_title: Label; var lbl_phase: Label; var lbl_me: Label; var lbl_mate: Label; var lbl_relics: Label
var lbl_hint: Label; var lbl_keys: Label; var lbl_got: Label
var btn_menu: Button
var content: Control       # 場面ごとの中身(作り直す)
var lines: MapLines
var buttons: Array[Button] = []   # 数字キーで押せる順
var btn_main: Button       # Enter で押すボタン
var btn_title: Button

func _ready() -> void:
	T.use_text_size(str(Gfx.settings.get("text_size", "small")))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new(); bg.color = T.C_SCREEN_BG; bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	lbl_title = T.label("", T.FS_HEAD_PT, T.C_TEXT_HI); add_child(lbl_title)
	lbl_phase = T.label("", T.FS_BODY_PT, T.C_TEXT_WARM); add_child(lbl_phase)
	lbl_phase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_me = T.label("", T.FS_SMALL_PT, T.C_TEXT); add_child(lbl_me)
	lbl_mate = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB); add_child(lbl_mate)
	for l in [lbl_me, lbl_mate]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_relics = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB); add_child(lbl_relics)
	lbl_relics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_got = T.label("", T.FS_BODY_PT, T.C_TEXT_GOOD); add_child(lbl_got)
	lbl_got.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_hint = T.label("", T.FS_BODY_PT, T.C_TEXT); add_child(lbl_hint)
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_keys = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB); add_child(lbl_keys)
	lbl_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_keys.visible = Device.pc()
	lines = MapLines.new(); lines.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(lines)
	content = Control.new(); content.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(content)
	btn_menu = T.button("メニュー", T.MENU_BTN_PT)
	btn_menu.pressed.connect(func(): menu_requested.emit())
	add_child(btn_menu)
	get_viewport().size_changed.connect(_rebuild)

## 始める。msg = サーバーの "run"
func start(n, my_seat: int, msg: Dictionary) -> void:
	net = n; seat = my_seat
	_queue = msg.get("_queue", [])
	_apply(msg)

func _apply(msg: Dictionary) -> void:
	run = msg["run"]
	sub_mode = ""
	_again_sent = false
	_log("%s(%d 章・step %d)" % [run["phase"], run["chapter"], run["step"]])
	_rebuild()

# ---- 毎フレーム ----
func _process(_dt: float) -> void:
	if net == null: return
	var msgs: Array = _queue + net.poll()
	_queue = []
	for i in msgs.size():
		var msg: Dictionary = msgs[i]
		match msg["t"]:
			"run": _apply(msg)
			"start", "state":
				var n = net
				net = null
				var m := msg.duplicate()
				m["_queue"] = msgs.slice(i + 1)
				battle_started.emit(n, seat, m)
				return
			"again":
				if msg["seat"] != seat: lbl_hint.text = tr("相棒は「はじめから」を押した")
			"partner":
				lbl_hint.text = tr("相棒との つながりが切れた。待っています…") if msg["status"] == "left" else tr("相棒がもどった")
			"closed":
				_closed_why = str(msg.get("why", ""))
				leave_note = tr("相棒がタイトルへもどった") if _closed_why == "partner_left" else tr("相棒がもどらなかった")
				lbl_hint.text = leave_note
				if net: net.close()
				net = null
				await get_tree().create_timer(T.NOTE_SEC).timeout
				if is_inside_tree(): finished.emit("room")
				return
			"error":
				_log("サーバー:%s" % str(msg.get("why", "")))
	if net != null and net.has_method("is_closed") and net.is_closed() and _closed_why == "":
		_lost()
	if auto and not _auto_busy and not run.is_empty(): _auto_step()

var _reconnect_at := 0.0
func _lost() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	lbl_hint.text = tr("サーバーとの つながりが切れました。つなぎ直しています…")
	if now < _reconnect_at or not net.has_method("open"): return
	_reconnect_at = now + 2.0
	net.open(net.url)
	for k in 40:
		await get_tree().create_timer(0.05).timeout
		if net == null: return
		net.poll()
		if net.is_open():
			net.rejoin(); _log("つなぎ直した"); return

# ---- 送る ----
func send(pick: String) -> void:
	if net == null or run.is_empty(): return
	net.send_choose(int(run["step"]), pick)
	Sfx.play(self, "ui_tap")
	_log("選んだ:%s" % pick)

func press_again() -> void:
	if _again_sent or net == null: return
	_again_sent = true
	net.send_again()
	lbl_hint.text = tr("相棒を待っている")

func press_title() -> void:
	if net != null and net.has_method("leave") and net.is_open():
		net.leave(); net.close()
	net = null
	finished.emit("title")

# ---- 作る(場面ごと) ----
func _me() -> Dictionary: return run["players"][seat]
func _mate() -> Dictionary: return run["players"][1 - seat]
func _mine_done() -> bool: return run["picks"][seat] != null and run["phase"] != "map"
func _mate_done() -> bool:
	var p = run["picks"][1 - seat]
	return p != null and not (p is bool and p == false)

func _doll_name(i: int) -> String:
	return tr(Data.DOLLS[run["players"][i]["doll"]]["name"])

func _rebuild() -> void:
	if run.is_empty(): return
	var W := get_viewport_rect().size.x
	var H := get_viewport_rect().size.y
	size = Vector2(W, H)
	for c in content.get_children(): c.queue_free()
	buttons.clear(); btn_main = null; btn_title = null
	lines.nodes = []; lines.queue_redraw()
	var side := T.side_px()
	var top := T.px(T.HUD_TOP_PT)
	var R := W - side
	var bottom := H - T.bottom_px()
	var ch: Dictionary = CD.CHAPTERS[clampi(int(run["chapter"]), 1, CD.CHAPTERS.size()) - 1]
	lbl_title.text = tr("%d 章 %s") % [int(run["chapter"]), tr(ch["name"])]
	lbl_title.position = Vector2(side, top); lbl_title.size = Vector2(W * 0.45, T.fs(T.FS_HEAD_PT) * 1.4)
	var ms := Vector2(T.px(T.MENU_BTN_PT.x), T.px(T.MENU_BTN_PT.y)).max(btn_menu.get_combined_minimum_size())
	btn_menu.size = ms; btn_menu.position = Vector2(R - ms.x, top)
	var me := _me(); var mate := _mate()
	lbl_me.text = tr("%s(あなた) HP %d/%d・糸巻き %d・山札 %d 枚") % [_doll_name(seat), me["hp"], me["max_hp"], me["gold"], me["deck"].size()]
	lbl_mate.text = tr("%s HP %d/%d・糸巻き %d・山札 %d 枚") % [_doll_name(1 - seat), mate["hp"], mate["max_hp"], mate["gold"], int(mate.get("deck_count", 0))]
	var sw := btn_menu.position.x - T.px(T.TAP_GAP_PT) - side
	lbl_me.size = Vector2(sw, T.fs(T.FS_SMALL_PT) * 1.4); lbl_me.position = Vector2(btn_menu.position.x - T.px(T.TAP_GAP_PT) - sw, top)
	lbl_mate.size = lbl_me.size; lbl_mate.position = lbl_me.position + Vector2(0, lbl_me.size.y)
	var names := []
	for r in run["relics"]: names.append(tr(Data.RELICS[r]["name"]))
	lbl_relics.text = (tr("遺物:%s") % "・".join(names)) if not names.is_empty() else ""
	lbl_relics.position = Vector2(lbl_mate.position.x + lbl_mate.size.x * 0.3, lbl_mate.position.y + lbl_mate.size.y)
	lbl_relics.size = Vector2(lbl_mate.size.x * 0.7, T.fs(T.FS_SMALL_PT) * 1.4)
	lbl_relics.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_phase.position = Vector2(side, lbl_title.position.y + lbl_title.size.y); lbl_phase.size = Vector2(W * 0.5, T.fs(T.FS_BODY_PT) * 1.4)
	lbl_got.text = _got_text()
	lbl_got.position = Vector2(side, lbl_phase.position.y + lbl_phase.size.y); lbl_got.size = Vector2(W * 0.5, T.fs(T.FS_BODY_PT) * 1.4)
	var area := Rect2(side, lbl_got.position.y + lbl_got.size.y + T.px(6), R - side, 0)
	var btn_h := T.px(T.RUN_BTN_PT.y)
	area.size.y = bottom - btn_h - T.px(T.TAP_GAP_PT * 1.5) - area.position.y
	lbl_hint.size = Vector2(W * 0.45, btn_h); lbl_hint.position = Vector2(side, bottom - btn_h)
	lbl_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_hint.text = ""
	match run["phase"]:
		"map": _build_map(area)
		"reward": _build_reward(area)
		"treasure": _build_treasure(area)
		"rest": _build_rest(area)
		"shop": _build_shop(area)
		"event": _build_event(area)
		"chapter_clear": _build_chapter_clear(area)
		"clear": _build_clear(area)
	# 下のボタン:いちばん目立つ物は右下・ほかは その左
	var x := R
	for b in _bottom_buttons():
		var sz := Vector2(T.px(T.RUN_BTN_PT.x), btn_h).max(b.get_combined_minimum_size())
		b.size = sz; b.position = Vector2(x - sz.x, bottom - sz.y)
		x -= sz.x + T.px(T.TAP_GAP_PT)
	if btn_title:
		btn_title.position.x = side
		lbl_hint.position.x = side + btn_title.size.x + T.px(T.TAP_GAP_PT)
		lbl_hint.size.x = x - lbl_hint.position.x
	else:
		lbl_hint.size.x = maxf(T.px(80), x - side - T.px(T.TAP_GAP_PT))
	if lbl_hint.text == "": lbl_hint.text = _status_text()
	lbl_keys.text = _keys_text()
	lbl_keys.size = Vector2(T.px(260), T.fs(T.FS_SMALL_PT) * 1.4)
	lbl_keys.position = Vector2(R - lbl_keys.size.x, bottom - btn_h - lbl_keys.size.y - T.px(2))
	T.refont(self)

var _bottom: Array[Button] = []
func _bottom_buttons() -> Array[Button]:
	return _bottom

func _add_bottom(text: String, main: bool, cb: Callable) -> Button:
	var b := T.button(text, T.RUN_BTN_PT, main)
	b.pressed.connect(cb)
	content.add_child(b)
	if main: _bottom.push_front(b); btn_main = b
	else: _bottom.append(b)
	return b

func _status_text() -> String:
	if run["phase"] == "map":
		var mp = run["picks"][1 - seat]
		if mp == null: return tr("相棒:選んでいる…")
		return tr("相棒は「%s」を選んだ") % _node_name(run["map"]["nodes"][int(mp)])
	if run["phase"] in ["chapter_clear", "clear"] and _mine_done(): return tr("相棒を待っている")
	if _mine_done(): return tr("相棒を待っている") if not _mate_done() else ""
	return tr("相棒:✓ 決めた") if _mate_done() else tr("相棒:選んでいる…")

func _got_text() -> String:
	var g: Dictionary = run.get("got", [{}, {}])[seat] if run.get("got", []).size() > seat else {}
	var parts := []
	if g.has("gold") and int(g["gold"]) > 0: parts.append(tr("糸巻き +%d") % g["gold"])
	if g.has("relic") and str(g["relic"]) != "": parts.append(tr("遺物「%s」") % tr(Data.RELICS[g["relic"]]["name"]))
	if g.has("card"): parts.append(tr("「%s」を山札へ") % _card_name(g["card"]))
	if g.has("up"): parts.append(tr("「%s」に強くした") % _card_name(g["up"]))
	if g.has("hp"): parts.append(tr("HP +%d") % g["hp"])
	if g.has("removed"): parts.append(tr("「%s」をけした") % _card_name(g["removed"]))
	return "・".join(parts)

func _card_name(id: String) -> String:
	var c := Data.card(id)
	if c.is_empty(): return id
	return tr(Data.CARDS[c["base"]]["name"]) + (Data.UP_MARK if id.ends_with(Data.UP_MARK) else "")

func _node_name(n: Dictionary) -> String:
	return tr(KIND_LABEL.get(n["kind"], n["kind"]))

# ---- 地図:列ごとに札のマス。2 人が同じマスを押すと進む ----
func _build_map(area: Rect2) -> void:
	_bottom.clear()
	lbl_phase.text = tr("地図:2 人で同じマスを押すと進む") if run["choices"].size() > 1 or int(run["at"]) < 0 else tr("地図:次のマスを押そう")
	var m: Dictionary = run["map"]
	var cols: int = m["cols"]
	var nsz := Vector2(T.px(T.MAP_NODE_PT.x), T.px(T.MAP_NODE_PT.y))
	var tag_h := T.fs(T.FS_SMALL_PT) * 1.3
	var gap := minf((area.size.x - nsz.x * cols) / maxf(1.0, cols - 1), nsz.x * 1.6)
	var total := nsz.x * cols + gap * (cols - 1)
	var x0 := area.position.x + (area.size.x - total) * 0.5
	var lane_dy := minf(nsz.y * 0.5 + tag_h + T.px(T.TAP_GAP_PT) + nsz.y * 0.5, area.size.y * 0.5 - nsz.y * 0.5 - tag_h)
	var cy := area.position.y + area.size.y * 0.5 - tag_h * 0.5
	var choices: Array = run["choices"]
	var rects := {}
	for n in m["nodes"]:
		var lane := float(n["lane"])
		var y := cy + (lane - 0.5) * 2.0 * lane_dy
		var r := Rect2(Vector2(x0 + n["col"] * (nsz.x + gap), y - nsz.y * 0.5), nsz)
		rects[n["id"]] = r
		var b := MapNode.make(self, n, _node_name(n))
		b.position = r.position; b.size = r.size
		var here: bool = int(run["at"]) == n["id"]
		var done: bool = run["visited"].has(n["id"]) and not here
		b.done = done; b.here = here
		b.disabled = not choices.has(n["id"])
		b.tooltip_text = _node_tip(n)
		var mine = run["picks"][seat]
		T.set_selected(b, mine != null and int(mine) == n["id"])
		if not b.disabled:
			b.pressed.connect(send.bind(str(n["id"])))
			buttons.append(b)
		content.add_child(b)
		var tags := []
		if here: tags.append([tr("いま"), T.C_TEXT])
		if mine != null and int(mine) == n["id"]: tags.append([tr("あなた"), T.C_TAG_ME])
		var mp = run["picks"][1 - seat]
		if mp != null and int(mp) == n["id"]: tags.append([tr("相棒"), T.C_TAG_MATE])
		var ty := r.end.y + T.px(2)
		for tg in tags:
			var l := T.label(tg[0], T.FS_SMALL_PT, T.C_INK, false)
			l.add_theme_stylebox_override("normal", T.box(tg[1], T.C_INK, 1, 1.0))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.position = Vector2(r.position.x, ty); l.size = Vector2(r.size.x, tag_h)
			content.add_child(l)
			ty += tag_h
	var segs := []
	for n in m["nodes"]:
		for nx in n["next"]:
			var a: Rect2 = rects[n["id"]]; var b: Rect2 = rects[nx]
			var walked: bool = run["visited"].has(n["id"]) and (run["visited"].has(nx))
			segs.append([Vector2(a.end.x, a.get_center().y), Vector2(b.position.x, b.get_center().y), walked])
	lines.nodes = segs
	lines.position = Vector2.ZERO; lines.size = size
	lines.queue_redraw()

func _node_tip(n: Dictionary) -> String:
	if n["battle"] != "": return tr(CD.BATTLES[n["battle"]]["name"])
	if n["event"] != "": return tr("ふしぎ")
	return _node_name(n)

# ---- 札を並べる(ごほうび・店) ----
func _offer_row(area: Rect2, ids: Array, extra: Array = []) -> Array:
	var n := ids.size()
	var csz := Vector2(T.px(T.OFFER_CARD_PT.x), minf(T.px(T.OFFER_CARD_PT.y), area.size.y - T.fs(T.FS_SMALL_PT) * 1.6))
	var gap := T.px(T.OFFER_GAP_PT)
	var x := area.position.x + area.size.x * 0.5 - (csz.x * n + gap * (n - 1)) * 0.5
	var out := []
	for i in n:
		var b := OfferCard.make(self, ids[i], extra[i] if i < extra.size() else "")
		b.position = Vector2(x + i * (csz.x + gap), area.position.y); b.size = csz
		content.add_child(b)
		out.append(b)
	return out

func _build_reward(area: Rect2) -> void:
	_bottom.clear()
	var offers = run["offers"][seat]
	lbl_phase.text = tr("ごほうび:札を 1 枚 山札へ(飛ばしてもよい)")
	if _mine_done():
		var pk: String = str(run["picks"][seat])
		lbl_phase.text = tr("ごほうび:選んだ") if pk != "skip" else tr("ごほうび:飛ばした")
		return
	var ids: Array = offers if offers is Array else []
	var cards := _offer_row(area, ids)
	for i in cards.size():
		cards[i].pressed.connect(send.bind("card:%d" % i))
		buttons.append(cards[i])
	_add_bottom("飛ばす", false, send.bind("skip"))

func _build_treasure(area: Rect2) -> void:
	_bottom.clear()
	var r: String = str(run["got"][seat].get("relic", ""))
	lbl_phase.text = tr("宝:遺物を見つけた(2 人の物)")
	_big_card(area, tr("― 宝 ―"), tr(Data.RELICS[r]["name"]) if r != "" else tr("からっぽ"), CardText.relic(r) if r != "" else tr("もう遺物は ない"))
	if not _mine_done():
		var b := _add_bottom("OK", true, send.bind("ok"))
		buttons.append(b)

func _big_card(area: Rect2, top: String, band: String, body: String) -> BattleScreen.TarotCard:
	var c := BattleScreen.TarotCard.make(self, top, band)
	c.body.text = body
	var cw := minf(T.px(T.NEW_CARD_PT.x), area.size.x)
	var chh := minf(T.px(T.NEW_CARD_PT.y), area.size.y)
	c.size = Vector2(cw, chh); c.position = Vector2(area.get_center().x - cw * 0.5, area.position.y)
	content.add_child(c)
	return c

func _build_rest(area: Rect2) -> void:
	_bottom.clear()
	var me := _me()
	if _mine_done():
		lbl_phase.text = tr("休む:ひと針 休んだ")
		return
	if sub_mode == "up":
		lbl_phase.text = tr("休む:強くする札を選ぶ")
		_card_list(area, Run.upgradable(me), "up:", true)
		_add_bottom("もどる", false, func(): sub_mode = ""; _rebuild())
		return
	lbl_phase.text = tr("休む:どちらか 1 つ")
	var bsz := Vector2(T.px(T.OFFER_CARD_PT.x * 1.3), T.px(T.OFFER_CARD_PT.y * 0.6))
	var gap := T.px(T.OFFER_GAP_PT)
	var opts := [[tr("HP をもどす") + "\n" + tr("HP +%d") % CD.REST_HEAL, send.bind("heal")],
		[tr("札を強く") + "\n" + tr("1 枚を「+」に"), func(): sub_mode = "up"; _rebuild()]]
	for i in 2:
		var b := T.button(opts[i][0], Vector2(T.OFFER_CARD_PT.x * 1.3, T.OFFER_CARD_PT.y * 0.6), i == 0)
		b.size = bsz
		b.position = Vector2(area.get_center().x - bsz.x - gap * 0.5 + i * (bsz.x + gap), area.position.y + T.px(10))
		b.pressed.connect(opts[i][1])
		b.disabled = i == 1 and Run.upgradable(me).is_empty()
		content.add_child(b)
		buttons.append(b)

## 札の名前のボタンを並べる(休むで強くする・店でけす)
func _card_list(area: Rect2, ids: Array, prefix: String, show_up: bool) -> void:
	var gap := T.px(T.TAP_GAP_PT)
	var list: Array[Button] = []
	var bsz := Vector2(T.px(T.LIST_BTN_PT.x), T.px(T.LIST_BTN_PT.y))
	for id in ids:
		var txt := _card_name(id)
		if show_up: txt += "\n→ " + CardText.short(Data.card(id + Data.UP_MARK))
		var b := T.button(txt, T.LIST_BTN_PT)
		b.tooltip_text = CardText.long(Data.card(id))
		b.pressed.connect(send.bind(prefix + id))
		bsz = bsz.max(b.get_combined_minimum_size())   # 全部同じ大きさ(いちばん長い字に合わせる)
		list.append(b)
	var per := maxi(1, int((area.size.x + gap) / (bsz.x + gap)))
	var n := list.size()
	var x0 := area.get_center().x - (minf(n, per) * (bsz.x + gap) - gap) * 0.5
	for i in n:
		var b := list[i]
		b.size = bsz
		b.position = Vector2(x0 + (i % per) * (bsz.x + gap), area.position.y + (i / per) * (bsz.y + gap))
		content.add_child(b)
		buttons.append(b)
	if n == 0:
		var l := T.label(tr("強くできる札が ない"), T.FS_BODY_PT, T.C_TEXT_SUB)
		l.position = area.position; content.add_child(l)

func _build_shop(area: Rect2) -> void:
	_bottom.clear()
	var me := _me()
	if _mine_done():
		lbl_phase.text = tr("店:出た")
		return
	if sub_mode == "remove":
		lbl_phase.text = tr("店:けす札を選ぶ(糸巻き %d)") % CD.PRICE["remove"]
		var uniq := []
		for c in me["deck"]: if not uniq.has(c): uniq.append(c)
		_card_list(area, uniq, "remove:", false)
		_add_bottom("もどる", false, func(): sub_mode = ""; _rebuild())
		return
	lbl_phase.text = tr("店:糸巻きで買う(自分の分)")
	var offers: Array = run["offers"][seat] if run["offers"][seat] is Array else []
	var ids := []; var prices := []
	for o in offers:
		ids.append(o["card"])
		prices.append(tr("売れた") if o["sold"] else tr("糸巻き %d") % o["price"])
	var cards := _offer_row(Rect2(area.position, Vector2(area.size.x * 0.7, area.size.y)), ids, prices)
	for i in cards.size():
		cards[i].disabled = offers[i]["sold"] or me["gold"] < offers[i]["price"]
		cards[i].pressed.connect(send.bind("card:%d" % i))
		buttons.append(cards[i])
	var shop: Dictionary = run.get("shop", {})
	var rx := area.position.x + area.size.x * 0.72
	var rw := area.size.x * 0.28
	var rb := T.button("", Vector2(T.OFFER_CARD_PT.x, T.TAP_PT * 1.6))
	var r: String = str(shop.get("relic", ""))
	rb.text = (tr("遺物「%s」\n糸巻き %d") % [tr(Data.RELICS[r]["name"]), CD.PRICE["relic"]]) if r != "" and not shop.get("relic_sold", false) else tr("遺物:売れた")
	rb.tooltip_text = CardText.relic(r) if r != "" else ""
	rb.disabled = r == "" or shop.get("relic_sold", false) or me["gold"] < CD.PRICE["relic"]
	rb.size = Vector2(rw, T.px(T.TAP_PT * 1.6)).max(rb.get_combined_minimum_size()); rb.position = Vector2(rx, area.position.y)
	rb.pressed.connect(send.bind("relic"))
	content.add_child(rb); buttons.append(rb)
	var del := T.button(tr("札をけす\n糸巻き %d") % CD.PRICE["remove"], Vector2(T.OFFER_CARD_PT.x, T.TAP_PT * 1.6))
	del.size = rb.size.max(del.get_combined_minimum_size()); del.position = Vector2(rx, rb.position.y + rb.size.y + T.px(T.TAP_GAP_PT))
	del.disabled = shop.get("removed", [false, false])[seat] or me["gold"] < CD.PRICE["remove"]
	del.pressed.connect(func(): sub_mode = "remove"; _rebuild())
	content.add_child(del); buttons.append(del)
	_add_bottom("出る", true, send.bind("done"))

func _build_event(area: Rect2) -> void:
	_bottom.clear()
	var ev: Dictionary = run["event"]
	var e: Dictionary = CD.EVENTS[ev["key"]]
	lbl_phase.text = tr("ふしぎ:2 人が同じ物を選ぶと おそろい のおまけ")
	var cw := minf(T.px(T.NEW_CARD_PT.x), area.size.x * 0.45)
	var c := BattleScreen.TarotCard.make(self, tr("― ふしぎ ―"), tr(e["name"]))
	c.size = Vector2(cw, minf(T.px(T.NEW_CARD_PT.y), area.size.y)); c.position = area.position + Vector2(area.size.x * 0.05, 0)
	content.add_child(c)
	if ev.get("done", false):
		var mine: Dictionary = ev["result"][seat]
		var txt := tr(e["text"]) + "\n" + (tr("おそろい!") if ev.get("same", false) else tr("ちがう物を選んだ"))
		c.body.text = txt
		var got := []
		for k in mine:
			match k:
				"hp": got.append(tr("HP %+d") % mine[k])
				"gold": got.append(tr("糸巻き %+d") % mine[k])
				"card": got.append(tr("「%s」を山札へ") % _card_name(mine[k]))
				"up": got.append(tr("「%s」に強くした") % _card_name(mine[k]))
				"removed": got.append(tr("「%s」をけした") % _card_name(mine[k]))
				"next_block": got.append(tr("次の戦いのはじめ 守り %d") % mine[k])
				"relic": got.append(tr("遺物「%s」") % tr(Data.RELICS[mine[k]]["name"]))
		lbl_got.text = "・".join(got) if not got.is_empty() else tr("何も おきなかった")
		if run["picks"][seat] == null: buttons.append(_add_bottom("OK", true, send.bind("ok")))
		return
	c.body.text = tr(e["text"])
	if _mine_done():
		lbl_phase.text = tr("ふしぎ:「%s」を選んだ") % tr(e[run["picks"][seat]]["label"])
		return
	var bx := c.position.x + c.size.x + T.px(T.OFFER_GAP_PT * 2)
	var bw := area.end.x - bx
	var bh := T.px(T.TAP_PT * 1.4)
	for i in 2:
		var key: String = ["a", "b"][i]
		var b := T.button("%d  %s\n%s" % [i + 1, tr(e[key]["label"]), _fx_text(e[key]["fx"])], Vector2(T.OFFER_CARD_PT.x * 1.5, T.TAP_PT * 1.4))
		b.size = Vector2(bw, bh).max(b.get_combined_minimum_size())
		b.position = Vector2(bx, area.position.y + i * (bh + T.px(T.TAP_GAP_PT * 2)))
		b.disabled = _me()["gold"] < int(e[key].get("gold_need", 0))
		b.pressed.connect(send.bind(key))
		content.add_child(b); buttons.append(b)

func _fx_text(fx: Dictionary) -> String:
	var parts := []
	for k in fx:
		match k:
			"hp": parts.append(tr("HP %+d") % fx[k])
			"gold": parts.append(tr("糸巻き %+d") % fx[k])
			"card": parts.append(tr("札 1 枚"))
			"upgrade": parts.append(tr("札 1 枚を強く"))
			"remove": parts.append(tr("はじめの札を 1 枚けす"))
			"next_block": parts.append(tr("次の戦い 守り %d") % fx[k])
			"relic": parts.append(tr("遺物"))
	return "・".join(parts)

func _build_chapter_clear(area: Rect2) -> void:
	_bottom.clear()
	lbl_phase.text = tr("章の終わり")
	var nxt: Dictionary = CD.CHAPTERS[mini(int(run["chapter"]), CD.CHAPTERS.size() - 1)]
	_big_card(area, tr("― %d 章 ―") % int(run["chapter"]), tr("クリア"), tr("ほら、色が もどってきた。") + "\n" + tr("次は「%s」。HP が もどる。") % tr(nxt["name"]))
	if not _mine_done(): buttons.append(_add_bottom("次の章へ", true, send.bind("ok")))

func _build_clear(area: Rect2) -> void:
	_bottom.clear()
	lbl_phase.text = tr("おしまい")
	_big_card(area, tr("― ともしといと ―"), tr("全部 クリア"), tr("勝った戦い %d・ターン %d・やり直し %d") % [int(run["battles_won"]), int(run["turns"]), int(run["retries"])])
	buttons.append(_add_bottom("はじめから", true, press_again))
	btn_title = _add_bottom("タイトルへ", false, press_title)

# ---- 押せる物の一覧(点検のテストが使う) ----
func tappables() -> Array:
	var out := []
	for c in content.get_children():
		if c is Button and c.visible and not c.is_queued_for_deletion(): out.append(c)
	out.append(btn_menu)
	return out

## いま押せるマスや札(自動の手・キーの数字の順)
func choice_buttons() -> Array:
	return buttons.filter(func(b): return is_instance_valid(b) and not b.disabled)

# ---- キーボード・マウス(パソコン) ----
func _keys_text() -> String:
	if not Device.pc(): return ""
	return tr("1〜9 選ぶ・Enter 決める・Esc メニュー")

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo or not is_visible_in_tree(): return
	var k: Key = e.physical_keycode
	if k >= KEY_1 and k <= KEY_9:
		var bs := choice_buttons()
		var i := int(k - KEY_1)
		if i < bs.size(): bs[i].pressed.emit(); get_viewport().set_input_as_handled()
	elif k in [KEY_ENTER, KEY_KP_ENTER] and btn_main and not btn_main.disabled:
		btn_main.pressed.emit(); get_viewport().set_input_as_handled()
	elif k == KEY_BACKSPACE and sub_mode != "":
		sub_mode = ""; _rebuild(); get_viewport().set_input_as_handled()

# ---- 自動の手(試し):相棒と同じマス・ごほうびは 1 枚目・休むは HP か強く・店は出る・ふしぎは a ----
func _auto_step() -> void:
	if run["phase"] == "clear" or (run["phase"] != "map" and run["picks"][seat] != null): return
	if run["phase"] == "map" and run["picks"][seat] != null and run["picks"][seat] == run["picks"][1 - seat]: return
	_auto_busy = true
	await get_tree().create_timer(auto_delay).timeout
	if net == null or not is_inside_tree(): _auto_busy = false; return
	var mate = run["picks"][1 - seat]
	var pick := LocalNet.auto_pick(run, seat, str(mate) if run["phase"] == "map" and mate != null else "")
	if run["phase"] == "map" and run["picks"][seat] != null and str(run["picks"][seat]) == pick:
		_auto_busy = false; return
	if pick != "":
		var b := _button_for(pick)
		if auto_input == "touch" and b: await _send_touch(b.get_global_rect().get_center())
		elif auto_input == "keys" and b:
			var i := choice_buttons().find(b)
			if i >= 0 and i < 9: await _send_key(KEY_1 + i)
			elif b == btn_main: await _send_key(KEY_ENTER)
			else: b.pressed.emit()
		else: send(pick)
		print("[run %d] AUTO PICK %s %s" % [seat, run["phase"], pick])
	await get_tree().create_timer(auto_delay).timeout
	_auto_busy = false

func _button_for(pick: String) -> Button:
	match run["phase"]:
		"map":
			for b in buttons: if b is MapNode and str(b.node_id) == pick: return b
		"reward":
			if pick.begins_with("card:"):
				var i := int(pick.substr(5))
				return buttons[i] if i < buttons.size() else null
			for b in _bottom: if not b.disabled and b != btn_main: return b
	return btn_main

func _send_touch(p: Vector2) -> void:
	var wp := get_viewport().get_final_transform() * p
	for down in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = 0; e.position = wp; e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame; await get_tree().process_frame

func _send_key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame; await get_tree().process_frame

func _log(s: String) -> void:
	log_lines.append(s)
	if log_lines.size() > 30: log_lines.pop_front()
	print("[run %d] %s" % [seat, s])

# ---- 小さな部品 ----

## 地図のマスをつなぐ線(通った道は暗く・これからの道は紙の色の点線)
class MapLines extends Control:
	var nodes: Array = []
	func _draw() -> void:
		for s in nodes:
			var a: Vector2 = s[0]; var b: Vector2 = s[1]
			if s[2]:
				draw_line(a, b, BattleTheme.C_MAP_DONE, 4.0)
			else:
				var L := a.distance_to(b)
				var d := (b - a) / maxf(L, 1.0)
				var t := 0.0
				while t < L:
					draw_line(a + d * t, a + d * minf(t + 8.0, L), BattleTheme.C_MAP_LINE, 3.0)
					t += 14.0

## 地図のマス(小さなタロットの札):上に種類の印・下に種類の名前。通った = うすく・いま = 太い枠
class MapNode extends Button:
	var node_id := -1
	var kind := ""
	var done := false
	var here := false
	static func make(_owner: Node, n: Dictionary, label: String) -> MapNode:
		var b := MapNode.new()
		var t := BattleTheme.button(label, BattleTheme.MAP_NODE_PT)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, t.get_theme_stylebox(st))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
			b.add_theme_color_override(c, t.get_theme_color(c))
		b.add_theme_font_override("font", UiTheme.font())
		b.add_theme_font_size_override("font_size", BattleTheme.fs(BattleTheme.FS_SMALL_PT + 1)); b.set_meta("fs_pt", BattleTheme.FS_SMALL_PT + 1)
		t.free()
		b.text = label
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.node_id = n["id"]; b.kind = n["kind"]
		b.custom_minimum_size = Vector2(BattleTheme.px(BattleTheme.MAP_NODE_PT.x), BattleTheme.px(BattleTheme.MAP_NODE_PT.y))
		return b
	func _draw() -> void:
		var ic := size.x * 0.34
		var r := Rect2(Vector2(size.x * 0.5 - ic * 0.5, size.y * 0.12), Vector2(ic, ic))
		var col := BattleTheme.C_TEXT_OFF if (disabled and not here) else BattleTheme.C_TEXT_WARM
		BattleScreen.CardTop.draw_kind(self, RunScreen.KIND_ICON.get(kind, "rays"), r, col)
		if kind in ["elite", "boss"]:
			draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), BattleTheme.C_TEXT_BAD, false, 3.0 if kind == "boss" else 2.0)
		if here: draw_rect(Rect2(Vector2.ZERO, size), BattleTheme.C_TAG_ME, false, 4.0)
		if done: draw_rect(Rect2(Vector2.ZERO, size), Color(BattleTheme.C_SCREEN_BG, 0.45))

## ごほうび・店の札(タロットの札の形のボタン):上の帯に種類の色と印・力、名前、短い字、説明、(店は値段)
class OfferCard extends Button:
	var id := ""
	var price := ""
	static func make(_owner: Node, card_id: String, price_text: String) -> OfferCard:
		var b := OfferCard.new()
		var t := BattleTheme.button("", BattleTheme.OFFER_CARD_PT)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, t.get_theme_stylebox(st))
		t.free()
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.clip_contents = true
		b.id = card_id; b.price = price_text
		var cd := BattleScreen.Data.card(card_id)
		b.tooltip_text = CardText.long(cd)
		var col := VBoxContainer.new(); col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.set_anchors_preset(Control.PRESET_FULL_RECT)
		col.add_theme_constant_override("separation", int(BattleTheme.px(2)))
		var top := BattleScreen.CardTop.new(); top.custom_minimum_size.y = BattleTheme.px(BattleTheme.COST_DOT_PT + 6)
		top.kind = cd["kind"]; top.cost = cd["cost"]; top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(top)
		var name_l := BattleTheme.label(TranslationServer.translate(BattleScreen.Data.CARDS[cd["base"]]["name"]) + (BattleScreen.Data.UP_MARK if card_id.ends_with(BattleScreen.Data.UP_MARK) else ""), BattleTheme.FS_HEAD_PT, BattleTheme.C_TEXT_HI, false)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(name_l)
		var kind_l := BattleTheme.label("%s・%s" % [CardText.kind_name(cd), CardText.short(cd)], BattleTheme.FS_SMALL_PT, BattleTheme.C_TEXT_WARM, false)
		kind_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(kind_l)
		if price_text != "":   # 値段は説明より上(説明が長くても隠れない)
			var pl := BattleTheme.label(price_text, BattleTheme.FS_BODY_PT, BattleTheme.C_TEXT_WARM, false)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(pl)
		var body := BattleTheme.label(CardText.long(cd), BattleTheme.FS_SMALL_PT, BattleTheme.C_TEXT, false)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.clip_text = true
		body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(body)
		b.add_child(col)
		var pad := BattleTheme.px(4)
		col.offset_left = pad; col.offset_right = -pad; col.offset_top = pad; col.offset_bottom = -pad
		return b

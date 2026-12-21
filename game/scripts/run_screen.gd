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
const AutoPlayer := preload("res://scripts/battle/auto_player.gd")
const KD := preload("res://rules/data/keepsake_data.gd")

const KIND_LABEL := {"battle": "戦い", "elite": "強い敵", "treasure": "宝", "event": "ふしぎ", "shop": "店", "rest": "休む", "boss": "ボス"}
const KIND_ICON := {"battle": "needle", "elite": "needle", "boss": "needle", "treasure": "lantern", "rest": "lantern", "event": "rays", "shop": "foot"}
const Scenes := preload("res://scripts/run_scenes.gd")
const RunWidgets := preload("res://scripts/run_widgets.gd")
const MapLines := RunWidgets.MapLines
const MapNode := RunWidgets.MapNode
const OfferCard := RunWidgets.OfferCard

var net
var seat := 0
var run := {}
var auto := false
var auto_delay := 0.35
var leave_note := ""
var sub_mode := ""         # 休む:"up"(強くする札を選ぶ)・店:"remove"(けす札を選ぶ)
var _queue := []
var _auto_busy := false
var _closed_why := ""
var _again_sent := false
var log_lines: Array[String] = []

const PAPER_SHADER := preload("res://shaders/run_paper.gdshader")
var bg: ColorRect
var lbl_title: Label; var lbl_phase: Label; var lbl_me: Label; var lbl_mate: Label; var lbl_relics: Label
var lbl_hint: Label; var lbl_keys: Label; var lbl_got: Label
var btn_menu: Button
var btn_nest: Button       # 右上「灯の間」(2 人の部屋 scripts/ui/nest_screen.gd を地図の上にかぶせる)
var nest: NestScreen
var talk: TalkBox          # 章の終わりの会話
var content: Control       # 場面ごとの中身(作り直す)
var lines: MapLines
var buttons: Array[Button] = []   # 数字キーで押せる順
var btn_main: Button       # Enter で押すボタン
var btn_title: Button

func _ready() -> void:
	T.use_text_size(str(Gfx.settings.get("text_size", "small")))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	bg = ColorRect.new(); bg.color = T.C_SCREEN_BG; bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new(); mat.shader = PAPER_SHADER    # 暗い古紙(作者 2026-12-15)
	mat.set_shader_parameter("dark", T.C_RUN_PAPER_DARK); mat.set_shader_parameter("light", T.C_RUN_PAPER_LIGHT)
	bg.material = mat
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
	btn_nest = T.button(tr("灯の間"), T.NEST_BTN_PT)
	btn_nest.pressed.connect(open_nest)
	add_child(btn_nest)
	get_viewport().size_changed.connect(_rebuild)

## 始める。msg = サーバーの "run"
func start(n, my_seat: int, msg: Dictionary) -> void:
	net = n; seat = my_seat
	Nest.net = n
	Nest.hello()          # 相棒に印を知らせる → 相棒が 2 人の部屋を送ってくる(scripts/nest.gd)
	_queue = msg.get("_queue", [])
	_apply(msg)

func _apply(msg: Dictionary) -> void:
	run = msg["run"]
	PairSave.keep(msg, seat)     # 2 人のセーブ(save・cleared があれば。scripts/pair_save.gd)
	sub_mode = ""
	_again_sent = false
	_log("%s(%d 章・step %d)" % [run["phase"], run["chapter"], run["step"]])
	var g: Dictionary = run.get("got", [{}, {}])[seat] if run.get("got", []).size() > seat else {}
	if str(g.get("keepsake", "")) != "" and Nest.gain(str(g["keepsake"])): Sfx.play(self, "relic")   # 思い出の品は 2 人の部屋へ
	_rebuild()
	if run["phase"] in ["chapter_clear", "clear"]: _chapter_talk()

## 章の終わりの会話(この端末で 1 回だけ)
func _chapter_talk() -> void:
	var key := "chapter_%d" % int(run["chapter"])
	if talk or StoryBook.seen(key) or not KD.CHAPTER_TALK.has(int(run["chapter"])): return
	StoryBook.mark(key)
	talk = TalkBox.new(); talk.lines = KD.CHAPTER_TALK[int(run["chapter"])]; talk.auto = auto
	talk.finished.connect(func(_s: bool): talk.queue_free(); talk = null)
	add_child(talk)

## 2 人の部屋を開く(地図の上にかぶせる。地図はそのまま)
func open_nest() -> void:
	if nest: return
	Sfx.play(self, "ui_tap")
	nest = NestScreen.new()
	nest.closed.connect(func(): nest = null; _rebuild())
	add_child(nest)

# ---- 毎フレーム ----
func _process(_dt: float) -> void:
	if net == null: return
	var msgs: Array = _queue + net.poll()
	_queue = []
	for i in msgs.size():
		var msg: Dictionary = msgs[i]
		match msg["t"]:
			"run": _apply(msg)
			"pal":
				Nest.receive(msg)
				if nest == null and str(msg.get("kind", "")) in ["in", "out"]: lbl_hint.text = _status_text()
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

var _art_ch := -1
func _set_art(ch: int) -> void:     # 章の絵(battle_theme.gd の RUN_ART)。無い章は古紙だけ
	if ch == _art_ch: return
	_art_ch = ch
	var mat := bg.material as ShaderMaterial
	var path: String = T.RUN_ART[ch - 1] if ch >= 1 and ch <= T.RUN_ART.size() else ""
	var tex: Texture2D = load(path) if path != "" and ResourceLoader.exists(path) else null
	mat.set_shader_parameter("art", tex)
	mat.set_shader_parameter("use_art", 1.0 if tex else 0.0)
	mat.set_shader_parameter("art_aspect", T.RUN_ART_ASPECT)
	mat.set_shader_parameter("art_shade", T.RUN_ART_SHADE)

func _rebuild() -> void:
	if run.is_empty(): return
	var W := get_viewport_rect().size.x
	var H := get_viewport_rect().size.y
	size = Vector2(W, H)
	(bg.material as ShaderMaterial).set_shader_parameter("aspect", W / maxf(H, 1.0))
	_set_art(int(run["chapter"]))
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
	var ns := Vector2(T.px(T.NEST_BTN_PT.x), T.px(T.NEST_BTN_PT.y)).max(btn_nest.get_combined_minimum_size())
	btn_nest.size = ns; btn_nest.position = Vector2(btn_menu.position.x - T.px(T.TAP_GAP_PT) - ns.x, top)
	var sw := btn_nest.position.x - T.px(T.TAP_GAP_PT) - side
	lbl_me.size = Vector2(sw, T.fs(T.FS_SMALL_PT) * 1.4); lbl_me.position = Vector2(btn_nest.position.x - T.px(T.TAP_GAP_PT) - sw, top)
	lbl_mate.size = lbl_me.size; lbl_mate.position = lbl_me.position + Vector2(0, lbl_me.size.y)
	var names := []
	for r in run["relics"]: names.append(tr(Data.RELICS[r]["name"]))
	lbl_relics.text = (tr("遺物:%s") % "・".join(names)) if not names.is_empty() else ""
	lbl_relics.position = Vector2(lbl_mate.position.x + lbl_mate.size.x * 0.3, lbl_mate.position.y + lbl_mate.size.y)
	lbl_relics.size = Vector2(lbl_mate.size.x * 0.7, T.fs(T.FS_SMALL_PT) * 1.4)
	lbl_relics.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var port := T.is_portrait()
	if port:   # 縦持ち:1 段目 = 章の名前・灯の間・メニュー/その下に 自分・相棒・遺物を 1 行ずつ 横いっぱい
		lbl_title.size.x = btn_nest.position.x - T.px(T.TAP_GAP_PT) - side
		var ly := top + ms.y + T.px(4)
		var lh := T.fs(T.FS_SMALL_PT) * 1.4
		for l in [lbl_me, lbl_mate, lbl_relics]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			l.position = Vector2(side, ly); l.size = Vector2(R - side, lh)
			if l.text != "": ly += lh
		lbl_title.set_meta("under", ly)
	lbl_phase.position = Vector2(side, lbl_title.position.y + lbl_title.size.y); lbl_phase.size = Vector2(W * 0.5, T.fs(T.FS_BODY_PT) * 1.4)
	if port: lbl_phase.position.y = float(lbl_title.get_meta("under")) + T.px(4); lbl_phase.size.x = R - side
	lbl_got.text = _got_text()
	lbl_got.position = Vector2(side, lbl_phase.position.y + lbl_phase.size.y); lbl_got.size = Vector2((R - side) if port else W * 0.5, T.fs(T.FS_BODY_PT) * 1.4)
	var area := Rect2(side, lbl_got.position.y + lbl_got.size.y + T.px(6), R - side, 0)
	if port: area.position.y = lbl_got.position.y + T.fs(T.FS_BODY_PT) * 1.4 * (1.0 if lbl_got.text != "" else 0.0) + T.px(6)   # 折り返す字の箱の高さは前の幅で決まることがあるので、行の高さで数える
	var btn_h := T.px(T.RUN_BTN_PT.y)
	area.size.y = bottom - btn_h - T.px(T.TAP_GAP_PT * 1.5) - area.position.y
	lbl_hint.size = Vector2(W * 0.45, btn_h); lbl_hint.position = Vector2(side, bottom - btn_h)
	if port:   # 縦持ち:様子の 1 行は 下のボタンの段の上に 横いっぱい
		var hh := T.fs(T.FS_BODY_PT) * 1.5
		area.size.y -= hh
		lbl_hint.size = Vector2(R - side, hh); lbl_hint.position = Vector2(side, bottom - btn_h - T.px(T.TAP_GAP_PT) - hh)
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
	if port:
		if btn_title: btn_title.position.x = side
	elif btn_title:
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
	T.ink_outline(self)
	if nest: move_child(nest, -1)
	if talk: move_child(talk, -1)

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
	if Nest.mate_here and nest == null: return tr("相棒が 灯の間にいる(右上の「灯の間」)")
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
	if g.has("gold") and int(g["gold"]) > 0: parts.append(tr("糸巻き +%d(店で使う)") % g["gold"])   # 作者 2026-12-15「何に使うかわからない」
	if g.has("relic") and str(g["relic"]) != "": parts.append(tr("遺物「%s」") % tr(Data.RELICS[g["relic"]]["name"]))
	if str(g.get("keepsake", "")) != "": parts.append(tr("思い出の品「%s」(灯の間に飾った)") % tr(KD.ITEMS[g["keepsake"]]["name"]))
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

# ---- 場面ごとの画面(地図・ごほうび・宝・休む・店・ふしぎ・章の終わり)(run_scenes.gd)----
func _build_map(area: Rect2) -> void: Scenes._build_map(self, area)
func _build_reward(area: Rect2) -> void: Scenes._build_reward(self, area)
func _build_treasure(area: Rect2) -> void: Scenes._build_treasure(self, area)
func _build_rest(area: Rect2) -> void: Scenes._build_rest(self, area)
func _build_shop(area: Rect2) -> void: Scenes._build_shop(self, area)
func _build_event(area: Rect2) -> void: Scenes._build_event(self, area)
func _build_chapter_clear(area: Rect2) -> void: Scenes._build_chapter_clear(self, area)
func _build_clear(area: Rect2) -> void: Scenes._build_clear(self, area)

# ---- 押せる物の一覧(点検のテストが使う) ----
func tappables() -> Array:
	var out := []
	for c in content.get_children():
		if c is Button and c.visible and not c.is_queued_for_deletion(): out.append(c)
	out.append(btn_menu)
	out.append(btn_nest)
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
	if nest or talk: return       # 部屋・会話の窓の下の地図は押さない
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
	var pick := AutoPlayer.pick_step(run, seat, str(mate) if run["phase"] == "map" and mate != null else "")
	if run["phase"] == "map" and run["picks"][seat] != null and str(run["picks"][seat]) == pick:
		_auto_busy = false; return
	if pick != "":
		send(pick)
		print("[run %d] AUTO PICK %s %s" % [seat, run["phase"], pick])
	await get_tree().create_timer(auto_delay).timeout
	_auto_busy = false

func _log(s: String) -> void:
	log_lines.append(s)
	if log_lines.size() > 30: log_lines.pop_front()
	print("[run %d] %s" % [seat, s])


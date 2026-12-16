extends Control
class_name NestScreen
## 2 人の部屋(作者 2026-12-15「二人専用のお部屋…ブリキのおもちゃが置いてあって 飾る場所を移動できたり」「共有してカップルが楽しめるように」)。
## 地図の画面(戦いのあいだ以外)の右上「灯の間」で、地図の上にかぶせて開く。地図はそのまま(相棒は地図で待てる・もどれば続き)。
## 品を押す → 置きたい所(光る丸)か ほかの品を押す → 動く(入れかえ)。品を選んでいる間は「思い出す」で その品の会話。
## 部屋の中身と相棒とのそろえ方は scripts/nest.gd(Nest)。相棒が動かすと すぐ描き直す。数字と色は battle_theme.gd(T)の NEST_*。
## 右上「記録」→ 相棒ごとの記録(NestSlots:書き出し・読みこみ)。
## 部屋の絵と品の絵は いまは画面で描く仮の物(HAKO の型ができたら絵にかえる)。

signal closed

const T := preload("res://scripts/ui/battle_theme.gd")
const KD := preload("res://rules/data/keepsake_data.gd")

var pick := ""                  # 選んでいる品
var _rev := -1
var _art: RoomArt
var _spots := {}                # 所 → Button(置ける所の印)
var _items := {}                # 品 → ItemButton
var lbl_title: Label; var lbl_mate: Label; var lbl_hint: Label
var btn_back: Button; var btn_talk: Button; var btn_slots: Button
var talk: TalkBox
var slots: NestSlots

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = T.C_SCREEN_BG; bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_art = RoomArt.new(); _art.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_art)
	for s in KD.SPOTS:
		var b := Button.new(); b.flat = true; b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(_on_spot.bind(s))
		b.draw.connect(_draw_spot.bind(b, s))
		add_child(b); _spots[s] = b
	lbl_title = T.label(tr("灯の間"), T.FS_HEAD_PT, T.C_TEXT_HI); add_child(lbl_title)
	lbl_mate = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB); add_child(lbl_mate)
	lbl_mate.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_hint = T.label("", T.FS_BODY_PT, T.C_TEXT); add_child(lbl_hint)
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	btn_back = T.keyable(T.button("もどる", T.RUN_BTN_PT)); btn_back.pressed.connect(close)
	add_child(btn_back)
	btn_talk = T.keyable(T.button("思い出す", T.RUN_BTN_PT, true)); btn_talk.pressed.connect(_remember)
	add_child(btn_talk)
	btn_slots = T.keyable(T.button("記録", T.NEST_SLOT_OPEN_PT)); btn_slots.pressed.connect(_open_slots)
	add_child(btn_slots)
	get_viewport().size_changed.connect(_rebuild)
	Nest.send_here(true)
	_rebuild()

func close() -> void:
	if slots: slots.close(); return       # 記録が開いていれば先にそちらを閉じる
	Nest.send_here(false)
	Sfx.play(self, "ui_back")
	closed.emit()
	queue_free()

func _process(_dt: float) -> void:
	if Nest.rev != _rev: _rebuild()

func _rebuild() -> void:
	_rev = Nest.rev
	var W := get_viewport_rect().size.x
	var H := get_viewport_rect().size.y
	size = Vector2(W, H)
	var side := T.side_px()
	var top := T.px(T.HUD_TOP_PT)
	var bottom := H - T.bottom_px()
	var btn_h := T.px(T.RUN_BTN_PT.y)
	lbl_title.position = Vector2(side, top); lbl_title.size = Vector2(W * 0.4, T.fs(T.FS_HEAD_PT) * 1.4)
	lbl_mate.text = tr("相棒も 灯の間にいる") if Nest.mate_here else (tr("相棒は 地図にいる") if Nest.mate != "" else "")
	btn_slots.size = Vector2(T.px(T.NEST_SLOT_OPEN_PT.x), T.px(T.NEST_SLOT_OPEN_PT.y)).max(btn_slots.get_combined_minimum_size()); btn_slots.position = Vector2(W - side - btn_slots.size.x, top)
	lbl_mate.position = Vector2(W * 0.5, top); lbl_mate.size = Vector2(btn_slots.position.x - T.px(T.TAP_GAP_PT) - W * 0.5, T.fs(T.FS_SMALL_PT) * 1.4)
	var port := T.is_portrait()
	if port:   # 縦持ち:切り欠きの下から・相棒の様子は題の下の行
		top = T.top_px()
		lbl_title.position.y = top; btn_slots.position.y = top
		lbl_mate.position = Vector2(side, top + maxf(lbl_title.size.y, btn_slots.size.y)); lbl_mate.size.x = W - side * 2.0
	var hint_h := T.fs(T.FS_BODY_PT) * 2.8 if port else 0.0   # 縦持ち:案内は下のボタンの上に 横いっぱい
	var art := Rect2(side, maxf(lbl_mate.position.y + lbl_mate.size.y if port else lbl_title.position.y + lbl_title.size.y, btn_slots.position.y + btn_slots.size.y) + T.px(4), W - side * 2.0, 0)
	art.size.y = bottom - btn_h - T.px(T.TAP_GAP_PT) - hint_h - art.position.y
	_art.position = art.position; _art.size = art.size; _art.queue_redraw()
	# 品
	if pick != "" and not Nest.items().has(pick): pick = ""
	for k in _items.keys():
		if not Nest.items().has(k) or Nest.spot_of(k) == "": _items[k].queue_free(); _items.erase(k)
	var isz := T.px(T.NEST_ITEM_PT)
	for s in KD.SPOTS:
		var c: Vector2 = art.position + art.size * (T.NEST_SPOTS[s] as Vector2)
		var sb: Button = _spots[s]
		sb.size = Vector2(isz, isz); sb.position = c - Vector2(isz * 0.5, isz)
		sb.visible = pick != "" and Nest.spot_of(pick) != s and Nest.item_at(s) == ""
		sb.queue_redraw()
		var it := Nest.item_at(s)
		if it == "": continue
		if not _items.has(it):
			var ib := ItemButton.new(); ib.key = it
			ib.pressed.connect(_on_item.bind(it))
			add_child(ib); _items[it] = ib
		var b: ItemButton = _items[it]
		b.size = Vector2(isz, isz); b.position = c - Vector2(isz * 0.5, isz)
		b.picked = it == pick; b.queue_redraw()
	# 下
	btn_back.size = Vector2(T.px(T.RUN_BTN_PT.x), btn_h); btn_back.position = Vector2(side, bottom - btn_h)
	btn_talk.size = btn_back.size; btn_talk.position = Vector2(W - side - btn_talk.size.x, bottom - btn_h)
	btn_talk.visible = pick != ""
	lbl_hint.position = Vector2(btn_back.position.x + btn_back.size.x + T.px(T.TAP_GAP_PT), bottom - btn_h)
	lbl_hint.size = Vector2(btn_talk.position.x - T.px(T.TAP_GAP_PT) - lbl_hint.position.x, btn_h)
	if port: lbl_hint.position = Vector2(side, bottom - btn_h - T.px(T.TAP_GAP_PT) - hint_h); lbl_hint.size = Vector2(W - side * 2.0, hint_h)
	lbl_hint.text = _hint()
	if talk: move_child(talk, -1)
	if slots: move_child(slots, -1)
	T.refont(self)

func _hint() -> String:
	if Nest.items().is_empty(): return tr("まだ何も無い。強い敵やボスをたおすと、思い出の品がもどってくる。")
	if Nest.note != "":
		var n := tr(Nest.note); Nest.note = ""; return n
	if pick != "": return tr("「%s」:置きたい所か、ほかの品を押す") % tr(KD.ITEMS[pick]["name"])
	return tr("品を押すと、飾る所を動かせる")

func _on_item(it: String) -> void:
	if talk: return
	if pick == "" or pick == it:
		pick = "" if pick == it else it
		Sfx.play(self, "card_select" if pick != "" else "card_unselect")
	else:
		Nest.move(pick, Nest.spot_of(it))     # 入れかえ
		Sfx.play(self, "card_decide")
		pick = ""
	_rebuild()

func _on_spot(s: String) -> void:
	if pick == "" or talk: return
	Nest.move(pick, s)
	Sfx.play(self, "card_decide")
	pick = ""
	_rebuild()

func _open_slots() -> void:
	if slots or talk: return
	Sfx.play(self, "ui_tap")
	pick = ""
	slots = NestSlots.new()
	slots.closed.connect(func(): slots = null; _rebuild())
	add_child(slots)

func _remember() -> void:
	if pick == "" or talk: return
	talk = TalkBox.new(); talk.lines = KD.ITEMS[pick]["talk"]
	talk.finished.connect(func(_s: bool): talk.queue_free(); talk = null)
	add_child(talk)

func _draw_spot(b: Button, _s: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	b.draw_arc(Vector2(r.size.x * 0.5, r.size.y * 0.75), r.size.x * 0.34, 0, TAU, 32, T.C_NEST_SPOT, T.px(2.0))

## 部屋の絵(仮:画面で描く。壁・窓・棚・机・床・じゅうたん)
class RoomArt extends Control:
	func _draw() -> void:
		var w := size.x; var h := size.y
		draw_rect(Rect2(0, 0, w, h * 0.72), T.C_NEST_WALL)
		draw_rect(Rect2(0, h * 0.60, w, h * 0.12), T.C_NEST_WALL_LOW)
		draw_rect(Rect2(0, h * 0.72, w, h * 0.28), T.C_NEST_FLOOR)
		draw_rect(Rect2(w * 0.08, h * 0.80, w * 0.56, h * 0.16), T.C_NEST_RUG)
		var win := Rect2(w * 0.52, h * 0.08, w * 0.24, h * 0.32)     # 窓(外は夕ぐれ)
		draw_rect(Rect2(win.position, Vector2(win.size.x, win.size.y * 0.5)), T.C_NEST_WINDOW[0])
		draw_rect(Rect2(win.position + Vector2(0, win.size.y * 0.5), Vector2(win.size.x, win.size.y * 0.5)), T.C_NEST_WINDOW[1])
		draw_rect(win, T.C_NEST_WOOD, false, 6.0)
		draw_line(Vector2(win.get_center().x, win.position.y), Vector2(win.get_center().x, win.end.y), T.C_NEST_WOOD, 4.0)
		draw_line(Vector2(win.position.x, win.get_center().y), Vector2(win.end.x, win.get_center().y), T.C_NEST_WOOD, 4.0)
		draw_rect(Rect2(w * 0.50, h * 0.40, w * 0.28, h * 0.03), T.C_NEST_WOOD)          # 窓辺の板
		draw_rect(Rect2(w * 0.05, h * 0.30, w * 0.40, h * 0.03), T.C_NEST_WOOD)          # 棚の板
		draw_rect(Rect2(w * 0.05, h * 0.48, w * 0.40, h * 0.03), T.C_NEST_WOOD)
		for x in [0.05, 0.435]: draw_rect(Rect2(w * x, h * 0.30, w * 0.015, h * 0.21), T.C_NEST_WOOD)
		draw_rect(Rect2(w * 0.72, h * 0.60, w * 0.25, h * 0.035), T.C_NEST_WOOD)          # 机
		for x in [0.74, 0.94]: draw_rect(Rect2(w * x, h * 0.635, w * 0.012, h * 0.22), T.C_NEST_WOOD)

## 品(仮の絵:画面で描く。押せる)
class ItemButton extends Button:
	var key := ""
	var picked := false
	func _init() -> void:
		flat = true; focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]: add_theme_stylebox_override(st, StyleBoxEmpty.new())
	func _draw() -> void:
		var s := size.x
		var c: Array = T.C_NEST_ITEM.get(key, [T.C_TEXT, T.C_TEXT_SUB, T.C_INK])
		var base := Vector2(s * 0.5, s)          # 足もと
		if picked: draw_arc(base - Vector2(0, s * 0.45), s * 0.52, 0, TAU, 40, T.C_NEST_PICK, 3.0)
		match key:
			"yarn":
				var o := base - Vector2(0, s * 0.3)
				draw_circle(o, s * 0.28, c[0])
				for k in 3: draw_arc(o, s * (0.10 + k * 0.07), -0.6 + k, 1.8 + k, 12, c[1], 2.0)
				draw_line(o + Vector2(s * 0.26, s * 0.1), base + Vector2(s * 0.45, 0), c[1], 2.0)
			"crown":
				var y := base.y - s * 0.08
				var pts := PackedVector2Array([Vector2(s * 0.14, y), Vector2(s * 0.86, y), Vector2(s * 0.86, y - s * 0.46),
					Vector2(s * 0.68, y - s * 0.26), Vector2(s * 0.5, y - s * 0.52), Vector2(s * 0.32, y - s * 0.26), Vector2(s * 0.14, y - s * 0.46)])
				draw_colored_polygon(pts, c[0])
				pts.append(pts[0]); draw_polyline(pts, c[2], 2.0)
				draw_circle(Vector2(s * 0.5, y - s * 0.16), s * 0.06, c[1])
			"train":
				var y := base.y - s * 0.14
				draw_rect(Rect2(s * 0.08, y - s * 0.26, s * 0.56, s * 0.26), c[0])
				draw_rect(Rect2(s * 0.58, y - s * 0.44, s * 0.32, s * 0.44), c[1])
				draw_rect(Rect2(s * 0.18, y - s * 0.40, s * 0.09, s * 0.14), c[2])
				for x in [0.22, 0.48, 0.74]: draw_circle(Vector2(s * x, y + s * 0.02), s * 0.09, c[2])
			"tin_doll":
				var y := base.y - s * 0.06
				draw_rect(Rect2(s * 0.36, y - s * 0.20, s * 0.08, s * 0.20), c[2])
				draw_rect(Rect2(s * 0.56, y - s * 0.20, s * 0.08, s * 0.20), c[2])
				draw_rect(Rect2(s * 0.32, y - s * 0.52, s * 0.36, s * 0.34), c[0])
				draw_circle(Vector2(s * 0.5, y - s * 0.64), s * 0.13, c[0])
				draw_rect(Rect2(s * 0.38, y - s * 0.86, s * 0.24, s * 0.12), c[1])
				draw_line(Vector2(s * 0.68, y - s * 0.38), Vector2(s * 0.84, y - s * 0.38), c[2], 3.0)
				draw_circle(Vector2(s * 0.86, y - s * 0.38), s * 0.06, c[2])

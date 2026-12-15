# 戦いの画面の小さな部品(顔・棒・ランタン・札の上の帯・大きなタロットの札・画面のふち)。色・大きさは BattleTheme の名前だけ。
# 画面からは BattleScreen.TarotCard などの名前で使える
extends RefCounted

const CardArt := preload("res://scripts/ui/card_art.gd")
const T := preload("res://scripts/ui/battle_theme.gd")

# ---- 小さな部品(色・大きさは T の名前だけ) ----

## 上の顔の四角(人形の色の地+頭の丸)。決めたら ✓ の印(字の「決めた」もそえる)
class Face extends Control:
	var c := Color.WHITE
	var check := false
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), BattleTheme.C_BAND)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-3), Color(c, 0.85))
		draw_circle(size * Vector2(0.5, 0.46), size.x * 0.24, BattleTheme.C_PAPER)
		draw_rect(Rect2(size * Vector2(0.38, 0.42), size * Vector2(0.06, 0.06)), BattleTheme.C_INK)
		draw_rect(Rect2(size * Vector2(0.56, 0.42), size * Vector2(0.06, 0.06)), BattleTheme.C_INK)
		draw_rect(Rect2(Vector2.ZERO, size), BattleTheme.C_INK, false, 2.0)
		if check:
			var r := Rect2(size * Vector2(0.55, 0.55), size * 0.5)
			draw_circle(r.get_center(), r.size.x * 0.5, BattleTheme.C_INK)
			draw_polyline(PackedVector2Array([r.position + r.size * Vector2(0.22, 0.52), r.position + r.size * Vector2(0.42, 0.72), r.position + r.size * Vector2(0.78, 0.3)]), BattleTheme.C_TEXT_GOOD, 3.0)

## 棒(HP・残り秒)。k = 0〜1
class Bar extends Control:
	var c := Color.WHITE
	var k := 1.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size).grow(1), BattleTheme.C_INK)
		draw_rect(Rect2(Vector2.ZERO, size), BattleTheme.C_BAR_BG)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(k, 0.0, 1.0), size.y)), c)

## 力のランタン(灯っている = ぬりつぶし・使った = 輪郭だけ。色だけで分けない)
class Lanterns extends Control:
	var lit := 3
	var total := 3
	func _draw() -> void:
		var s := size.y
		for i in total:
			var r := Rect2(Vector2(i * (s + 4), 0), Vector2(s * 0.8, s))
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.3, 0), Vector2(r.size.x * 0.4, r.size.y * 0.15)), BattleTheme.C_TEXT_SUB)
			var body := Rect2(r.position + Vector2(0, r.size.y * 0.2), Vector2(r.size.x, r.size.y * 0.8))
			if i < lit:
				draw_rect(body, BattleTheme.C_TIMER)
				draw_rect(body.grow(-body.size.x * 0.3), BattleTheme.C_PAPER)
			draw_rect(body, BattleTheme.C_TEXT_SUB, false, 2.0)

## 札の上の帯:種類の色+種類の印(足あと・ランタン・光の線・針)+左上の力の丸+右上の選んだ順
class CardTop extends Control:
	var kind := "move"
	var cost := 1
	var order := 0
	var off := false
	var band := true      # false = 帯と種類の印を描かない(手札:力の丸を絵の左上に重ねる)
	func _draw() -> void:
		var a := 0.45 if off else 1.0
		if band: draw_rect(Rect2(Vector2.ZERO, size), Color(BattleTheme.C_KIND.get(kind, BattleTheme.C_BTN), 0.9 * a))
		var r := size.y * 0.4
		var cp := Vector2(r + 3, size.y * 0.5)
		draw_circle(cp, r, Color(BattleTheme.C_PAPER, a)); draw_arc(cp, r, 0, TAU, 20, Color(BattleTheme.C_INK, a), 2.0)
		var f := UiTheme.font()
		var fsz := int(r * 1.3)
		draw_string(f, cp + Vector2(-r, fsz * 0.36), str(cost), HORIZONTAL_ALIGNMENT_CENTER, r * 2, fsz, Color(BattleTheme.C_INK, a))
		if band:
			var ic := BattleTheme.px(BattleTheme.KIND_ICON_PT)
			draw_kind(self, str(BattleTheme.KIND_ICON.get(kind, "")), Rect2(Vector2(size.x * 0.5 - ic * 0.5, size.y * 0.5 - ic * 0.5), Vector2(ic, ic)), Color(BattleTheme.C_INK, a))
		if order > 0:
			var q := Rect2(Vector2(size.x - r * 2 - 3, size.y * 0.5 - r), Vector2(r * 2, r * 2))
			draw_rect(q, BattleTheme.C_TEXT_WARM); draw_rect(q, BattleTheme.C_INK, false, 2.0)
			draw_string(f, Vector2(q.position.x, q.get_center().y + fsz * 0.36), str(order), HORIZONTAL_ALIGNMENT_CENTER, q.size.x, fsz, BattleTheme.C_INK)

	## 種類の印を r の中に描く(扇の札・相棒の小さな札で同じ形)
	static func draw_kind(ci: CanvasItem, icon: String, r: Rect2, c: Color) -> void:
		var w := r.size.x
		var o := r.position
		match icon:
			"foot":     # 足あと 2 つ
				for p in [Vector2(0.3, 0.62), Vector2(0.68, 0.32)]:
					ci.draw_circle(o + Vector2(w, w) * p, w * 0.17, c)
					ci.draw_circle(o + Vector2(w, w) * (p + Vector2(0.0, -0.24)), w * 0.08, c)
			"lantern":  # ランタン
				ci.draw_rect(Rect2(o + Vector2(w * 0.4, 0), Vector2(w * 0.2, w * 0.14)), c)
				ci.draw_rect(Rect2(o + Vector2(w * 0.2, w * 0.18), Vector2(w * 0.6, w * 0.72)), c, false, maxf(2.0, w * 0.12))
				ci.draw_rect(Rect2(o + Vector2(w * 0.4, w * 0.42), Vector2(w * 0.2, w * 0.26)), c)
			"rays":     # 光の線
				var ctr := o + Vector2(w, w) * 0.5
				ci.draw_circle(ctr, w * 0.14, c)
				for i in 8:
					var d := Vector2.RIGHT.rotated(TAU * i / 8.0)
					ci.draw_line(ctr + d * w * 0.26, ctr + d * w * 0.48, c, maxf(1.5, w * 0.08))
			"needle":   # 針(ななめの線+穴)
				ci.draw_line(o + Vector2(w * 0.12, w * 0.88), o + Vector2(w * 0.82, w * 0.18), c, maxf(2.0, w * 0.12))
				ci.draw_arc(o + Vector2(w * 0.82, w * 0.18), w * 0.12, 0, TAU, 12, c, maxf(1.5, w * 0.07))

## 札の顔(手札・ごほうび・店・休む で同じ形):HAKO の札の台・絵は札の上までいっぱい・左上に力の丸(絵に重ねる)・下に効きめの太字(縫い目の内)。
## k = 手札(CARD_PT)の何倍か(絵・力の丸・下の字が k 倍。台のふちと縫い目の内は同じ)。中の部品は meta の art・name・desc・top
static func card_face(k := 1.0) -> Button:
	var b := T.button("", T.CARD_PT * k)
	b.clip_contents = true
	UiSkin.apply_button(b, "ui_card", Vector2.ONE * T.px(3))    # 手札の台(HAKO の絵)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
		sb.set_content_margin_all(T.px(3)); b.add_theme_stylebox_override(st, sb)
	var inset := T.px(3)
	var band := T.px(T.CARD_DESC_BAND_PT * k)
	var art := TextureRect.new(); art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.offset_left = inset; art.offset_top = inset; art.offset_right = -inset; art.offset_bottom = -band
	b.add_child(art)
	var name_l := T.label("", T.FS_CARD_NAME_PT, T.C_TEXT, false)     # 絵の無い札だけ名前の字
	name_l.set_meta("fs_pt", T.FS_CARD_NAME_PT * k); name_l.set_meta("fs_max_pt", T.FS_CARD_NAME_MAX_PT * k)
	name_l.add_theme_font_size_override("font_size", T.fs_cap(T.FS_CARD_NAME_PT * k, T.FS_CARD_NAME_MAX_PT * k))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_l.offset_left = inset; name_l.offset_top = inset; name_l.offset_right = -inset; name_l.offset_bottom = -band
	b.add_child(name_l)
	var desc := T.label("", T.FS_CARD_DESC_PT, T.C_TEXT_SUB, false)
	desc.set_meta("fs_pt", T.FS_CARD_DESC_PT * k); desc.set_meta("fs_max_pt", T.FS_CARD_DESC_PT * k)   # 字の大きさ「大」でも大きくしない(縫い目に重ねない)
	desc.add_theme_font_size_override("font_size", T.fs_cap(T.FS_CARD_DESC_PT * k, T.FS_CARD_DESC_PT * k))
	desc.add_theme_font_override("font", UiTheme.font_head())    # 太字(作者「もう少し太字」)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc.clip_text = true
	desc.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	desc.offset_left = T.px(T.CARD_STITCH_SIDE_PT); desc.offset_right = -T.px(T.CARD_STITCH_SIDE_PT)
	desc.offset_bottom = -T.px(T.CARD_STITCH_BOTTOM_PT); desc.offset_top = -band
	b.add_child(desc)
	var top := CardTop.new(); top.band = false; top.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 力の丸(と選んだ順)だけ
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = inset; top.offset_right = -inset; top.offset_top = inset; top.offset_bottom = inset + T.px(T.CARD_COST_PT * k)
	b.add_child(top)
	b.set_meta("art", art); b.set_meta("name", name_l); b.set_meta("desc", desc); b.set_meta("top", top); b.set_meta("k", k)
	return b

## 札の顔に札を入れる:絵(無い札は名前の字)・力の丸・下の効きめの字。off = 使えない・買えない(絵を暗く・字を沈める)
static func set_card_face(b: Button, card: Dictionary, name_text: String, desc_text: String, off := false, sel := false) -> void:
	var art: TextureRect = b.get_meta("art")
	var name_l: Label = b.get_meta("name")
	var desc: Label = b.get_meta("desc")
	var top: CardTop = b.get_meta("top")
	top.kind = card["kind"]; top.cost = card["cost"]; top.off = off; top.queue_redraw()
	art.texture = CardArt.of(card)
	art.visible = art.texture != null
	art.modulate = T.C_CARD_ART_OFF if off else Color.WHITE
	name_l.visible = not art.visible     # 絵の無い札だけ名前の字(名前はツールチップと説明に残る)
	name_l.text = name_text
	fit_card_desc(b, desc_text)
	for l in [name_l, desc]:
		l.add_theme_color_override("font_color", T.C_TEXT_OFF if off else (T.C_TEXT_HI if sel else T.C_TEXT))

## 札の下の字を縫い目の内の幅に収める:まず間の空白を外し、まだ広ければ字を小さく(FS_CARD_DESC_MIN_PT の k 倍まで)
static func fit_card_desc(b: Button, t: String) -> void:
	var l: Label = b.get_meta("desc")
	var k: float = b.get_meta("k", 1.0)
	var f: Font = l.get_theme_font("font")
	var bw := b.size.x if b.size.x > 0.0 else T.px(T.CARD_PT.x * k)
	var w := bw - T.px(T.CARD_STITCH_SIDE_PT) * 2
	var sz := T.fs_cap(T.FS_CARD_DESC_PT * k, T.FS_CARD_DESC_PT * k)
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w: t = t.replace(" ", "")
	var lo := int(T.px(T.FS_CARD_DESC_MIN_PT * k))
	while sz > lo and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w: sz -= 1
	l.text = t
	l.add_theme_font_size_override("font_size", sz)

## 大きなタロットの札(窓):紙の地・黒い枠・上に小さな題・下の帯に大きな題
class TarotCard extends PanelContainer:
	var top: Label
	var body: Label
	var band: Label
	static func make(_owner: Node, top_text: String, band_text: String) -> TarotCard:
		var c := TarotCard.new()
		var sb := BattleTheme.box(BattleTheme.C_PAPER, BattleTheme.C_INK, BattleTheme.CARD_BORDER_PX, 12.0)
		sb.shadow_color = BattleTheme.C_SHADOW; sb.shadow_size = int(BattleTheme.px(4)); sb.shadow_offset = Vector2(0, BattleTheme.px(3))
		c.add_theme_stylebox_override("panel", sb)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", int(BattleTheme.px(6)))
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(v)
		c.top = BattleTheme.label(top_text, BattleTheme.FS_SMALL_PT, BattleTheme.C_INK_SUB, false)
		c.top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c.top)
		c.body = BattleTheme.label("", BattleTheme.FS_BODY_PT, BattleTheme.C_INK, false)
		c.body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.body.add_theme_constant_override("line_spacing", int(BattleTheme.px(5)))
		v.add_child(c.body)
		var line := ColorRect.new(); line.color = BattleTheme.C_INK; line.custom_minimum_size.y = 2; line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(line)
		c.band = BattleTheme.label(band_text, BattleTheme.FS_HEAD_PT + 5, BattleTheme.C_INK, false)
		c.band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.band.custom_minimum_size.y = BattleTheme.px(BattleTheme.BIG_CARD_BAND_PT) - 12
		c.band.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(c.band)
		return c

## 自分が受けたときの画面のふち(まん中は色をつけない)
class HitEdge extends Control:
	var a := 0.0
	func _draw() -> void:
		if a <= 0.001: return
		var e := minf(size.x, size.y) * BattleTheme.HIT_EDGE_FRAC
		var c0 := Color(BattleTheme.C_HIT_EDGE, a)
		var c1 := Color(BattleTheme.C_HIT_EDGE, 0.0)
		var W := size.x; var H := size.y
		for q in [[Vector2(0, 0), Vector2(W, 0), Vector2(W - e, e), Vector2(e, e)], [Vector2(0, H), Vector2(e, H - e), Vector2(W - e, H - e), Vector2(W, H)],
				[Vector2(0, 0), Vector2(e, e), Vector2(e, H - e), Vector2(0, H)], [Vector2(W, 0), Vector2(W, H), Vector2(W - e, H - e), Vector2(W - e, e)]]:
			draw_polygon(PackedVector2Array(q), PackedColorArray([c0, c0 if q[1].y == q[0].y or q[1].x == q[0].x else c1, c1, c1 if q[3].x != q[0].x and q[3].y != q[0].y else c0]))

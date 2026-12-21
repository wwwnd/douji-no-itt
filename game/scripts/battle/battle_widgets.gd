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
	## エネルギー:金のひし形(灯る = ぬり・使った = 輪郭だけ)。色だけでなく ぬり/輪郭 で分ける
	func _draw() -> void:
		var s := size.y
		var gap := BattleTheme.px(BattleTheme.ENERGY_GAP_PT)
		for i in total:
			var c := Vector2(i * (s + gap) + s * 0.5, s * 0.5)
			var h := s * 0.5
			var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h * 0.8, 0), c + Vector2(0, h), c + Vector2(-h * 0.8, 0)])
			if i < lit:
				draw_colored_polygon(pts, BattleTheme.C_ENERGY)
			else:
				pts.append(pts[0]); draw_polyline(pts, BattleTheme.C_ENERGY_OFF, maxf(1.5, s * 0.1), true)

## 札の上の帯:種類の色+種類の印(足あと・ランタン・光の線・針)+左上の力の丸+右上の選んだ順
class CardTop extends Control:
	var kind := "move"
	var cost := 1
	var order := 0
	var off := false
	var band := true      # false = 帯と種類の印を描かない(手札:力の丸を絵の左上に重ねる)
	var top_mid := false  # true = 力の丸を上の真ん中に、札のふちに半分かけて置く(中心 = この Control の上 - lift)
	var lift := 0.0
	func _draw() -> void:
		var a := 0.45 if off else 1.0
		if band: draw_rect(Rect2(Vector2.ZERO, size), Color(BattleTheme.C_KIND.get(kind, BattleTheme.C_BTN), 0.9 * a))
		if top_mid:
			_draw_coin(a)
		else:
			_draw_dot(a)
		if band:
			var ic := BattleTheme.px(BattleTheme.KIND_ICON_PT)
			draw_kind(self, str(BattleTheme.KIND_ICON.get(kind, "")), Rect2(Vector2(size.x * 0.5 - ic * 0.5, size.y * 0.5 - ic * 0.5), Vector2(ic, ic)), Color(BattleTheme.C_INK, a))
		var r := size.y * 0.4
		var f := UiTheme.font()
		var fsz := int(r * 1.3)
		if order > 0:
			var q := Rect2(Vector2(size.x - r * 2 - 3, size.y * 0.5 - r), Vector2(r * 2, r * 2))
			draw_rect(q, BattleTheme.C_TEXT_WARM); draw_rect(q, BattleTheme.C_INK, false, 2.0)
			draw_string(f, Vector2(q.position.x, q.get_center().y + fsz * 0.36), str(order), HORIZONTAL_ALIGNMENT_CENTER, q.size.x, fsz, BattleTheme.C_INK)

	## 左上の平らな力の丸
	func _draw_dot(a: float) -> void:
		var r := size.y * 0.4
		var cp := Vector2(r + 3, size.y * 0.5)
		draw_circle(cp, r, Color(BattleTheme.C_PAPER, a)); draw_arc(cp, r, 0, TAU, 20, Color(BattleTheme.C_INK, a), 2.0)
		var f := UiTheme.font()
		var fsz := int(r * 1.3)
		draw_string(f, cp + Vector2(-r, fsz * 0.36), str(cost), HORIZONTAL_ALIGNMENT_CENTER, r * 2, fsz, Color(BattleTheme.C_INK, a))

	## 上の真ん中の力の丸:絵の上のふち(この Control の上 = y 0)で切った半円。影 → 地 → 金の線(弧だけ) → 見える所のまん中に数字
	func _draw_coin(a: float) -> void:
		var r := size.y * BattleTheme.CARD_COIN_R
		var cut := r * 2.0 * BattleTheme.CARD_COIN_SHOW - r     # 丸のまん中が ふちより上にある分
		var cp := Vector2(size.x * 0.5, -cut)
		var c := func(col: Color) -> Color: return Color(col, col.a * a)
		var phi := asin(clampf(cut / r, -1.0, 1.0))
		var arc := PackedVector2Array()
		for i in 41:     # ふちより上の弧(左のふち → てっぺん → 右のふち)
			var t := lerpf(PI - phi, TAU + phi, i / 40.0)
			arc.append(cp + Vector2(cos(t), sin(t)) * r)
		var sh := Vector2(0, r * BattleTheme.CARD_COIN_SHADOW)
		var shadow := PackedVector2Array()
		for p in arc: shadow.append(Vector2(p.x, minf(p.y + sh.y, 0.0)))
		draw_colored_polygon(shadow, c.call(BattleTheme.C_COIN_SHADOW))
		draw_colored_polygon(arc, c.call(BattleTheme.C_COIN_FACE))
		var rim := maxf(1.0, r * BattleTheme.CARD_COIN_RIM)
		draw_polyline(arc, c.call(BattleTheme.C_COIN_RIM), rim, true)
		# 見えている半円の重心(上下左右の まん中に見える所)
		var area := 0.0
		var gy := 0.0
		for i in arc.size():
			var p0 := arc[i]; var p1 := arc[(i + 1) % arc.size()]
			var cr := p0.x * p1.y - p1.x * p0.y
			area += cr; gy += (p0.y + p1.y) * cr
		var mid := gy / (3.0 * area) if absf(area) > 0.001 else (cp.y - r) * 0.5
		var fsz := int(r * BattleTheme.CARD_COIN_FS)
		var txt := str(cost)
		var ink := BattleTheme.COIN_DIGIT_INK_X
		var dx := 0.0     # 字の形のずれ(端の 2 字の平均)を戻す
		if txt.is_valid_int():
			dx = (float(ink[int(txt[0])]) + float(ink[int(txt[txt.length() - 1])])) * 0.5 * fsz
		var base := Vector2(cp.x - r * 2.0 - dx, mid + fsz * BattleTheme.COIN_DIGIT_INK_Y)
		draw_string(BattleTheme.coin_font(), base, txt, HORIZONTAL_ALIGNMENT_CENTER, r * 4.0, fsz, c.call(BattleTheme.C_COIN_DIGIT))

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

## 手札の効きめのマーク:色のついた形(移動 = 靴・ダメージ = 剣・守り = 盾・回復 = 十字…)と、その右の数字。札いっぱいに置き、札の左下に描く(CARD_BADGE_*)
class EffectBadge extends Control:
	var kind := "move"
	var num := ""
	var off := false
	var k := 1.0      # 手札(CARD_PT)の何倍か(ごほうび・店の大きな札の顔)
	const SHAPES := {     # 0〜1 の四角の中の形(上が 0)
		"move": [Vector2(0.20, 0.04), Vector2(0.50, 0.04), Vector2(0.52, 0.46), Vector2(0.70, 0.52), Vector2(0.88, 0.60), Vector2(0.97, 0.74), Vector2(0.96, 0.90), Vector2(0.12, 0.90), Vector2(0.12, 0.62), Vector2(0.18, 0.46)],
		"attack": [Vector2(0.5, 0.0), Vector2(0.72, 0.18), Vector2(0.72, 0.62), Vector2(0.92, 0.62), Vector2(0.92, 0.74), Vector2(0.60, 0.74), Vector2(0.60, 0.88), Vector2(0.68, 0.94), Vector2(0.5, 1.0), Vector2(0.32, 0.94), Vector2(0.40, 0.88), Vector2(0.40, 0.74), Vector2(0.08, 0.74), Vector2(0.08, 0.62), Vector2(0.28, 0.62), Vector2(0.28, 0.18)],
		"guard": [Vector2(0.5, 0.04), Vector2(0.92, 0.16), Vector2(0.88, 0.56), Vector2(0.5, 0.98), Vector2(0.12, 0.56), Vector2(0.08, 0.16)],
		"heal": [Vector2(0.34, 0.06), Vector2(0.66, 0.06), Vector2(0.66, 0.34), Vector2(0.94, 0.34), Vector2(0.94, 0.66), Vector2(0.66, 0.66), Vector2(0.66, 0.94), Vector2(0.34, 0.94), Vector2(0.34, 0.66), Vector2(0.06, 0.66), Vector2(0.06, 0.34), Vector2(0.34, 0.34)],
		"shift": [Vector2(0.04, 0.30), Vector2(0.56, 0.30), Vector2(0.56, 0.08), Vector2(0.98, 0.50), Vector2(0.56, 0.92), Vector2(0.56, 0.70), Vector2(0.04, 0.70)],
		"swap": [Vector2(0.0, 0.5), Vector2(0.28, 0.16), Vector2(0.28, 0.34), Vector2(0.72, 0.34), Vector2(0.72, 0.16), Vector2(1.0, 0.5), Vector2(0.72, 0.84), Vector2(0.72, 0.66), Vector2(0.28, 0.66), Vector2(0.28, 0.84)],
	}
	static func shape(k: String) -> Array:
		if k == "guard_all": k = "guard"
		if k == "clear":     # 光(8 つの角の星)
			var pts := []
			for i in 16:
				var rr := 0.5 if i % 2 == 0 else 0.30
				pts.append(Vector2(0.5, 0.5) + Vector2.UP.rotated(TAU * i / 16.0) * rr)
			return pts
		return SHAPES.get(k, SHAPES["guard"])
	static var _tex := {}
	static func tex(k: String) -> Texture2D:     # マークの絵(assets/ui/marks/<kind>.png。共有フォルダ 2p-game/marks/silhouette/ の sil_final.js から作る)。無ければ形を描く
		if k == "guard_all": k = "guard"
		if not _tex.has(k):
			var p := "res://assets/ui/marks/%s.png" % k
			_tex[k] = null
			if ResourceLoader.exists(p):
				var img: Image = (load(p) as Texture2D).get_image()
				img.generate_mipmaps()    # 144 の絵を 15 pt へ縮めても ギザギザが出ない
				_tex[k] = ImageTexture.create_from_image(img)
		return _tex[k]
	## マーク = 札の左下の決まった所にまん中、数字 = その右の決まった所(7 種類とも同じ:作者 2026-12-16「回復のマークにそろえる」)
	func _draw() -> void:
		var a := 0.45 if off else 1.0
		var w := BattleTheme.px(BattleTheme.CARD_BADGE_PT * k)
		var ctr := Vector2(BattleTheme.px(BattleTheme.CARD_BADGE_CX_PT * k), size.y - BattleTheme.px(BattleTheme.CARD_BADGE_CY_PT * k))
		var o := ctr - Vector2(w, w) * 0.5
		var t := tex(kind)
		if t != null:     # 絵は どのマークも同じ縮尺で、形のまん中が絵のまん中
			draw_texture_rect(t, Rect2(o + Vector2(w * 0.04, w * 0.07), Vector2(w, w)), false, Color(0, 0, 0, 0.5 * a))   # 落ちる影
			draw_texture_rect(t, Rect2(o, Vector2(w, w)), false, Color(1, 1, 1, a))
		else:             # 絵が無いときは線の形
			var base: Color = BattleTheme.C_BADGE.get(kind, BattleTheme.C_TEXT_SUB)
			var pts := PackedVector2Array()
			for p in shape(kind): pts.append(o + p * w)
			draw_colored_polygon(pts, Color(base, a))
			var line := pts.duplicate(); line.append(pts[0])
			draw_polyline(line, Color(BattleTheme.C_INK, a), maxf(1.2, w * 0.06), true)
		_draw_num(ctr.y, a)

	func _draw_num(cy: float, a: float) -> void:
		if num == "": return
		var f := UiTheme.font_head()
		var fsz := int(BattleTheme.px(BattleTheme.CARD_BADGE_NUM_PT * k) * (0.78 if num.length() >= 3 else 1.0))
		var at := Vector2(BattleTheme.px(BattleTheme.CARD_BADGE_NUM_X_PT * k), cy + fsz * 0.36)
		draw_string_outline(f, at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, int(fsz * 0.3), Color(BattleTheme.C_INK, a))
		draw_string(f, at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(BattleTheme.C_COIN_NUM, a))

## 札の顔(手札・ごほうび・店・休む・説明の窓で同じ形):HAKO の札の台・絵は札いっぱい(名前の帯なし:作者 2026-12-16)・上の真ん中に力のコイン(ふちに半分かける)・左下に効きめのマークと数字。
## k = 手札(CARD_PT)の何倍か(絵・力の丸・マークが k 倍。台のふちは同じ)。中の部品は meta の art・name・top・badge
static func card_face(k := 1.0) -> Button:
	var b := T.button("", T.CARD_PT * k)
	b.clip_contents = false     # はみ出す力のコインを切らない(絵は TextureRect の中で切れる)
	UiSkin.apply_button(b, "ui_card", Vector2.ONE * T.px(3))    # 手札の台(HAKO の絵)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
		sb.set_content_margin_all(T.px(3)); b.add_theme_stylebox_override(st, sb)
	var inset := T.px(3)
	var art := TextureRect.new(); art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.offset_left = inset; art.offset_top = inset; art.offset_right = -inset; art.offset_bottom = -inset
	b.add_child(art)
	var name_l := T.label("", T.FS_CARD_NAME_PT, T.C_TEXT, false)     # 絵の無い札だけ名前の字
	name_l.set_meta("fs_pt", T.FS_CARD_NAME_PT * k); name_l.set_meta("fs_max_pt", T.FS_CARD_NAME_MAX_PT * k)
	name_l.add_theme_font_size_override("font_size", T.fs_cap(T.FS_CARD_NAME_PT * k, T.FS_CARD_NAME_MAX_PT * k))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_l.offset_left = inset; name_l.offset_top = inset; name_l.offset_right = -inset; name_l.offset_bottom = -inset
	b.add_child(name_l)
	var top := CardTop.new(); top.band = false; top.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 力のコイン(と選んだ順)だけ
	top.top_mid = true
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = inset; top.offset_right = -inset; top.offset_top = inset; top.offset_bottom = inset + T.px(T.CARD_COST_PT * k)
	b.add_child(top)
	var badge := EffectBadge.new(); badge.mouse_filter = Control.MOUSE_FILTER_IGNORE; badge.k = k   # 効きめのマークと数字(札の左下。ふちにかけない)
	badge.set_anchors_preset(Control.PRESET_FULL_RECT)     # 位置は EffectBadge が札の左下から決める(CARD_BADGE_*)
	b.add_child(badge)
	b.set_meta("art", art); b.set_meta("name", name_l); b.set_meta("top", top); b.set_meta("badge", badge); b.set_meta("k", k)
	return b

## 札の顔に札を入れる:絵(無い札は名前の字)・力のコイン・効きめのマークと数字・ふちの色。off = 使えない・買えない(絵を暗く・字を沈める)
## _desc_text は前の下の帯の字(帯はなくした。説明は長押しの窓・ツールチップ・札の下の字)
static func set_card_face(b: Button, card: Dictionary, name_text: String, _desc_text: String, off := false, sel := false) -> void:
	var art: TextureRect = b.get_meta("art")
	var name_l: Label = b.get_meta("name")
	var top: CardTop = b.get_meta("top")
	var badge: EffectBadge = b.get_meta("badge")
	top.kind = card["kind"]; top.cost = card["cost"]; top.off = off; top.queue_redraw()
	badge.kind = card["kind"]; badge.num = CardText.badge_num(card); badge.off = off; badge.queue_redraw()
	art.texture = CardArt.of(card)
	art.visible = art.texture != null
	art.modulate = T.C_CARD_ART_OFF if off else Color.WHITE
	name_l.visible = not art.visible     # 絵の無い札だけ名前の字(名前はツールチップと説明に残る)
	name_l.text = name_text
	name_l.add_theme_color_override("font_color", T.C_TEXT_OFF if off else (T.C_TEXT_HI if sel else T.C_TEXT))
	var want: Color = T.C_BADGE.get(card["kind"], T.C_CARD_FRAME_BASE).darkened(T.CARD_FRAME_DARK)   # 札のふち = マークの色の濃く深い色(作者 2026-12-16)
	b.set_meta("tint", Color(want.r / T.C_CARD_FRAME_BASE.r, want.g / T.C_CARD_FRAME_BASE.g, want.b / T.C_CARD_FRAME_BASE.b))   # 台の絵の金のふちを その色に
	_tint_face(b)

## 札の顔を選んだ/外した(台の絵が入れかわるので、ふちの色を塗り直す)
static func select_card_face(b: Button, on: bool) -> void:
	T.set_selected(b, on)
	_tint_face(b)

static func _tint_face(b: Button) -> void:
	var tint: Color = b.get_meta("tint", Color.WHITE)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := b.get_theme_stylebox(st)
		if sb is StyleBoxTexture and (sb as StyleBoxTexture).modulate_color != tint:
			var d: StyleBoxTexture = sb.duplicate(); d.modulate_color = tint; b.add_theme_stylebox_override(st, d)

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

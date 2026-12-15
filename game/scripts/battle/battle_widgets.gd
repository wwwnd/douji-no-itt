# 戦いの画面の小さな部品(顔・棒・ランタン・札の上の帯・大きなタロットの札・画面のふち)。色・大きさは BattleTheme の名前だけ。
# 画面からは BattleScreen.TarotCard などの名前で使える
extends RefCounted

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

	## 上の真ん中の力の丸:厚みと影のあるコイン(影 → 側面 → 表 → ふち → 光 → ふちどりした太い数字)
	func _draw_coin(a: float) -> void:
		var r := size.y * BattleTheme.CARD_COIN_R
		var cp := Vector2(size.x * 0.5, -lift)
		var c := func(col: Color) -> Color: return Color(col, col.a * a)
		draw_circle(cp + Vector2(r * 0.12, r * BattleTheme.CARD_COIN_SHADOW), r, c.call(BattleTheme.C_COIN_SHADOW))
		draw_circle(cp + Vector2(0, r * BattleTheme.CARD_COIN_THICK), r, c.call(BattleTheme.C_COIN_SIDE))
		draw_circle(cp, r, c.call(BattleTheme.C_COIN_FACE))
		draw_arc(cp, r - r * 0.06, 0, TAU, 32, c.call(BattleTheme.C_COIN_RIM), maxf(1.5, r * 0.12), true)
		draw_arc(cp, r * 0.72, PI * 1.05, PI * 1.55, 12, c.call(BattleTheme.C_COIN_LIGHT), maxf(1.2, r * 0.12), true)
		var f := UiTheme.font_head()
		var fsz := int(r * BattleTheme.CARD_COIN_FS)
		var base := cp + Vector2(-r, fsz * 0.36)
		draw_string_outline(f, base, str(cost), HORIZONTAL_ALIGNMENT_CENTER, r * 2, fsz, int(r * BattleTheme.CARD_COIN_OUTLINE), c.call(BattleTheme.C_INK))
		draw_string(f, base, str(cost), HORIZONTAL_ALIGNMENT_CENTER, r * 2, fsz, c.call(BattleTheme.C_COIN_NUM))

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

## 手札の効きめのマーク:色のついた形(移動 = 靴・ダメージ = 剣・守り = 盾・回復 = 十字…)を、力のコインと同じく影と厚みで立体に。中に数字
class EffectBadge extends Control:
	var kind := "move"
	var num := ""
	var off := false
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
	const NUM_AT := {"move": Vector2(-0.12, -0.04), "attack": Vector2(0.0, -0.10), "guard": Vector2(0.0, -0.04), "shift": Vector2(-0.10, 0.0)}   # 絵のマークで数字を置く所(まん中からのずれ)
	const NUM_FS := {"attack": 0.9}   # 細いマークは数字を小さく
	const MARK_K := {"guard": 0.84, "guard_all": 0.84, "attack": 1.2}   # マークごとの大きさ(盾は大きく見えるので小さく:作者 2026-12-16。細い剣は大きく)
	static var _tex := {}
	static func tex(k: String) -> Texture2D:     # ComfyUI で描いた絵(assets/ui/marks/<kind>.png)。無ければ形を描く
		if k == "guard_all": k = "guard"
		if not _tex.has(k):
			var p := "res://assets/ui/marks/%s.png" % k
			_tex[k] = load(p) if ResourceLoader.exists(p) else null
		return _tex[k]
	func _draw() -> void:
		var a := 0.45 if off else 1.0
		var w := minf(size.x, size.y)
		var o := (size - Vector2(w, w)) * 0.5
		var t := tex(kind)
		if t != null:
			var k: float = MARK_K.get(kind, 1.0)
			o += Vector2(w, w) * (1.0 - k) * 0.5; w *= k
			draw_texture_rect(t, Rect2(o + Vector2(w * 0.04, w * 0.07), Vector2(w, w)), false, Color(0, 0, 0, 0.5 * a))   # 落ちる影
			draw_texture_rect(t, Rect2(o, Vector2(w, w)), false, Color(1, 1, 1, a))
			_draw_num(o, w, a, NUM_AT.get("guard" if kind == "guard_all" else kind, Vector2.ZERO))
			return
		var base: Color = BattleTheme.C_BADGE.get(kind, BattleTheme.C_TEXT_SUB)
		var pts := PackedVector2Array()
		for p in shape(kind): pts.append(o + p * w)
		var mv := func(d: Vector2) -> PackedVector2Array:
			var q := PackedVector2Array()
			for p in pts: q.append(p + d)
			return q
		draw_colored_polygon(mv.call(Vector2(w * 0.05, w * 0.10)), Color(BattleTheme.C_COIN_SHADOW, BattleTheme.C_COIN_SHADOW.a * a))
		draw_colored_polygon(mv.call(Vector2(0, w * 0.07)), Color(base.darkened(0.55), a))
		draw_colored_polygon(pts, Color(base, a))
		var ctr := o + Vector2(w, w) * 0.5
		var hi := PackedVector2Array()     # 左上に寄せた明るい面(ふくらみ)
		for p in pts: hi.append(ctr + (p - ctr) * 0.72 + Vector2(-w * 0.04, -w * 0.05))
		draw_colored_polygon(hi, Color(base.lightened(0.35), 0.55 * a))
		var line := pts.duplicate(); line.append(pts[0])
		draw_polyline(line, Color(base.darkened(0.35), a), maxf(1.2, w * 0.05), true)
		_draw_num(o, w, a, Vector2(0, 0.06 if kind in ["guard", "guard_all", "move"] else 0.0))

	func _draw_num(o: Vector2, w: float, a: float, d: Vector2) -> void:
		if num == "": return
		var f := UiTheme.font_head()
		var fsz := int(w * BattleTheme.CARD_BADGE_FS * NUM_FS.get(kind, 1.0) * (0.72 if num.length() >= 3 else 1.0))
		var at := Vector2(o.x + d.x * w, o.y + w * (0.5 + d.y) + fsz * 0.36)
		draw_string_outline(f, at, num, HORIZONTAL_ALIGNMENT_CENTER, w, fsz, int(w * 0.14), Color(BattleTheme.C_INK, a))
		draw_string(f, at, num, HORIZONTAL_ALIGNMENT_CENTER, w, fsz, Color(BattleTheme.C_COIN_NUM, a))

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

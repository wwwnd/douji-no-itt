# 1 回の通しの画面の小さな部品(地図の線・地図のマス・並べる札)。RunScreen.MapNode などの名前で使える
extends RefCounted

const T := preload("res://scripts/ui/battle_theme.gd")
const Widgets := preload("res://scripts/battle/battle_widgets.gd")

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

## ごほうび・店・休む・店でけす の札:上に手札と同じ札の顔(絵・左上の力の丸・下の効きめ)、その下に名前と説明・値段。
## 全体が 1 つのボタン(乗ると札の顔が「選ばれた」の見た目)。使えないときは set_off(true)
class OfferCard extends Button:
	var id := ""
	var price := ""
	var face: Button
	var _cd := {}
	var _texts: Array[Label] = []
	## 下の字(名前(種類)・説明・値段)の行:[字, 大きさ pt, 色]
	static func _rows(card_id: String, body: String, price_text: String, name_pt: float) -> Array:
		var cd := BattleScreen.Data.card(card_id)
		var rows := [["%s(%s)" % [card_name(card_id), CardText.kind_name(cd)], name_pt, T.C_TEXT_HI]]
		if body != "": rows.append([body, T.FS_SMALL_PT, T.C_TEXT])
		if price_text != "": rows.append([price_text, T.FS_BODY_PT, T.C_TEXT_WARM])
		return rows

	static func card_name(card_id: String) -> String:
		var cd := BattleScreen.Data.card(card_id)
		return TranslationServer.translate(BattleScreen.Data.CARDS[cd["base"]]["name"]) + (BattleScreen.Data.UP_MARK if card_id.ends_with(BattleScreen.Data.UP_MARK) else "")

	static func _row_label(r: Array, name_pt: float) -> Label:
		var l := T.label(r[0], r[1], r[2], false)
		if r[1] == name_pt: l.add_theme_font_override("font", UiTheme.font_head())   # 名前は太字
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return l

	static func _row_h(l: Label, w: float) -> float:
		var f: Font = l.get_theme_font("font")
		var fs: int = l.get_theme_font_size("font_size")
		return ceilf(f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND).y) + 2.0

	## 下の字の高さ(px)。並べる側が いちばん高い物に合わせて、札の顔の倍 k をそろえる
	static func text_height(card_id: String, w: float, body: String, price_text := "", name_pt := T.FS_OFFER_NAME_PT) -> float:
		var h := T.px(T.OFFER_TEXT_GAP_PT)
		for r in _rows(card_id, body, price_text, name_pt):
			var l := _row_label(r, name_pt)
			h += _row_h(l, w)
			l.free()
		return h

	## 並べる札の顔の倍:場所 sz と下の字の高さ text_h から(k_lim の間)
	static func face_k(sz: Vector2, text_h: float, k_lim: Vector2) -> float:
		var k := minf(minf((sz.y - text_h) / T.px(T.CARD_PT.y), sz.x / T.px(T.CARD_PT.x)), k_lim.y)
		return maxf(k, k_lim.x)

	## sz = この札の場所(px)。k = 札の顔の倍(face_k)。body = 札の下の説明(空なら出さない)。name_pt = 名前の字
	static func make(_owner: Node, card_id: String, sz: Vector2, k: float, body: String, price_text := "", name_pt := T.FS_OFFER_NAME_PT) -> OfferCard:
		var b := OfferCard.new()
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size = sz
		b.id = card_id; b.price = price_text
		var cd := BattleScreen.Data.card(card_id)
		b._cd = cd
		var nm := card_name(card_id)
		b.tooltip_text = "%s(%s)\n%s" % [nm, CardText.kind_name(cd), CardText.long(cd)]
		var fsz := Vector2(T.px(T.CARD_PT.x), T.px(T.CARD_PT.y)) * k
		b.face = Widgets.card_face(k)
		b.face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.face.custom_minimum_size = Vector2.ZERO
		b.face.size = fsz; b.face.position = Vector2((sz.x - fsz.x) * 0.5, 0)
		b.add_child(b.face)
		Widgets.set_card_face(b.face, cd, nm, CardText.short(cd))
		var y := fsz.y + T.px(T.OFFER_TEXT_GAP_PT)
		for r in _rows(card_id, body, price_text, name_pt):
			var l := _row_label(r, name_pt)
			var h := _row_h(l, sz.x)
			l.position = Vector2(0, y); l.size = Vector2(sz.x, minf(h, maxf(sz.y - y, 0.0)))
			if l.size.y < h: l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.add_child(l); b._texts.append(l)
			y += h
		b.mouse_entered.connect(func(): if not b.disabled: Widgets.select_card_face(b.face, true))
		b.mouse_exited.connect(func(): Widgets.select_card_face(b.face, false))
		return b

	## 使えない・買えない・売れた:札の絵を暗く・字を沈める(値段の字は残す)
	func set_off(v: bool) -> void:
		disabled = v
		face.disabled = v
		var nm: String = (face.get_meta("name") as Label).text
		Widgets.set_card_face(face, _cd, nm, CardText.short(_cd), v)
		for i in _texts.size():
			var last := price != "" and i == _texts.size() - 1
			if v and not last: _texts[i].add_theme_color_override("font_color", T.C_TEXT_OFF)

# 1 回の通しの画面の小さな部品(地図の線・地図のマス・並べる札)。RunScreen.MapNode などの名前で使える
extends RefCounted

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

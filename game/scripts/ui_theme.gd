extends RefCounted
class_name UiTheme
## UI の色・字の大きさ・枠を、用途の名前で 1 か所に持つ(デザイントークン)。
## 画面のコード(settings_panel.gd・title.gd・main.gd)には色の数字を直接書かず、ここの名前を使う。
## **色とフォントの値そのものは boot/opening_config.gd(オープニングの設定)にある**。ここはそれに用途の名前をつけ、部品を作る所。
## 基準の画面は 1280×720(いちばん小さい字は 720 基準で 12 以上 → ここでは 15 以上にしている)。

const Cfg := preload("res://boot/opening_config.gd")

# ---- 字の大きさ(6 段) ----
const FS_SMALL := 22      # 補足・操作の説明・知らせ(スマホの横持ちで 11 pt 以上:720 ÷ 375 × 11 = 21.1)
const FS_BODY := 22       # ふつうの字
const FS_CONTROL := 24    # ボタン・項目の名前・タイトルのメニュー(約 12.5 pt)
const FS_HEAD := 26       # 窓の見出し
const FS_TITLE := 30      # 題
const FS_DISPLAY := 64    # 大きな英字
const FS_DISPLAY_SUB := 40
const GAP := 16           # 部品のあいだ(押せる物の間 8 pt 以上:720 ÷ 375 × 8 = 15.4)
const TAP_H := 86         # 押せる物の高さ(スマホの横持ちで 44 pt 以上:720 ÷ 375 × 44 = 84.5)
const LINE_W := 1         # 枠の太さ
const RADIUS := 2
const DISPLAY_SCALE := 1.0     # 大きな英字の倍率(フォントが小さく見えるときだけ上げる)

# ---- 色(値は boot/opening_config.gd) ----
const C_TEXT := Cfg.C_TEXT
const C_TEXT_SUB := Cfg.C_TEXT_SUB
const C_TEXT_HI := Cfg.C_TEXT_HI
const C_TEXT_OFF := Cfg.C_TEXT_OFF
const C_ACCENT := Cfg.C_ACCENT
const C_TEXT_ACCENT := Cfg.C_TEXT_ACCENT
const C_NOTICE := Cfg.C_NOTICE
const C_SHADOW := Cfg.C_SHADOW
const C_DIM := Cfg.C_DIM
const C_PANEL := Cfg.C_PANEL
const C_PANEL_BORDER := Cfg.C_PANEL_BORDER
const C_RULE := Cfg.C_RULE
const C_BTN := Cfg.C_BTN
const C_BTN_BORDER := Cfg.C_BTN_BORDER
const C_BTN_HOVER := Cfg.C_BTN_HOVER
const C_BTN_HOVER_BORDER := Cfg.C_BTN_HOVER_BORDER
const C_BTN_PRESS := Cfg.C_BTN_PRESS
const C_BTN_OFF := Cfg.C_BTN_OFF
const C_DANGER_BORDER := Cfg.C_DANGER      # 「終わる」など、戻れない操作の枠と線
const C_FADE := Color(0, 0, 0, 1)          # 暗くなる・明ける
const C_TITLE_BG_TOP := Cfg.C_TITLE_BG_TOP
const C_TITLE_BG_BOTTOM := Cfg.C_TITLE_BG_BOTTOM
const C_TITLE_DIM := Cfg.C_TITLE_DIM

## フォント(場所と太さは boot/opening_config.gd の FONT_…)。役割は 3 つ:
##  ・大きな英字(題名など)= FONT_DISPLAY。display() の大きな字だけ。
##  ・英語の文章(説明文・メニュー・ボタン)= FONT_EN。
##  ・日本語の字(大きな字の上の訳・説明文・メニュー・ボタン)= FONT_JA。見出しは FONT_JA_HEAD。
##    → font()/font_head() は言葉に合わせて中身が入れかわる(refresh_fonts)。英語のときも、かな・漢字は日本語のフォントで出る(予備のフォント)。
static var _font: FontVariation        # 言葉で中身が入れかわる(ふつう)
static var _font_head: FontVariation   # 言葉で中身が入れかわる(見出し)
static var _font_display: Font

## 説明文・ボタン・メニューの字。英語 = FONT_EN/日本語 = FONT_JA。
## 部品はこの 1 つの物を持ち続け、言葉を変えると refresh_fonts() で中身だけ入れかわる(部品を作り直さなくてよい)。
static func font() -> FontVariation:
	if _font == null:
		_font = FontVariation.new(); _font.resource_name = "ui_body"
		refresh_fonts()
	return _font

static func font_head() -> FontVariation:
	if _font_head == null:
		_font_head = FontVariation.new(); _font_head.resource_name = "ui_head"
		refresh_fonts()
	return _font_head

## 言葉に合わせて font()/font_head() の中身を入れかえる(i18n.gd の set_lang から呼ぶ)
static func refresh_fonts() -> void:
	var ja := TranslationServer.get_locale().begins_with("ja")
	var ja_body: Font = load(Cfg.FONT_JA)
	var ja_head: Font = load(Cfg.FONT_JA_HEAD)
	for pair in [[_font, ja_body, Cfg.FONT_EN_WEIGHT], [_font_head, ja_head, Cfg.FONT_EN_HEAD_WEIGHT]]:
		var v: FontVariation = pair[0]
		if v == null: continue
		if ja:
			v.base_font = pair[1]
			v.variation_opentype = {}
			v.opentype_features = {}
			v.fallbacks = []
		else:
			var en := Cfg.make_en_font(pair[2], pair[1])   # 予備に日本語のフォント:英語のときに出る日本語(言語の選び肢「日本語」など)
			v.base_font = en.base_font
			v.variation_opentype = en.variation_opentype
			v.opentype_features = en.opentype_features
			v.fallbacks = en.fallbacks

static func font_display() -> Font:
	if _font_display == null: _font_display = Cfg.make_display_font()
	return _font_display

## 大きさで決める:見出し(FS_HEAD)以上は見出しの字
static func font_for(sz: int) -> Font:
	return font_head() if sz >= FS_HEAD else font()

## 大きな字:英語(大きな英字のフォント)を大きく、その上に選んだ言語の訳を小さく(ふりがなのような形)。
## 英語を選んでいるときは上の訳は出さない。key は日本語の見出し(i18n.gd の表)。表に無い字(題名など)は上の訳なし。
static func display(key: String, sz: int, c: Color, shadow := false) -> DisplayText:
	var d := DisplayText.new(sz, c, shadow)
	d.set_key(key)
	return d

class DisplayText extends VBoxContainer:
	var ruby: Label
	var main: Label
	var key := ""

	func _init(sz: int, c: Color, shadow: bool) -> void:
		alignment = BoxContainer.ALIGNMENT_CENTER
		add_theme_constant_override("separation", -int(sz * 0.1))   # 大きな英字は上に少し余白があるので詰める
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		ruby = UiTheme.label("", maxi(UiTheme.FS_SMALL, roundi(sz * 0.32)), c.lerp(UiTheme.C_TEXT, 0.35), shadow)
		ruby.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		ruby.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		main = UiTheme.label("", roundi(sz * UiTheme.DISPLAY_SCALE), c, shadow)
		main.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		main.add_theme_font_override("font", UiTheme.font_display())
		main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(ruby); add_child(main)

	func set_key(k: String) -> void:
		key = k; _refresh()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSLATION_CHANGED and main: _refresh()

	func _refresh() -> void:
		main.text = I18n.en(key)
		var en := TranslationServer.get_locale().begins_with("en")
		var t: String = String(TranslationServer.translate(key)) if key != "" else ""
		ruby.text = t
		ruby.visible = not en and t != "" and t != main.text

# ---- 部品 ----
static func label(t: String, sz: int, c: Color = C_TEXT, shadow := false) -> Label:
	var l := Label.new(); l.text = t
	l.add_theme_font_override("font", font_for(sz)); l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if shadow:
		l.add_theme_color_override("font_shadow_color", C_SHADOW)
		l.add_theme_constant_override("shadow_offset_x", 1); l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func box(bg: Color, border: Color, w := 1, pad := Vector2(12, 5)) -> StyleBoxFlat:
	var x := StyleBoxFlat.new(); x.bg_color = bg; x.border_color = border; x.set_border_width_all(w)
	x.set_corner_radius_all(RADIUS)
	x.content_margin_left = pad.x; x.content_margin_right = pad.x; x.content_margin_top = pad.y; x.content_margin_bottom = pad.y
	return x

static func panel_box() -> StyleBoxFlat:
	return box(C_PANEL, C_PANEL_BORDER, 1, Vector2(32, 20))

## 押せる物:乗ったとき・押したとき・選ばれているとき・使えないときを全部作る(UI のルール 5)
static func button(t: String, danger := false) -> Button:
	var b := Button.new(); b.text = t
	style_button(b, danger)
	return b

static func style_button(b: Button, danger := false) -> void:
	b.add_theme_font_override("font", font()); b.add_theme_font_size_override("font_size", FS_CONTROL)
	b.custom_minimum_size.y = TAP_H
	var edge := C_DANGER_BORDER if danger else C_BTN_BORDER
	b.add_theme_stylebox_override("normal", box(C_BTN, edge))
	b.add_theme_stylebox_override("hover", box(C_BTN_HOVER, C_BTN_HOVER_BORDER))
	b.add_theme_stylebox_override("pressed", box(C_BTN_PRESS, C_ACCENT))
	b.add_theme_stylebox_override("hover_pressed", box(C_BTN_PRESS, C_ACCENT))
	b.add_theme_stylebox_override("disabled", box(C_BTN_OFF, C_BTN_OFF))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), C_ACCENT, 2))
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", C_TEXT_HI)
	b.add_theme_color_override("font_pressed_color", C_TEXT_HI)
	b.add_theme_color_override("font_focus_color", C_TEXT_HI)
	b.add_theme_color_override("font_disabled_color", C_TEXT_OFF)
	if not danger: UiSkin.apply_button(b, "ui_plate", Vector2(12, 5))   # HAKO の板の絵(戻れない操作は赤い枠の平らな地のまま)

## タイトルのメニュー:枠のない字だけ。乗ったとき(と選ばれているとき)に、左右に細い線がすっと伸びる(RELIQUIAE 版のタイトルから)
static func menu_item(t: String, danger := false) -> MenuItem:
	var b := MenuItem.new(); b.text = t; b.danger = danger
	b.add_theme_font_override("font", font()); b.add_theme_font_size_override("font_size", FS_CONTROL)
	b.custom_minimum_size.y = 48
	var empty := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]: b.add_theme_stylebox_override(k, empty)
	b.add_theme_color_override("font_color", C_TEXT_SUB)
	b.add_theme_color_override("font_hover_color", C_TEXT_HI)
	b.add_theme_color_override("font_pressed_color", C_TEXT_HI)
	b.add_theme_color_override("font_focus_color", C_TEXT_HI)
	b.add_theme_color_override("font_hover_pressed_color", C_TEXT_HI)
	b.add_theme_color_override("font_disabled_color", C_TEXT_OFF)
	return b

class MenuItem extends Button:
	var danger := false
	var _k := 0.0          # 線の伸び(0〜1)
	var _tw: Tween
	const LINE := 26.0     # 線の長さ
	const GAP := 16.0      # 字と線のすき間

	func _ready() -> void:
		mouse_entered.connect(func(): if not disabled: grab_focus())
		focus_entered.connect(_to.bind(1.0))
		focus_exited.connect(_to.bind(0.0))

	func _to(v: float) -> void:
		if _tw: _tw.kill()
		_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_method(func(x): _k = x; queue_redraw(), _k, v, 0.28 if v > 0.0 else 0.18)

	func _draw() -> void:
		if _k <= 0.001 or disabled: return
		var f := get_theme_font("font"); var fs := get_theme_font_size("font_size")
		var tw := f.get_string_size(tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cy := size.y * 0.5 + 1.0
		var c := (UiTheme.C_DANGER_BORDER if danger else UiTheme.C_ACCENT)
		c.a *= _k
		var half := tw * 0.5 + GAP
		var ln := LINE * _k
		draw_line(Vector2(size.x * 0.5 - half - ln, cy), Vector2(size.x * 0.5 - half, cy), c, 1.0, true)
		draw_line(Vector2(size.x * 0.5 + half, cy), Vector2(size.x * 0.5 + half + ln, cy), c, 1.0, true)

## 並びから 1 つ選ぶボタン(画質の段など)。選ばれている物は差し色の枠と明るい字
static func choice(t: String) -> Button:
	var b := button(t)
	b.toggle_mode = true
	b.custom_minimum_size.x = 96
	b.add_theme_stylebox_override("pressed", box(C_BTN_HOVER, C_ACCENT, 2))
	b.add_theme_stylebox_override("hover_pressed", box(C_BTN_HOVER, C_ACCENT, 2))
	return b

## オン/オフ(CheckButton)。字は左、スイッチは右
static func check(t: String) -> CheckButton:
	var c := CheckButton.new(); c.text = t
	c.add_theme_font_override("font", font()); c.add_theme_font_size_override("font_size", FS_CONTROL)
	c.custom_minimum_size.y = TAP_H
	var empty := StyleBoxEmpty.new()
	c.add_theme_stylebox_override("normal", empty)
	c.add_theme_stylebox_override("pressed", empty)
	c.add_theme_stylebox_override("hover", box(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, Vector2(6, 2)))
	c.add_theme_stylebox_override("hover_pressed", box(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, Vector2(6, 2)))
	c.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), C_ACCENT, 1, Vector2(6, 2)))
	c.add_theme_icon_override("checked", switch_icon(true))
	c.add_theme_icon_override("unchecked", switch_icon(false))
	c.add_theme_icon_override("checked_mirrored", switch_icon(true))
	c.add_theme_icon_override("unchecked_mirrored", switch_icon(false))
	c.add_theme_icon_override("checked_disabled", switch_icon(true, true))
	c.add_theme_icon_override("unchecked_disabled", switch_icon(false, true))
	for k in ["font_color", "font_pressed_color"]: c.add_theme_color_override(k, C_TEXT)
	for k in ["font_hover_color", "font_hover_pressed_color", "font_focus_color"]: c.add_theme_color_override(k, C_TEXT_HI)
	return c

static func slider(lo: float, hi: float, st: float) -> HSlider:
	var sl := HSlider.new(); sl.min_value = lo; sl.max_value = hi; sl.step = st
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	style_slider(sl)
	return sl

static func style_slider(sl: HSlider) -> void:
	var track := box(C_BTN, C_BTN_BORDER, 1, Vector2(0, 3))
	var fill := box(C_ACCENT.darkened(0.35), C_ACCENT.darkened(0.35), 0, Vector2(0, 3))
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", box(C_ACCENT.darkened(0.15), C_ACCENT.darkened(0.15), 0, Vector2(0, 3)))
	sl.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), C_ACCENT, 1, Vector2(0, 0)))

## タブ:選ばれているタブは下に差し色の線、乗ったときは字が明るく
static func style_tabs(t: TabContainer) -> void:
	t.add_theme_font_override("font", font_head()); t.add_theme_font_size_override("font_size", FS_CONTROL)
	var sel := StyleBoxFlat.new(); sel.bg_color = Color(1, 1, 1, 0.05)
	sel.border_color = C_ACCENT; sel.border_width_bottom = 2
	sel.content_margin_left = 24; sel.content_margin_right = 24
	sel.content_margin_top = (TAP_H - FS_CONTROL * 1.4) * 0.5; sel.content_margin_bottom = sel.content_margin_top   # タブも 44 pt
	var un := sel.duplicate(); un.bg_color = Color(0, 0, 0, 0); un.border_color = Color(0, 0, 0, 0)
	var hov := sel.duplicate(); hov.bg_color = Color(1, 1, 1, 0.04); hov.border_color = C_BTN_HOVER_BORDER; hov.border_width_bottom = 1
	t.add_theme_stylebox_override("tab_selected", sel)
	t.add_theme_stylebox_override("tab_unselected", un)
	t.add_theme_stylebox_override("tab_hovered", hov)
	t.add_theme_stylebox_override("tab_focus", box(Color(0, 0, 0, 0), C_ACCENT, 1))
	var pn := StyleBoxFlat.new(); pn.bg_color = Color(0, 0, 0, 0)
	pn.border_color = C_RULE; pn.border_width_top = 1
	pn.content_margin_top = 10; pn.content_margin_bottom = 4
	t.add_theme_stylebox_override("panel", pn)
	t.add_theme_color_override("font_selected_color", C_TEXT_HI)
	t.add_theme_color_override("font_unselected_color", C_TEXT_SUB)
	t.add_theme_color_override("font_hovered_color", C_TEXT_HI)

## 項目の名前+右に部品、の 1 行
static func row(title: String, w := 190) -> HBoxContainer:
	var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 14)
	var l := label(title, FS_BODY); l.custom_minimum_size.x = w
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(l)
	return r

## 選ぶ(OptionButton)。並びの窓も同じ見た目にする
static func option(items: Array) -> OptionButton:
	var o := OptionButton.new()
	for i in items: o.add_item(i)
	style_button(o)
	o.custom_minimum_size = Vector2(220, 38)
	var pm := o.get_popup()
	pm.add_theme_font_override("font", font()); pm.add_theme_font_size_override("font_size", FS_BODY)
	pm.add_theme_stylebox_override("panel", box(C_PANEL, C_PANEL_BORDER, 1, Vector2(4, 4)))
	pm.add_theme_stylebox_override("hover", box(C_BTN_HOVER, C_BTN_HOVER_BORDER, 1, Vector2(8, 4)))
	pm.add_theme_color_override("font_color", C_TEXT)
	pm.add_theme_color_override("font_hover_color", C_TEXT_HI)
	return o

static func separator() -> ColorRect:
	var r := ColorRect.new(); r.color = C_RULE; r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## オン/オフのスイッチの絵(オフ:暗い溝+左に灰色の丸/オン:差し色の溝+右に明るい丸)。色だけでなく丸の位置でも分かる
static var _switch_cache := {}

static func switch_icon(on: bool, off_state := false) -> Texture2D:
	var key := "%s%s" % [on, off_state]
	if _switch_cache.has(key): return _switch_cache[key]
	var w := 44; var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var track := C_ACCENT.darkened(0.25) if on else C_BTN
	var edge := C_ACCENT if on else C_BTN_HOVER_BORDER.darkened(0.25)
	var knob := C_TEXT_HI if on else C_TEXT_SUB
	if off_state: track = C_BTN_OFF; edge = C_BTN_OFF.lightened(0.1); knob = C_TEXT_OFF
	var r := h / 2.0
	var kc := Vector2(w - r, r) if on else Vector2(r, r)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var cx := clampf(p.x, r, w - r)
			var d := p.distance_to(Vector2(cx, r))       # 角の丸い溝までの距離
			var col := Color(0, 0, 0, 0)
			if d <= r: col = edge
			if d <= r - 1.2: col = track
			if p.distance_to(kc) <= r - 3.5: col = knob
			if d > r - 0.6 and d <= r: col.a *= clampf((r - d) / 0.6, 0.0, 1.0)
			img.set_pixel(x, y, col)
	var t := ImageTexture.create_from_image(img)
	_switch_cache[key] = t
	return t

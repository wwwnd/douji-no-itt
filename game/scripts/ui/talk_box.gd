extends Control
class_name TalkBox
## 会話の窓(作者 2026-12-15「本当に会話してるように、ごにょごにょって音を入れて 会話テキストが流れるように」)。
## 画面の下に窓、左上に話す人の名前。字は 1 字ずつ流れ(TALK_CPS)、「、」「。」で少し止まり、字に合わせて しゃべる音(scripts/voice.gd)。
## タップ・クリック・Enter/Space:流れている途中なら出しきる → もう 1 回で次の行 → 最後の行のあとで finished。右上に小さく「とばす」。
## 行は [話す人, 文](rules/data/keepsake_data.gd)。話す人 "" は地の文(名前なし・音なし)。数字と色は battle_theme.gd(T)の TALK_*。
## 使う所:はじめの話(scripts/ui/prologue.gd)・章の終わり(scripts/run_screen.gd)・部屋の思い出(scripts/ui/nest_screen.gd)。

signal finished(skipped: bool)

const T := preload("res://scripts/ui/battle_theme.gd")
const KD := preload("res://rules/data/keepsake_data.gd")

var lines: Array = []          # add_child の前に入れる
var dim := true                # うしろを暗くする(はじめの話は黒地なので false)
var auto := false              # 試し:流れ終わったら少し待って次へ
var line_i := -1
var _text := ""
var _who := ""
var _shown := 0
var _wait := 0.0
var _done := false
var _auto_t := 0.0

var _bg: ColorRect
var _panel: Panel
var _name: Label
var _body: Label
var _more: Label
var btn_skip: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = ColorRect.new(); _bg.color = T.C_DIM if dim else Color(0, 0, 0, 0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_panel = Panel.new(); _panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", T.box(T.C_TALK_BOX, T.C_TALK_BORDER, 2, 10.0))
	add_child(_panel)
	_name = T.label("", T.TALK_NAME_FS_PT, T.C_TEXT_WARM); add_child(_name)
	_body = T.label("", T.TALK_FS_PT, T.C_TEXT)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_body)
	_more = T.label("▼", T.FS_SMALL_PT, T.C_TEXT_SUB); add_child(_more)
	btn_skip = T.keyable(T.button("とばす", T.PROLOGUE_SKIP_PT))
	btn_skip.pressed.connect(skip)
	add_child(btn_skip)
	get_viewport().size_changed.connect(_layout)
	_layout()
	next()

func _layout() -> void:
	var W := size.x if size.x > 0 else get_viewport_rect().size.x
	var H := size.y if size.y > 0 else get_viewport_rect().size.y
	var side := T.side_px()
	var h := T.px(T.TALK_BOX_H_PT)
	var r := Rect2(side, H - T.bottom_px() - h, W - side * 2.0, h)
	_panel.position = r.position; _panel.size = r.size
	var pad := T.px(12.0)
	var nh := T.fs(T.TALK_NAME_FS_PT) * 1.5
	_name.position = r.position + Vector2(pad, pad * 0.6); _name.size = Vector2(r.size.x * 0.5, nh)
	_body.position = r.position + Vector2(pad, pad * 0.6 + nh); _body.size = Vector2(r.size.x - pad * 3.0, r.size.y - nh - pad)
	_more.size = Vector2(T.px(20), T.px(20)); _more.position = r.end - _more.size - Vector2(pad, pad * 0.5)
	var bs := btn_skip.get_combined_minimum_size()
	btn_skip.size = bs
	btn_skip.position = Vector2(r.end.x - bs.x, r.position.y - bs.y - T.px(T.TAP_GAP_PT))
	T.refont(self)

## 次へ:流れている途中なら出しきる/出しきっていれば次の行/最後の行のあとは終わり
func next() -> void:
	if _done: return
	if line_i >= 0 and _shown < _text.length():
		_shown = _text.length(); _body.visible_characters = -1; _more.visible = true
		return
	line_i += 1
	if line_i >= lines.size():
		_finish(false); return
	var ln: Array = lines[line_i]
	_who = str(ln[0]); _text = tr(str(ln[1]))
	_name.text = tr(KD.NAMES.get(_who, "")) if _who != "" else ""
	_name.add_theme_color_override("font_color", T.C_TALK_NAME.get(_who, T.C_TEXT_WARM))
	_body.text = _text
	_body.add_theme_color_override("font_color", T.C_TEXT if _who != "" else T.C_TEXT_SUB)
	_shown = 0; _wait = 0.0; _auto_t = 0.0
	_body.visible_characters = 0
	_more.visible = false

func _process(dt: float) -> void:
	if _done or line_i < 0 or line_i >= lines.size(): return
	if _shown >= _text.length():
		if auto:
			_auto_t += dt
			if _auto_t > 0.6: next()
		return
	_wait -= dt
	var ask := _text.ends_with("？") or _text.ends_with("?")
	while _wait <= 0.0 and _shown < _text.length():
		var ch := _text[_shown]
		_shown += 1
		Voice.say(self, _who, ch, _shown - 1, ask)
		_wait += float(T.TALK_STOP_SEC.get(ch, 1.0 / T.TALK_CPS))
	_body.visible_characters = _shown
	if _shown >= _text.length(): _more.visible = true

func skip() -> void:
	_finish(true)

func _finish(skipped: bool) -> void:
	if _done: return
	_done = true
	finished.emit(skipped)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:   # タッチは指からマウスに写る
		next(); accept_event()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or _done: return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		next(); get_viewport().set_input_as_handled()

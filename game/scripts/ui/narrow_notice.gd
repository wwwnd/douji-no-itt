extends CanvasLayer
class_name NarrowNotice
## 画面が縦に細いとき(ブラウザの窓を細くした・スマホを縦に持った)に「横長にしてください」を全面に出す。
## 盤と扇は横長(横 ÷ 縦 が Device.NARROW_ASPECT 以上)でしか入らないので、そのあいだは下の画面を押せなくする。
## 色・字は scripts/ui/battle_theme.gd(T)。main.gd が 1 つ置く。

const T := preload("res://scripts/ui/battle_theme.gd")

var _bg: ColorRect
var _title: Label
var _body: Label

func _ready() -> void:
	layer = 80
	_bg = ColorRect.new(); _bg.color = T.C_SCREEN_BG
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT); _bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_title = T.label("横長にしてください", T.FS_HEAD_PT, T.C_TEXT_HI)
	_body = T.label("この画面は横長で遊びます(窓を広げるか、端末を横に)", T.FS_BODY_PT, T.C_TEXT_SUB)
	for l in [_title, _body]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bg.add_child(l)
	visible = false
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	fit_to(get_viewport().get_visible_rect().size)

## その画面の大きさで出す・隠す(テストは大きさを渡して試す)
func fit_to(s: Vector2) -> void:
	var was := visible
	visible = Device.narrow(s)
	if visible and not was: print("[narrow] 横長にしてください ", s)
	var m := T.px(T.TAP_GAP_PT * 2)
	_title.position = Vector2(m, s.y * 0.4); _title.size = Vector2(s.x - m * 2, T.fs(T.FS_HEAD_PT) * 1.6)
	_body.position = Vector2(m, _title.position.y + _title.size.y + m * 0.5); _body.size = Vector2(s.x - m * 2, T.fs(T.FS_BODY_PT) * 4.0)

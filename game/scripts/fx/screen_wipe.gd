extends CanvasLayer
class_name ScreenWipe
## 画面の切り替わり:墨がしみるようなディザの幕(shaders/screen_wipe.gdshader)。部屋 ⇄ 戦い・タイトルへ・はじめ に使う。
##   await wipe.cover()   # うめる(前の画面をかくす)
##   … 画面を入れかえる …
##   await wipe.reveal()  # あける
## 「動きを減らす」の設定では、しみずに すっと暗くなる・明ける(短く)。
## 色と秒は ここだけ(色は UI の決まり:純黒でなく夜の紙の墨・ふちはランタンの色)。

const SHADER := preload("res://shaders/screen_wipe.gdshader")
const COVER_SEC := 0.45
const REVEAL_SEC := 0.55
const CALM_SEC := 0.2
const INK := Color(0.035, 0.03, 0.06)
const EDGE := Color(1.0, 0.70, 0.38)
const DOT_PX := 4.0          # 1280 × 720 の基準で 360 ドットの 1 ドット = 2 px。スマホの高解像度では 4 px 前後

var _rect: ColorRect
var _mat: ShaderMaterial
var _prog := 0.0
var _warm := false     # はじめの 2 フレームは 幕がなくても描く(シェーダーを先に組み立てる。ブラウザ版で 幕を引くときに止まらない)

func _init() -> void:
	layer = 90
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new(); _mat.shader = SHADER
	_mat.set_shader_parameter("ink", INK); _mat.set_shader_parameter("edge", EDGE)
	_rect.material = _mat
	add_child(_rect)

func _ready() -> void:
	_fit()
	get_viewport().size_changed.connect(_fit)
	for i in 2: await get_tree().process_frame
	_warm = true
	set_progress(_prog)

func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("aspect", s.x / maxf(1.0, s.y))
	var win := Vector2(DisplayServer.window_get_size()) if not OS.has_feature("web") else s
	_mat.set_shader_parameter("dot_px", maxf(2.0, roundf(win.y / 360.0)))

func set_progress(v: float) -> void:
	_prog = v
	_mat.set_shader_parameter("prog", v)
	_rect.visible = v > 0.0 or not _warm     # 幕が無いときは描かない(画面の大きさの 1 枚を 毎フレーム 計算しない)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP if v > 0.5 else Control.MOUSE_FILTER_IGNORE   # 幕の間は押せない

static func _calm() -> bool:
	return bool(Gfx.settings.get("reduce_motion", false))

func cover() -> void:
	var tw := create_tween()
	tw.tween_method(set_progress, 0.0, 1.0, CALM_SEC if _calm() else COVER_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished

func reveal() -> void:
	var tw := create_tween()
	tw.tween_method(set_progress, 1.0, 0.0, CALM_SEC if _calm() else REVEAL_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished

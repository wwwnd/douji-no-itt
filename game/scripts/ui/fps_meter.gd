extends CanvasLayer
class_name FpsMeter
## 左上の小さな字で「60 FPS」と描く人(GPU)の名前を出す。GPU が使えていない(CPU で描いている)ときは そう知らせる。設定の「フレームレートを表示」(Gfx の show_fps)が「入」のときだけ。
## 画面(tree.root)の子に 1 つだけ置くので、場面が変わっても残る。sync() は Gfx が設定を当てるたびに呼ぶ。数字は ui_theme.gd の FPS_*。

const NODE_NAME := "FpsMeter"

var _fps: Label
var _gpu: Label
var _t := 0.0

## 設定に合わせて 出す・消す
static func sync(tree: SceneTree) -> void:
	if tree == null or tree.root == null: return
	var on := bool(Gfx.settings.get("show_fps", false))
	var now := tree.root.get_node_or_null(NODE_NAME)
	if on and now == null:
		var m := FpsMeter.new(); m.name = NODE_NAME
		tree.root.add_child.call_deferred(m)
	elif not on and now != null:
		now.queue_free()

func _ready() -> void:
	layer = UiTheme.FPS_LAYER
	var box := VBoxContainer.new()
	box.position = UiTheme.FPS_POS
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_fps = UiTheme.label("", UiTheme.FS_SMALL, UiTheme.C_TEXT_HI, true)
	_fps.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(_fps)
	_gpu = UiTheme.label(RenderingServer.get_video_adapter_name(), UiTheme.FPS_FS_GPU, UiTheme.C_TEXT_SUB, true)
	_gpu.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(_gpu)
	if Gfx.software_gpu():
		box.add_child(UiTheme.label("GPU を使わず CPU で描いています(ブラウザの設定を確かめて)", UiTheme.FPS_FS_GPU, UiTheme.C_NOTICE, true))
	_show()

func _process(dt: float) -> void:
	_t += dt
	if _t < UiTheme.FPS_EVERY: return
	_t = 0.0
	_show()

func _show() -> void:
	_fps.text = "%d FPS" % int(round(Engine.get_frames_per_second()))

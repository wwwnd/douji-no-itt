extends RefCounted
class_name ScreenShape
## 窓の形に合わせて 基準の大きさを入れかえる(1 か所)。横長 = 1280 × 720・縦長(BattleTheme.is_portrait)= 720 × 1280。
## どちらも 短い辺 720 = いちばん小さい iPhone の 375 pt なので、BattleTheme.px()・ui_theme.gd の px の数字はそのまま使える。
## 窓の大きさが変わるたび(スマホを回した・ブラウザの窓を変えた)に入れかえる。タイトル・ゲームの入口(title.gd・main.gd)が ensure() を呼ぶ。

const LAND := Vector2i(1280, 720)
const PORT := Vector2i(720, 1280)

static var _hooked := false

static func ensure(tree: SceneTree) -> void:
	var root := tree.root
	if not _hooked:
		_hooked = true
		root.size_changed.connect(func(): _apply(root))
	_apply(root)

static func _apply(root: Window) -> void:
	var want := PORT if BattleTheme.is_portrait() else LAND
	if root.content_scale_size != want: root.content_scale_size = want

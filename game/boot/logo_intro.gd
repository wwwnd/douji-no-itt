extends Node
## **入口(boot/)の部品**:本体(scripts/ の class)を使わない。
## 起動したときに最初に流れる、ロゴの演出。動画と音・下地の色は boot/opening_config.gd(LOGO_…)。
## 起動の画面(boot_splash)の色を動画の最初の色にそろえて、つなぎ目を見せない(tools/apply_config.py が project.godot に写す)。
## 飛ばせない。自動の試し(--autotest)のときは流さない。

const Cfg := preload("res://boot/opening_config.gd")

const NEXT_SCENE := "res://loading.tscn"   # ロゴ → Loading(更新を確かめて本体を読む)→ タイトル(2026-12-03 作者)
const TEST_SCENE := "res://main.tscn"    # 自動の試し・見本はゲームへ直接
const BG := Cfg.LOGO_BG     # 動画の最初の色。project.godot の boot_splash/bg_color と同じ
const HOLD := 0.25          # 動画が終わってから止めておく時間
const FADE := 1.0           # 黒へ消える時間(ゆっくり。そのあと Loading が暗い所から出てくる)
const SAFETY := Cfg.LOGO_SAFETY   # 動画が流れなかったときも、この秒数で先へ進む

var video: VideoStreamPlayer
var sound: AudioStreamPlayer
var black: ColorRect
var _t := 0.0
var _leaving := false

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)   # 場面が切りかわる一瞬の下地を黒に(ロゴ → Loading で灰色が見えていた・2026-12-03)
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--autotest") or s.begins_with("--stylelab"):
			get_tree().change_scene_to_file.call_deferred(TEST_SCENE); return
		if s.begins_with("--loading-test"):     # Loading 画面だけを撮る・試す
			get_tree().change_scene_to_file.call_deferred(NEXT_SCENE); return
	_apply_window_mode()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # パソコン:カーソルはずっと出す(隠すと、ブラウザ版で画面に入ったとたん消えて見える・作者 2026-12-15)
	var layer := CanvasLayer.new(); add_child(layer)
	var bg := ColorRect.new(); bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(bg)
	video = VideoStreamPlayer.new()
	video.stream = load(Cfg.LOGO_VIDEO)
	video.expand = true
	video.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(video)
	if Cfg.LOGO_FIT != "stretch":     # 縦横の比を保つ(cover = はみ出た所を切って画面いっぱい・2026-12-15 作者「つぶさないけど横に黒い余白は出したくない」)
		video.set_anchors_preset(Control.PRESET_TOP_LEFT)
		get_viewport().size_changed.connect(_fit_video)
		_fit_video()
	sound = AudioStreamPlayer.new()
	sound.stream = load(Cfg.LOGO_SOUND)
	add_child(sound)
	black = ColorRect.new(); black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(black)
	video.finished.connect(func(): _leave(FADE, HOLD))
	video.play(); sound.play()

## 動画を縦横の比のまま、画面のまん中に置く(cover = 画面を全部うめる・contain = 全部見せる)
func _fit_video() -> void:
	var vs := get_viewport().get_visible_rect().size
	var k := maxf(vs.x / Cfg.LOGO_ASPECT, vs.y) if Cfg.LOGO_FIT == "cover" else minf(vs.x / Cfg.LOGO_ASPECT, vs.y)
	var sz := Vector2(k * Cfg.LOGO_ASPECT, k)
	video.size = sz
	video.position = (vs - sz) * 0.5

## 起動したらすぐ、設定の「全画面」に合わせる(2026-12-03 作者「起動時は窓なのに、更新のあとは全画面になる。設定で統一して、はじめは全画面」)。
## 設定は本体の Gfx と同じ user://graphics.json の fullscreen(無いときは全画面)。入口なので Gfx は使わず、ファイルを直接読む。
static func _apply_window_mode() -> void:
	if OS.has_feature("web"): return
	var full := true
	if FileAccess.file_exists("user://graphics.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://graphics.json"))
		if d is Dictionary and d.has("fullscreen"): full = bool(d.fullscreen)
	var now := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full != now:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)

func _process(dt: float) -> void:
	_t += dt
	if _t > SAFETY: _leave(FADE, 0.0)

## ロゴは飛ばせない(2026-12-03 作者「すぐクリックするとスキップできてしまう。それもなしにしたい」)。前はキー・クリックで飛ばせた。

func _leave(fade: float, hold: float) -> void:
	if _leaving: return
	_leaving = true
	var tw := create_tween()
	if hold > 0.0: tw.tween_interval(hold)
	tw.tween_property(black, "color:a", 1.0, fade)
	tw.parallel().tween_property(sound, "volume_db", -40.0, fade)
	tw.tween_callback(_go)

func _go() -> void:
	get_tree().change_scene_to_file(NEXT_SCENE)

extends Control
## Loading 画面。ロゴの演出のあと、いつも出る。ここで更新をかならず確かめ、
## 新しい版があればその場でとって入れかえ(ゲームは閉じない)、本体を読んでからタイトルへ進む。
## 後ろは、絵を計算でゆらす背景と環境音(boot/ambience.gd。タイトル画面まで切れずに続く)。
## **入口(boot/)の部品**:本体(scripts/ の UiTheme・I18n・Gfx など)を使わない。使うと、その部品が起動のたびに
##   古い版のまま残る(docs/auto_update.md)。色・字・フォントは boot/opening_config.gd(入口の設定)から読む。
## 字の形:大きな英字の上に小さく訳/説明は選んだ言葉だけ。
## 確かめる用:--loading-test=check|dl|restart|offline|wait|broken|load(見た目だけ止めて出す)・--loading-shot=<png>(2.5 秒で撮って終わる)・--lang=ja

const BODY_SCENE := "res://title.tscn"
const Cfg := preload("res://boot/opening_config.gd")
const Ambience := preload("res://boot/ambience.gd")   # 背景と環境音(タイトルまで続くので、この場面の外に置く)
const AMB_IN := 3.2         # 背景と音が、暗い所からゆっくり入ってくる時間(作者 2026-12-03「暗い画面からゆっくりローディング画面に」)
const MIN_SHOW := 4.6       # 更新がなくても、この秒数は見せる(ゆっくり出てくる分を見せきる)
const FADE_IN := 1.6         # 字とゲージは、背景が少し出てから
const UI_DELAY := 1.4
const FADE_OUT := 1.0
const RETRY := 5.0          # 本体が無くてつながらないとき、やり直す間隔

# 色は入口の設定から(本体の UiTheme も同じ設定を読むので、いつもそろう)
const C_TEXT := Cfg.C_TEXT
const C_TEXT_SUB := Cfg.C_TEXT_SUB
const C_TEXT_ACCENT := Cfg.C_TEXT_ACCENT
const C_ACCENT := Cfg.C_ACCENT
const C_SHADOW := Cfg.C_SHADOW
const C_BAR_BG := Cfg.C_BAR_BG
const C_BAR_LINE := Cfg.C_BAR_LINE
const C_BAR_OUTER := Cfg.C_BAR_OUTER
const FS_SMALL := 16
const FS_BODY := 18
const FS_DISPLAY_SUB := 40
const MARGIN := 56


enum Phase { UPDATE, LOAD, LEAVE, STOP }

var _ja := false
var _phase := Phase.UPDATE
var _t := 0.0
var _retry_t := 0.0
var _offline_t := 0.0
var _test := ""
var _shot := ""
var _amb: Node             # /root/BootAmbience(背景と環境音)
var _ui: Control           # この場面の字とゲージ(出るときにこれだけ消す)
var _status: Label
var _ver: Label
var _notes: Label
var _bar: Bar

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # カーソルは隠さない(logo_intro.gd と同じ)
	_ja = _read_lang() == "ja"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--loading-test="): _test = a.substr(15)
		if a.begins_with("--loading-shot="): _shot = a.substr(15)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_amb = Ambience.ensure(get_tree())
	_amb.fade_in(AMB_IN)
	_build_ui()

func _read_lang() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="): return a.substr(7)
	if FileAccess.file_exists("user://graphics.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://graphics.json"))
		if d is Dictionary: return str(d.get("lang", "en"))
	return "en"

func _tx(key: String) -> String:
	if key == "load": return ""
	return Cfg.TEXT[key][1 if _ja else 0]

## ---- 字とゲージ(左下に小さく) ----
func _build_ui() -> void:
	var shade := TextureRect.new()      # 下を少し暗くして、動く絵の上でも字が読めるようにする
	var g := Gradient.new(); g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.78)])
	var gt := GradientTexture2D.new(); gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0); gt.fill_to = Vector2(0.5, 1.0); gt.width = 4; gt.height = 128
	shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); shade.offset_top = -260.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui = Control.new(); _ui.set_anchors_preset(Control.PRESET_FULL_RECT); _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	_ui.add_child(shade)

	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 2)
	col.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.offset_left = MARGIN; col.offset_bottom = -MARGIN + 8
	col.custom_minimum_size = Vector2(420, 0)
	_ui.add_child(col)
	if _ja:
		var sub := _label(Cfg.LOADING_TITLE_JA, FS_SMALL, C_TEXT_SUB, _font_body())   # 大きな英字の上に小さく訳
		col.add_child(sub)
	var title := _label(Cfg.LOADING_TITLE, FS_DISPLAY_SUB, C_TEXT_ACCENT, Cfg.make_display_font())
	col.add_child(title)
	_bar = Bar.new(); _bar.custom_minimum_size = Vector2(420, 7)
	_bar.c_bg = C_BAR_BG; _bar.c_line = C_BAR_LINE; _bar.c_outer = C_BAR_OUTER; _bar.c_fill = C_ACCENT
	col.add_child(_bar)
	_status = _label("", FS_BODY, C_TEXT, _font_body())
	_status.custom_minimum_size = Vector2(0, 26)
	col.add_child(_status)

	var right := VBoxContainer.new(); right.add_theme_constant_override("separation", 4)
	right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN; right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	right.offset_right = -MARGIN; right.offset_bottom = -MARGIN + 8
	right.alignment = BoxContainer.ALIGNMENT_END
	_ui.add_child(right)
	_notes = _label("", FS_SMALL, C_TEXT_SUB, _font_body()); _notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_notes)
	_ver = _label("", FS_SMALL, C_TEXT_SUB, _font_body()); _ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_ver)

	_ui.modulate.a = 0.0
	create_tween().tween_property(_ui, "modulate:a", 1.0, FADE_IN).set_delay(UI_DELAY).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _font_body() -> Font:
	var ja_font: Font = load(Cfg.FONT_JA)
	if _ja: return ja_font
	return Cfg.make_en_font(Cfg.FONT_EN_WEIGHT, ja_font)      # 予備に日本語のフォント:更新の内容(日本語)も出せるように

func _label(text: String, fs: int, c: Color, f: Font) -> Label:
	var l := Label.new(); l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", C_SHADOW)
	l.add_theme_constant_override("shadow_offset_x", 1); l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 4)
	return l

## ---- 進め方 ----
func _process(dt: float) -> void:
	_t += dt
	var st: int = Updater.state
	var b := Updater.bytes; var tb := Updater.total_bytes
	var lv := Updater.local_version; var rv := Updater.remote_version
	var nt := Updater.notes
	var key := "load"
	if _test != "":
		lv = "0.1.8"; rv = "0.1.9"; nt = PackedStringArray(["サンプルの更新の内容 1", "サンプルの更新の内容 2"])
		st = -1; key = _test
		if _test == "dl": tb = 41_000_000; b = 26_500_000
	elif _phase == Phase.UPDATE:
		match st:
			Updater.State.CHECKING: key = "check"
			Updater.State.DOWNLOADING: key = "dl"
			Updater.State.RESTARTING: key = "restart"
			Updater.State.DONE: _start_body()
			Updater.State.OFFLINE:
				if Updater.has_body():
					key = "offline"; _offline_t += dt
					if _offline_t > 1.4: _start_body()
				else:                      # 入口だけで本体がまだ無い:つながるまで待って、やり直す
					key = "wait"; _retry_t += dt
					if _retry_t >= RETRY: _retry_t = 0.0; Updater.check()
	elif _phase == Phase.LOAD:
		_poll_body()
	elif _phase == Phase.STOP:
		key = "broken"
	match key:
		"check", "wait": _bar.k = -1.0
		"dl": _bar.k = float(b) / maxf(1.0, float(tb))
		"restart": _bar.k = 1.0
		"offline", "broken": _bar.k = 0.0
		_: _bar.k = -1.0
	_status.text = _tx(key) + ("  %.1f / %.1f MB" % [b / 1e6, tb / 1e6] if key == "dl" else "")
	_ver.text = ("Ver %s → %s" % [lv, rv]) if key == "dl" or key == "restart" else ("Ver %s" % lv if lv != "0" else "")
	_notes.text = "\n".join(nt.slice(0, 3)) if key == "dl" or key == "restart" else ""
	_bar.queue_redraw()
	if _shot != "" and _t >= 3.5:
		get_viewport().get_texture().get_image().save_png(_shot)
		get_tree().quit()

## 更新が終わった(か、つながらない):本体を読んで、タイトルを裏で読みはじめる
func _start_body() -> void:
	if not Updater.load_body() or ResourceLoader.load_threaded_request(BODY_SCENE, "", not OS.has_feature("web")) != OK:   # ブラウザ版は裏の糸を使わない
		Updater.mark_body_broken(); _phase = Phase.STOP; return
	_phase = Phase.LOAD
	for a in OS.get_cmdline_user_args():
		if a == "--loading-quit": get_tree().quit()      # 通しの試し用:本体を読めた所で終わる

func _poll_body() -> void:
	match ResourceLoader.load_threaded_get_status(BODY_SCENE):
		ResourceLoader.THREAD_LOAD_LOADED:
			if _t < MIN_SHOW or _shot != "": return
			if _warm_left < 0: _warm_up(); return          # タイトルで初めて使う物を、見えない所で先に 1 回描いておく
			if _warm_left > 0: _warm_left -= 1; return
			_phase = Phase.LEAVE
			var scene: PackedScene = ResourceLoader.load_threaded_get(BODY_SCENE)
			if not _scene_ok(scene): Updater.mark_body_broken(); _phase = Phase.STOP; return
			var tw := create_tween()
			tw.tween_property(_ui, "modulate:a", 0.0, FADE_OUT)      # 字とゲージだけ消す。背景と音はタイトルまで続く
			tw.tween_callback(func(): get_tree().change_scene_to_packed(scene))
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			Updater.mark_body_broken(); _phase = Phase.STOP

## タイトルが始まった最初のコマで、題名の波紋・終わる確認の絵の仕掛けと大きな題名の字の準備が重なり、一瞬止まっていた(作者 2026-12-04「Loading が終わったあと一瞬カクつく」)。
## Loading の間に、右下のすみ(黒い所)に、ほぼ透明でそれらを数コマ描いておく。本体の class は使わず、ファイルの名前で読む(入口の決まり)。
var _warm_left := -1
var _warm: Control
func _warm_up() -> void:
	_warm_left = 4
	_warm = Control.new(); _warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warm.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); _warm.position = get_viewport_rect().size - Vector2(8, 8)
	_warm.modulate.a = 0.004
	add_child(_warm)
	for sh in ["res://shaders/title_reveal.gdshader", "res://shaders/quit_veil.gdshader"]:
		if not ResourceLoader.exists(sh): continue
		var r := ColorRect.new(); r.size = Vector2(4, 4)
		var m := ShaderMaterial.new(); m.shader = load(sh); r.material = m
		_warm.add_child(r)
	var en_words := Cfg.PRESS_ANY_KEY; var ja_words := ""
	for k in ["create", "join", "settings", "quit", "return"]:
		en_words += " " + Cfg.en(k); ja_words += " " + Cfg.ja(k)
	var ja_font: Font = load(Cfg.FONT_JA)
	for f in [[Cfg.make_display_font(), Cfg.TITLE_FONT_SIZE, Cfg.GAME_TITLE], [Cfg.make_en_font(Cfg.FONT_EN_WEIGHT, ja_font), 18, en_words], [ja_font, 18, ja_words]]:
		var l := Label.new(); l.text = f[2]
		l.add_theme_font_override("font", f[0]); l.add_theme_font_size_override("font_size", f[1])
		_warm.add_child(l)

## 読めた場面が本当に動くか(スクリプトがこわれていると、場面だけ読めて画面がまっ黒になる)
func _scene_ok(scene: PackedScene) -> bool:
	if scene == null or not scene.can_instantiate(): return false
	var st := scene.get_state()
	for i in st.get_node_property_count(0):
		if st.get_node_property_name(0, i) == "script":
			var sc = st.get_node_property_value(0, i)
			return sc is Script and sc.can_instantiate()
	return true

## 細いゲージ(プレイ中のバーと同じ考え方:暗い溝+真鍮の細い枠)。k < 0 は「進み具合が分からない」ときの流れる光
class Bar extends Control:
	var k := 0.0
	var c_bg: Color; var c_line: Color; var c_outer: Color; var c_fill: Color
	func _draw() -> void:
		var w := size.x; var h := size.y
		draw_rect(Rect2(-2, -2, w + 4, h + 4), c_outer)
		draw_rect(Rect2(-1, -1, w + 2, h + 2), c_line, false, 1.0)
		draw_rect(Rect2(0, 0, w, h), c_bg)
		if k < 0.0:
			var x := fmod(Time.get_ticks_msec() / 1000.0 * 0.6, 1.3) - 0.3
			draw_rect(Rect2(w * clampf(x, 0.0, 1.0), 1, w * (clampf(x + 0.3, 0.0, 1.0) - clampf(x, 0.0, 1.0)), h - 2), c_fill * Color(1, 1, 1, 0.7))
		elif k > 0.0:
			draw_rect(Rect2(0, 1, w * clampf(k, 0.0, 1.0), h - 2), c_fill)

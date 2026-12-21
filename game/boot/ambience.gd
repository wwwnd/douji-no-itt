extends CanvasLayer
## 背景と環境音。Loading 画面からタイトル画面まで、切れずに続く。絵・音・色は boot/opening_config.gd(BG_…・AMBIENCE…)。
## 作者「タイトル画面までずっと背景と音が続いていてほしい」→ 場面(Loading・タイトル)の中に置かず、いちばん上(/root/BootAmbience)に 1 つだけ置く。
##   Loading 画面が作り、タイトル(本体の title.gd)はあれば使う。ゲームに入るときに消え、タイトルにもどるとまた出る。
## **入口(boot/)の部品**:本体(scripts/ の class)を使わない。本体からは名前で探して call する(get_node_or_null("/root/BootAmbience"))。
##   本体が呼んでよいのは fade_in(秒)・fade_out(秒)・stop_now() の 3 つ(変えない)と、2026-12-03 に足した big_ripple(uv)。
##   big_ripple は古い入口には無いので、本体は has_method で確かめてから呼ぶ。
## 絵は boot/bg/、動きは boot/loading_bg.gdshader(docs/loading_bg.md)。
## BG_MODE = "world" のときは、絵の代わりに HAKO の物を並べた小さな 3D の世界(boot/title_world.gd・置き方は boot/title_world_config.gd)。

const Cfg := preload("res://boot/opening_config.gd")
const NODE_NAME := "BootAmbience"
const AMB := Cfg.AMBIENCE    # 環境音(つなぎ目のない輪)
const AMB_DB := Cfg.AMBIENCE_DB   # 音の大きさ
const BG_HOLD := Cfg.BG_HOLD        # 絵が 2 枚以上あるとき、次の絵へ移るまで
const BG_MIX := Cfg.BG_MIX          # 絵が入れかわる時間
const BG_DIR := Cfg.BG_DIR
const BG_FILES := Cfg.BG_FILES   # この順にめぐる・ある物だけ使う

var _mat: ShaderMaterial
var _bg: ColorRect
var _tex: Array[Texture2D] = []
var _bg_i := 0
var _bg_t := 0.0
var _amb: AudioStreamPlayer
var _fade := 0.0             # 0 = 見えない・聞こえない/1 = 出ている
var _tw: Tween
var _play_on_ready := false
var _ft := false            # 試し用:--frametimes で、重いコマ(34 ms より長い)を書き出す
var _ft_t := 0.0
var _big_age := -1.0         # タイトルが浮かぶときの大きな波紋(0 から数える。-1 = なし)
var _title_uv := Vector2(0.5, 0.35)   # 題字の ふだんの 場所(big_ripple で決まる)
var _title_uv_set := false
var _world: SubViewport      # BG_MODE = "world" のときの 3D の世界(ドット絵の大きさで描く)
var _view: TextureRect       # その世界を拡大して出す所
var _docked := false         # 部屋の画面(題字をよけている)
var _beat_clock := 0.0       # 環境音を鳴らさないとき(AMB_DB が聞こえない大きさ)の拍の時計
var _frame := 0              # 3D の世界を何フレームかに 1 回だけ描く(WORLD_EVERY)
var _post: SubViewport       # 仕上げ(title_world.gdshader)を世界と同じドットの大きさで描く所(1 ドットの中は同じ色なので、画面の大きさで描くのと同じ絵・描く数は 1 / k²)

## あれば返し、なければ作って /root に置く(Loading 画面が呼ぶ)
static func ensure(tree: SceneTree) -> Node:
	var n := tree.root.get_node_or_null(NODE_NAME)
	if n: return n
	n = load("res://boot/ambience.gd").new()
	n.name = NODE_NAME
	tree.root.add_child.call_deferred(n)
	return n

func _init() -> void:
	layer = -10              # 場面の UI のうしろ
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bg = ColorRect.new(); _bg.color = Color.BLACK
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT); _bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	if Cfg.BG_MODE == "world":
		_bg.visible = false      # 世界の絵が画面を全部おおう(黒は仕上げの fade が出す)。下にもう 1 枚 画面の大きさで描かない
		_init_world()
	else:
		_init_pictures()
	if ResourceLoader.exists(AMB) and AMB_DB > -79.0:    # 聞こえない大きさなら鳴らさない(スレッドなしのブラウザ版は 毎フレーム 音をほどく。拍は _beat_clock で数える)
		var st = load(AMB)
		if st is AudioStreamOggVorbis: st.loop = true
		_amb = AudioStreamPlayer.new(); _amb.stream = st; _amb.volume_db = -60.0
		add_child(_amb)

## 3D の世界(HAKO の物だけ・空は色だけ)。窓の大きさ(上限 RENDER_MAX_H)で描いて、なめらかに出す
func _init_world() -> void:
	const WC := preload("res://boot/title_world_config.gd")
	_world = load("res://boot/title_world.gd").new()
	add_child(_world)
	_view = TextureRect.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT); _view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_view)
	_mat = ShaderMaterial.new(); _mat.shader = load("res://boot/title_world.gdshader")
	_mat.set_shader_parameter("fade", 0.0)
	for c in [["sky_top", WC.SKY_TOP], ["sky_mid", WC.SKY_MID], ["sky_low", WC.SKY_LOW], ["halo_color", WC.HALO_COLOR]]:
		_mat.set_shader_parameter(c[0], Vector3(c[1].r, c[1].g, c[1].b))
	for c in [["horizon_y", WC.SKY_HORIZON_Y], ["saturation", WC.SATURATION],
			["vignette", WC.VIGNETTE], ["sat_near", WC.SAT_NEAR], ["color_r", WC.COLOR_R], ["color_soft", WC.COLOR_SOFT],
			["wave_sec", WC.WAVE_SEC], ["wave_speed", WC.WAVE_SPEED], ["wave_w", WC.WAVE_W], ["wave_k", WC.WAVE_K], ["title_box", WC.TITLE_BOX], ["center_dark", WC.CENTER_DARK], ["halo_size", WC.HALO_SIZE], ["halo_strength", WC.HALO_STRENGTH],
			["exposure", WC.EXPOSURE], ["gamma", WC.GAMMA], ["mud", Vector3(WC.MUD.r, WC.MUD.g, WC.MUD.b)], ["near_gain", WC.NEAR_GAIN], ["title_dim_size", WC.TITLE_DIM_SIZE]]:
		_mat.set_shader_parameter(c[0], c[1])
	_post = SubViewport.new(); _post.disable_3d = true
	_post.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_post.size = _world.size
	var r := TextureRect.new(); r.texture = _world.get_texture(); r.material = _mat
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_post.add_child(r)
	add_child(_post)

## 絵(BG_FILES)を計算でゆらす背景(テンプレートのもとの形)
func _init_pictures() -> void:
	_mat = ShaderMaterial.new(); _mat.shader = load("res://boot/loading_bg.gdshader")
	_mat.set_shader_parameter("fade", 0.0)
	_mat.set_shader_parameter("strength", Cfg.BG_STRENGTH)
	_mat.set_shader_parameter("beat_len", Cfg.BEAT_LEN)
	_mat.set_shader_parameter("dark", Cfg.BG_DARK)
	for c in [["c_pulse", Cfg.BG_PULSE_COLOR], ["c_fog", Cfg.BG_FOG_COLOR], ["c_shine", Cfg.BG_SHINE_COLOR],
			["c_notex_base", Cfg.BG_NOTEX_BASE], ["c_notex_vein", Cfg.BG_NOTEX_VEIN], ["c_notex_haze", Cfg.BG_NOTEX_HAZE]]:
		_mat.set_shader_parameter(c[0], Vector3(c[1].r, c[1].g, c[1].b))
	_bg.material = _mat
	for n in BG_FILES:
		if ResourceLoader.exists(BG_DIR + n): _tex.append(load(BG_DIR + n))
	if not _tex.is_empty():
		_bg_i = randi() % _tex.size()
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--loading-bg="): _bg_i = clampi(int(a.substr(13)) - 1, 0, _tex.size() - 1)   # 撮る用:何枚目から始めるか
		_mat.set_shader_parameter("has_tex", 1.0)
		_set_pair()

func _ready() -> void:
	if _world: _view.texture = _post.get_texture()
	get_viewport().size_changed.connect(_fit)
	_fit()
	if _play_on_ready and _amb and not _amb.playing: _amb.play()   # 場面に入る前に fade_in されたとき(Loading のはじめ)
	for a in OS.get_cmdline_user_args():
		if a == "--frametimes": _ft = true

func is_on() -> bool:
	return visible and _fade > 0.0

## 出す(Loading に入ったとき・タイトルにもどったとき)
func fade_in(sec: float = 0.8) -> void:
	visible = true
	if _world: _world.set_running(true); _post.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _amb:
		_amb.stream_paused = false
		# Loading はこの部品を作った直後(まだ場面の外)に呼ぶので、そのときは入ってから鳴らす。
		# 前はここで play して「場面の外では鳴らせない」で失敗し、Loading の間ずっと音が出ていなかった(作者 2026-12-04)
		if is_inside_tree():
			if not _amb.playing: _amb.play()
		else: _play_on_ready = true
	_go(1.0, sec)

## 消す(ゲームに入るとき)。消えたら音を止めておく
func fade_out(sec: float = 0.5) -> void:
	_go(0.0, sec)
	_tw.tween_callback(_sleep)

## すぐ消す(ゲームの場面が始まったときの念のため)
func stop_now() -> void:
	if _tw: _tw.kill()
	_set_fade(0.0); _sleep()

## 大きな波紋を 1 つ起こす(uv = 画面の場所 0〜1)。タイトルが浮かび上がるときに本体が呼ぶ(作者 2026-12-03「タイトルが波紋とともに浮かび上がって」)
func big_ripple(uv: Vector2 = Vector2(0.5, 0.4)) -> void:
	_big_age = 0.0
	_mat.set_shader_parameter("big_c", uv)
	if _world: _world.reveal_title(uv)       # 3D の題字(HAKO)があれば、ここで立ち上がって色がもどる
	if _world and _world.has_title():         # 題名の場所(よける・もどすのに使う)。まわりの色と明るさ(TITLE_GLOW)は 作者 2026-12-15「ロゴのうしろの光はいらない」で 0
		const WC := preload("res://boot/title_world_config.gd")
		_mat.set_shader_parameter("title_c", uv)
		_mat.set_shader_parameter("title_box", WC.TITLE_BOX)
		_title_uv = uv; _title_uv_set = true
		_mat.set_shader_parameter("title_on", 0.0)
		var tw := create_tween()
		tw.tween_interval(WC.TITLE_LIGHT_AT)
		tw.tween_method(func(v): _mat.set_shader_parameter("title_on", v), 0.0, WC.TITLE_GLOW, WC.TITLE_ON_SEC).set_trans(Tween.TRANS_SINE)

## 題字を 小さく 上へ よける(部屋の画面など)/もどす。色の楕円も いっしょに 動く。本体から 名前で call する
func title_dock(on: bool, sec: float = 0.6) -> void:
	const WC := preload("res://boot/title_world_config.gd")
	if _world == null or not _world.has_title(): return
	if not _title_uv_set: return
	_docked = on
	var to: Vector2 = WC.TITLE_DOCK_UV if on else _title_uv
	var k: float = WC.TITLE_DOCK_SCALE if on else 1.0
	_world.dock_title(on, to, WC.TITLE_DOCK_SCALE, sec)
	var from: Vector2 = _mat.get_shader_parameter("title_c")
	var from_box: Vector2 = _mat.get_shader_parameter("title_box")
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v): _mat.set_shader_parameter("title_c", v), from, to, sec).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(v): _mat.set_shader_parameter("title_box", v), from_box, WC.TITLE_BOX * k, sec).set_trans(Tween.TRANS_SINE)

## タイトルの字とボタンの うしろを うすく暗くする(まん中が濃く外へうすい)。前は本体が画面の大きさの幕(quit_veil)を 1 枚 重ねていた。
## 仕上げ(ドットの大きさで描く)の中でかけて、画面の大きさで描く物を 1 枚へらす。v = 0〜1(1 = TITLE_DIM の濃さ)。本体から 名前で call する
func set_title_dim(v: float) -> void:
	if _world == null: return
	const WC := preload("res://boot/title_world_config.gd")
	_mat.set_shader_parameter("title_dim", WC.TITLE_DIM * clampf(v, 0.0, 1.0))

## 題字の ふだんの 場所を変える(画面の向きが変わったときに本体が呼ぶ。uv = 画面の 0〜1)
func title_home(uv: Vector2) -> void:
	if _world == null or not _title_uv_set: return
	_title_uv = uv
	_world.set_title_home(uv)
	if _world._dock.is_empty(): _mat.set_shader_parameter("title_c", uv)

## 題名を 3D の世界の字(HAKO の題字)で出すか。出すなら本体は 2D の題名を見えなくする(場所と波紋はそのまま)
func has_world_title() -> bool:
	return _world != null and _world.has_title()

func _go(to: float, sec: float) -> void:
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_method(_set_fade, _fade, to, maxf(0.01, sec)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _set_fade(v: float) -> void:
	_fade = v
	_mat.set_shader_parameter("fade", v)
	if _amb: _amb.volume_db = AMB_DB + linear_to_db(maxf(0.001, v * v))

func _sleep() -> void:
	visible = false
	if _world: _world.set_running(false); _post.render_target_update_mode = SubViewport.UPDATE_DISABLED     # ゲームの間は 3D の世界を描かない
	if _amb: _amb.stream_paused = true

func _set_pair() -> void:
	_mat.set_shader_parameter("tex_a", _tex[_bg_i])
	_mat.set_shader_parameter("tex_b", _tex[(_bg_i + 1) % _tex.size()])
	_mat.set_shader_parameter("mix_ab", 0.0)

## 3D の世界を何フレームに 1 回 描くか(カメラはゆっくりなので、ドットの絵では 毎フレームと見分けがつかない)。部屋の幕の下では もっと まれに
func _world_every() -> int:
	const WC := preload("res://boot/title_world_config.gd")
	return WC.WORLD_EVERY_DOCKED if _docked else WC.WORLD_EVERY

## 絵を画面いっぱいに切りぬく(窓の形が絵とちがっても、のびない)
func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	var va := s.x / maxf(1.0, s.y)
	_mat.set_shader_parameter("aspect", va)
	if _world: _world.fit(va, get_window().size.y); _post.size = _world.size
	if _tex.is_empty(): return
	var ta := float(_tex[0].get_width()) / maxf(1.0, float(_tex[0].get_height()))
	# 0.94:ゆがみと息づかいで端の外を読まないよう、少しだけ寄る
	_mat.set_shader_parameter("cover", (Vector2(va / ta, 1.0) if va < ta else Vector2(1.0, ta / va)) * 0.94)

func _process(dt: float) -> void:
	if _ft:
		_ft_t += dt
		print("[FT] %.2f %.0fms %s amb=%s pos=%.2f vol=%.1f" % [_ft_t, dt * 1000.0, get_tree().current_scene.name if get_tree().current_scene else "-",
			str(_amb.playing) if _amb else "-", _amb.get_playback_position() if _amb else 0.0, _amb.volume_db if _amb else 0.0])
	if not visible: return
	if _world and _post.size != _world.size: _post.size = _world.size     # 3D の世界が 動的解像度で大きさを変えたとき
	if _big_age >= 0.0:
		_big_age += dt
		_mat.set_shader_parameter("big_age", _big_age)
		if _big_age > 12.0: _big_age = -1.0; _mat.set_shader_parameter("big_age", -1.0)
	# 画面の脈と息づかいを、音の心臓の音に合わせる(音の再生位置を shader に渡す)
	var pos := -1.0
	if _amb and _amb.playing and not _amb.stream_paused:
		pos = _amb.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	elif _amb == null:
		_beat_clock += dt; pos = _beat_clock
	if pos >= 0.0:
		_mat.set_shader_parameter("beat_t", maxf(0.0, pos))
		if _world:          # 世界のときは、拍ごとにランタンが少しだけ明るくなる
			var p := exp(-fposmod(maxf(0.0, pos), Cfg.BEAT_LEN) * 3.0)
			_world.pulse(p); _mat.set_shader_parameter("pulse", p)
	if _world:
		_mat.set_shader_parameter("halo_uv", _world.lantern_uv())
		_frame += 1
		_world.draw_now(_frame % maxi(1, _world_every()) == 0)
	if _tex.size() < 2: return
	_bg_t += dt
	_mat.set_shader_parameter("mix_ab", smoothstep(BG_HOLD, BG_HOLD + BG_MIX, _bg_t))
	if _bg_t >= BG_HOLD + BG_MIX:
		_bg_t = 0.0
		_bg_i = (_bg_i + 1) % _tex.size()
		_set_pair()

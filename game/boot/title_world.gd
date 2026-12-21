extends SubViewport
## Loading からタイトルまでの「小さな 3D の夕暮れの世界」(作者 2026-12-14「背景は画像などは使わず、様々なオブジェクトだけで世界観を」)。
## HAKO の GLB だけを並べ、640 × 360 ドット(横は画面の形で広げる)に描く。拡大と 256 色に寄せる仕上げは boot/title_world.gdshader。
## 置き方の数字は boot/title_world_config.gd だけ。boot/ambience.gd が作って持つ(BG_MODE = "world" のとき)。
## **入口(boot/)の部品**:本体(scripts/ の class)を使わない。

const W := preload("res://boot/title_world_config.gd")
const OBJ_SHADER := preload("res://boot/title_world_obj.gdshader")
const DynRes := preload("res://boot/dyn_res.gd")

var _cam: Camera3D
var _lamp: OmniLight3D
var _dyn := DynRes.new(W)       # 動的解像度(間に合わない端末だけ 3D を小さく描く)
var _fit_aspect := -1.0
var _fit_real_h := 0
var _lamp_base := Vector3.ZERO
var _t := 0.0
var _mat_plain: ShaderMaterial
var _mat_glow: ShaderMaterial
var _title: Node3D             # 題字(カメラの子。1 字ずつ _letters に)
var _letters: Array = []       # [{"pivot": Node3D, "mat": ShaderMaterial, "amp": bool}](左から順)
var _title_w := 0.0            # 題字の GLB の横はば(m)
var _title_tw: Tween
var _title_home := Transform3D()   # 題字の ふだんの 置き場所(reveal_title で決まる。title_dock で もどる)
var _dock_tw: Tween
var _title_wave_t := -1.0      # 題字の色の波(色がもどりきってから。-1 = まだ)
var _title_uv := Vector2(-1, -1)   # 題字の ふだんの 場所(画面の 0〜1。-1 = まだ出ていない)
var _dock := {}                # よけているとき:{"uv", "k"}(画面の形が変わったら置き直す)
var _running := true           # 描いてよいか(ゲームの間は false)
var _ground: Array = []        # 床のマスの MultiMeshInstance3D(画面の形が変わったら しき直す)
var _ground_aspect := 0.0      # いまの床が しかれた 画面の形(横 ÷ 縦)

func _init() -> void:
	transparent_bg = true                 # 空は仕上げのシェーダーが色のグラデーションで描く(画像なし)
	own_world_3d = true
	msaa_3d = W.MSAA
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = Vector2i(W.RENDER_MAX_H * 16 / 9, W.RENDER_MAX_H)
	_mat_plain = _make_mat(0.0)
	_mat_glow = _make_mat(W.GLOW_GAIN)
	_build_env()
	_build_ground(16.0 / 9.0)
	_build_props()
	_cam = Camera3D.new(); _cam.fov = W.CAM_FOV; _cam.near = 0.1; _cam.far = 80.0
	add_child(_cam)
	_place_cam()
	_build_title()

## 画面の形に合わせて描く大きさを決める。real_h = 窓の本当の縦のドット数(スマホは 1 pt = 3 ドット)。縦は real_h(上限 RENDER_MAX_H)
func fit(aspect: float, real_h: int = 0) -> void:
	_fit_aspect = aspect; _fit_real_h = real_h
	var short_k := minf(1.0, aspect)     # 縦持ちは短い辺が横:上限も HIDPI_H も短い辺で見る(横持ちと同じドットの数)
	var top := int(round(W.RENDER_MAX_H / short_k))
	var h := mini(real_h, top) if real_h > 0 else top
	h = maxi(16, int(round(h * _dyn.k)))
	size = Vector2i(maxi(16, int(round(h * aspect))), h)
	var aa := W.MSAA_HIDPI if h * short_k > W.HIDPI_H else W.MSAA
	if msaa_3d != aa: msaa_3d = aa
	if absf(aspect - _ground_aspect) > 0.01: _build_ground(aspect)
	_place_title()     # 題字の大きさと場所は画面の形で決まる(縦で開いて横にしたとき、小さく下寄りに残っていた:作者 2026-12-15 のスマホ)

## 題字の ふだんの 場所を変える(画面の形が変わって、本体の並びが動いたとき)
func set_title_home(uv: Vector2) -> void:
	if _title_uv.x < 0.0: return
	_title_uv = uv
	_place_title()

## 題字の大きさと場所を、いまの画面の形で決め直す(動きはつけない)
func _place_title() -> void:
	if _title == null or _title_uv.x < 0.0: return
	_title_home = _title_xf(_title_uv, 1.0)
	if _dock_tw: _dock_tw.kill()
	_title.transform = _title_xf(_dock["uv"], _dock["k"]) if not _dock.is_empty() else _title_home

## 題字を画面の uv(0〜1)に、ふだんの大きさの k 倍で置くときの形
func _title_xf(uv: Vector2, k: float) -> Transform3D:
	var vis_h := 2.0 * W.TITLE_DIST * tan(deg_to_rad(W.CAM_FOV) * 0.5)
	var vis_w := vis_h * float(size.x) / maxf(1.0, float(size.y))
	var s := minf(W.TITLE_CAP_H * vis_h / 0.5, W.TITLE_MAX_W * vis_w / maxf(0.01, _title_w)) * k
	var b := Basis.from_euler(Vector3(deg_to_rad(W.TITLE_TILT), 0, 0)).scaled(Vector3.ONE * s)
	return Transform3D(b, Vector3((uv.x - 0.5) * vis_w, (0.5 - uv.y) * vis_h - 0.25 * s, -W.TITLE_DIST))
## 描くのを止める・始める(ゲームの間は描かない)
func set_running(on: bool) -> void:
	_running = on
	if on: _dyn.settle()
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

## このフレームに描くか(ambience.gd が毎フレーム呼ぶ。WORLD_EVERY フレームに 1 回)。題字が動いている間は毎フレーム
func draw_now(on: bool) -> void:
	if not _running: return
	var busy := (_title_tw != null and _title_tw.is_running()) or (_dock_tw != null and _dock_tw.is_running())
	render_target_update_mode = SubViewport.UPDATE_ONCE if (on or busy) else SubViewport.UPDATE_DISABLED

## ランタンの火が画面のどこか(0〜1)。にじみを仕上げのシェーダーで足すため
func lantern_uv() -> Vector2:
	if _lamp == null or _cam == null or _cam.is_position_behind(_lamp.position): return Vector2(-1, -1)
	return _cam.unproject_position(_lamp.position) / Vector2(size)

## 環境音の拍(0〜1 の強さ)で、ランタンを少しだけ明るくする
func pulse(p: float) -> void:
	if _lamp: _lamp.light_energy = W.LANTERN_ENERGY * (1.0 + W.LANTERN_PULSE * p)

## 題字があるか(あれば本体は 2D の題名を出さない)
func has_title() -> bool:
	return not _letters.is_empty()

## 題字を 2D の題名の場所(uv = 画面の 0〜1)に出して、立ち上がり → & に灯 → 色がもどる、を 1 回
func reveal_title(uv: Vector2) -> void:
	if _letters.is_empty(): return
	_title_uv = uv; _dock = {}
	_title_home = _title_xf(uv, 1.0)
	_title.transform = _title_home
	_title.visible = true
	if _title_tw: _title_tw.kill()
	_title_wave_t = -1.0
	_title_tw = create_tween().set_parallel(true)
	var amp_i := 0
	for i in _letters.size():
		if _letters[i]["amp"]: amp_i = i
	for i in _letters.size():
		var L: Dictionary = _letters[i]
		var pv: Node3D = L["pivot"]; var m: ShaderMaterial = L["mat"]
		var y0: float = L["y"]
		pv.scale = Vector3.ONE * 0.001; pv.position.y = y0 - W.TITLE_POP_DROP
		m.set_shader_parameter("sat", 0.0); m.set_shader_parameter("emit", 0.0)
		var t0: float = W.TITLE_POP_DELAY + W.TITLE_POP_GAP * i
		_title_tw.tween_property(pv, "scale", Vector3.ONE, W.TITLE_POP_SEC).set_delay(t0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_title_tw.tween_property(pv, "position:y", y0, W.TITLE_POP_SEC).set_delay(t0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		var t1: float = W.TITLE_LIGHT_AT + W.TITLE_COLOR_GAP * absi(i - amp_i)
		_title_tw.tween_method(func(v): m.set_shader_parameter("sat", v), 0.0, 1.0, W.TITLE_COLOR_SEC).set_delay(t1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if L["amp"]:
			_title_tw.tween_method(func(v): m.set_shader_parameter("emit", v), 0.0, W.TITLE_AMP_GLOW, W.TITLE_LIGHT_SEC).set_delay(W.TITLE_LIGHT_AT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var done_at: float = W.TITLE_LIGHT_AT + W.TITLE_COLOR_GAP * maxi(amp_i, _letters.size() - 1 - amp_i) + W.TITLE_COLOR_SEC
	_title_tw.tween_callback(func(): _title_wave_t = 0.0).set_delay(done_at)

## 題字を 小さく 上へ よける(部屋の画面など、まん中に UI が出るとき)。on = false で もとの場所へ。uv = よけた先の 題字の まん中
func dock_title(on: bool, uv: Vector2, scale_k: float, sec: float) -> void:
	if _title == null or not _title.visible: return
	_dock = {"uv": uv, "k": scale_k} if on else {}
	var to := _title_xf(uv, scale_k) if on else _title_home
	if _dock_tw: _dock_tw.kill()
	_dock_tw = create_tween()
	_dock_tw.tween_property(_title, "transform", to, maxf(0.01, sec)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## 題字の色の波:左から右へ ゆっくり あざやかさが 下がって もどる(cos なので なめらか・点滅なし)。& は ずっと 色のまま
func _title_wave(dt: float) -> void:
	_title_wave_t += dt
	var n := _letters.size()
	for i in n:
		var L: Dictionary = _letters[i]
		if L["amp"]: continue
		var ph := _title_wave_t / W.TITLE_WAVE_SEC - float(i) / float(n)
		var k := 0.5 + 0.5 * cos(TAU * ph)             # 1 = 色・0 = 谷
		(L["mat"] as ShaderMaterial).set_shader_parameter("sat", lerpf(W.TITLE_WAVE_LOW, 1.0, k))

## 題字:GLB の 1 字 = 1 つの形。字ごとに 足もとのまん中を 軸にして、動きと色を別々にできるようにする
func _build_title() -> void:
	if W.TITLE_KEY == "": return
	var path := W.MODEL_DIR + W.TITLE_KEY + ".glb"
	if not ResourceLoader.exists(path): return
	var root: Node = (load(path) as PackedScene).instantiate()
	var found := []
	for mi in _meshes(root, Transform3D()):
		var ab: AABB = mi[1] * (mi[0] as Mesh).get_aabb()
		found.append([mi[0], mi[1], ab])
	root.free()
	if found.is_empty(): return
	found.sort_custom(func(a, b): return a[2].position.x < b[2].position.x)
	_title = Node3D.new()
	_title.rotation_degrees.x = W.TITLE_TILT      # (置くときは _title_xf が向きも決める)
	_title.visible = false
	_cam.add_child(_title)
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.albedo_color = W.TITLE_SHADOW_COLOR
	shadow_mat.disable_fog = true
	var x0: float = found[0][2].position.x
	var x1: float = found[-1][2].end.x
	_title_w = x1 - x0
	for f in found:
		var ab: AABB = f[2]
		var base := Vector3(ab.get_center().x, 0.0, 0.0)
		var pv := Node3D.new(); pv.position = base
		_title.add_child(pv)
		var inst := MeshInstance3D.new(); inst.mesh = f[0]
		inst.transform = Transform3D(Basis(), -base) * f[1]
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := _make_mat(0.0)
		m.set_shader_parameter("grey_k", W.TITLE_GREY)
		m.set_shader_parameter("self_light", W.TITLE_SELF_LIGHT)
		m.set_shader_parameter("sat_boost", lerpf(1.0, W.SAT_NEAR / maxf(0.05, W.SATURATION), 1.0 - W.TITLE_GLOW))
		inst.material_override = m
		pv.add_child(inst)
		var sh := MeshInstance3D.new(); sh.mesh = f[0]       # 影:同じ字を 右下の奥に 暗い色で(光を受けない)
		sh.transform = Transform3D(Basis(), W.TITLE_SHADOW) * inst.transform
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sh.material_override = shadow_mat
		pv.add_child(sh)
		var amp := String((f[0] as Mesh).resource_name).contains("amp")
		_letters.append({"pivot": pv, "mat": m, "amp": amp, "y": 0.0})
	# 横のまん中を 0 に
	for L in _letters: (L["pivot"] as Node3D).position.x -= (x0 + x1) * 0.5

func _process(dt: float) -> void:
	if not _running: return
	_t += dt
	if _fit_aspect > 0.0 and _dyn.step(dt): fit(_fit_aspect, _fit_real_h)    # ambience.gd が仕上げの大きさを合わせる
	if _title_wave_t >= 0.0: _title_wave(dt)
	if render_target_update_mode != SubViewport.UPDATE_DISABLED: _place_cam()   # 描かないフレームはカメラも動かさない(ランタンのにじみの場所が絵とずれない)

func _place_cam() -> void:
	var k := sin(_t * TAU / W.CAM_PAN_SEC)
	var pos := W.CAM_POS + Vector3(W.CAM_PAN_X * k, 0, 0)
	_cam.transform = Transform3D(Basis(), pos).looking_at(W.CAM_LOOK + Vector3(W.CAM_PAN_X * W.CAM_LOOK_PAN * k, 0, 0), Vector3.UP)

func _make_mat(glow: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = OBJ_SHADER
	m.set_shader_parameter("glow_gain", glow)
	m.set_shader_parameter("bands", W.SHADE_BANDS)
	return m

func _build_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = W.AMBIENT
	env.ambient_light_energy = W.AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true                     # 霧は環境の設定(遠い物が地平の色にとける)
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = W.FOG_COLOR
	env.fog_density = W.FOG_DENSITY
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new(); we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = W.SUN_COLOR; sun.light_energy = W.SUN_ENERGY
	sun.rotation_degrees = W.SUN_ROT; sun.shadow_enabled = false
	add_child(sun)

## 地面:紙と青の盤のマスを交互に。カメラに映りうるマスだけ しく(aspect = 画面の横 ÷ 縦)。
## MultiMesh は 1 まとめで描くので、画面の外のマスも 頂点の計算は走る → 左右の外(奥ほど広がる三角の外)を はじめから置かない。絵は変わらない
func _build_ground(aspect: float) -> void:
	for n in _ground: n.queue_free()
	_ground.clear()
	_ground_aspect = aspect
	var paper: Array[Transform3D] = []
	var blue: Array[Transform3D] = []
	var g: Dictionary = W.GROUND
	var tan_x := tan(deg_to_rad(W.CAM_FOV * 0.5)) * aspect      # 縦の画角(カメラは縦を保つ)× 画面の形 = 横の半分の傾き
	var yaw := W.CAM_PAN_X * (1.0 - W.CAM_LOOK_PAN) / (W.CAM_POS.z - W.CAM_LOOK.z)   # 左右に動くときの向きの傾き
	for ix in range(g["x0"], g["x1"] + 1):
		for iz in range(g["z0"], g["z1"] + 1):
			var dz: float = W.CAM_POS.z - float(iz) + W.CAM_POS.y         # 奥行き(見下ろしの分を足して 多めに)
			if absf(float(ix)) > W.CAM_PAN_X + dz * (tan_x + yaw) + W.GROUND_CULL_MARGIN: continue
			var t := Transform3D(Basis.IDENTITY, Vector3(ix, 0.0, iz))
			if (ix + iz) % 2 == 0: paper.append(t)
			else: blue.append(t)
	_ground.append_array(_add_many("board_paper", paper, _mat_plain))
	_ground.append_array(_add_many("board_blue", blue, _mat_plain))

## 物:同じ物はまとめて 1 回で描く(MultiMesh)。光らせる物は別にまとめる
func _build_props() -> void:
	var groups := {}
	for p in W.PROPS:
		var gk: String = p["key"] + ("|glow" if p.get("glow", false) else "")
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(p.get("rot", 0.0))).scaled(Vector3.ONE * p.get("s", 1.0)), p["pos"])
		if not groups.has(gk): groups[gk] = []
		groups[gk].append(t)
		if p.get("lamp", false) and _lamp == null:
			_lamp = OmniLight3D.new()
			_lamp.light_color = W.LANTERN_COLOR; _lamp.light_energy = W.LANTERN_ENERGY
			_lamp.omni_range = W.LANTERN_RANGE; _lamp.shadow_enabled = false
			_lamp.position = t * W.LANTERN_OFFSET
			add_child(_lamp)
	for gk in groups:
		var key: String = gk.split("|")[0]
		var ts: Array[Transform3D] = []
		ts.assign(groups[gk])
		_add_many(key, ts, _mat_glow if gk.ends_with("|glow") else _mat_plain)

## GLB の中の形を全部、置き場所の数だけ並べる
func _add_many(key: String, ts: Array[Transform3D], mat: Material) -> Array:
	var made := []
	if ts.is_empty(): return made
	var path := W.MODEL_DIR + key + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("title_world: 無い物 " + path); return made
	var root: Node = (load(path) as PackedScene).instantiate()
	for mi in _meshes(root, Transform3D()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi[0]
		mm.instance_count = ts.size()
		for i in ts.size(): mm.set_instance_transform(i, ts[i] * mi[1])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm; inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst); made.append(inst)
	root.free()
	return made

func _meshes(n: Node, xf: Transform3D) -> Array:
	var out := []
	var t := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and n.mesh: out.append([n.mesh, t])
	for c in n.get_children(): out.append_array(_meshes(c, t))
	return out

extends SubViewport
## Loading からタイトルまでの「小さな 3D の夕暮れの世界」(作者 2026-12-14「背景は画像などは使わず、様々なオブジェクトだけで世界観を」)。
## HAKO の GLB だけを並べ、640 × 360 ドット(横は画面の形で広げる)に描く。拡大と 256 色に寄せる仕上げは boot/title_world.gdshader。
## 置き方の数字は boot/title_world_config.gd だけ。boot/ambience.gd が作って持つ(BG_MODE = "world" のとき)。
## **入口(boot/)の部品**:本体(scripts/ の class)を使わない。

const W := preload("res://boot/title_world_config.gd")
const OBJ_SHADER := preload("res://boot/title_world_obj.gdshader")

var _cam: Camera3D
var _lamp: OmniLight3D
var _lamp_base := Vector3.ZERO
var _t := 0.0
var _mat_plain: ShaderMaterial
var _mat_glow: ShaderMaterial

func _init() -> void:
	transparent_bg = true                 # 空は仕上げのシェーダーが色のグラデーションで描く(画像なし)
	own_world_3d = true
	msaa_3d = Viewport.MSAA_DISABLED
	scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = Vector2i(W.PIX_H * 16 / 9, W.PIX_H)
	_mat_plain = _make_mat(0.0)
	_mat_glow = _make_mat(W.GLOW_GAIN)
	_build_env()
	_build_ground()
	_build_props()
	_cam = Camera3D.new(); _cam.fov = W.CAM_FOV; _cam.near = 0.1; _cam.far = 80.0
	add_child(_cam)
	_place_cam()

## 画面の形に合わせてドットの数を決める(縦は PIX_H で固定、横だけ広げる)
func fit(aspect: float) -> void:
	size = Vector2i(maxi(16, int(round(W.PIX_H * aspect))), W.PIX_H)

## 描くのを止める・始める(ゲームの間は描かない)
func set_running(on: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

## ランタンの火が画面のどこか(0〜1)。にじみを仕上げのシェーダーで足すため
func lantern_uv() -> Vector2:
	if _lamp == null or _cam == null or _cam.is_position_behind(_lamp.position): return Vector2(-1, -1)
	return _cam.unproject_position(_lamp.position) / Vector2(size)

## 環境音の拍(0〜1 の強さ)で、ランタンを少しだけ明るくする
func pulse(p: float) -> void:
	if _lamp: _lamp.light_energy = W.LANTERN_ENERGY * (1.0 + W.LANTERN_PULSE * p)

func _process(dt: float) -> void:
	if render_target_update_mode == SubViewport.UPDATE_DISABLED: return
	_t += dt
	_place_cam()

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

## 地面:紙と青の盤のマスを交互に(手前は 1 倍・奥は大きく)
func _build_ground() -> void:
	var paper: Array[Transform3D] = []
	var blue: Array[Transform3D] = []
	for g in [W.GROUND_NEAR, W.GROUND_FAR]:
		var s: float = g["scale"]
		for ix in range(g["x0"], g["x1"] + 1):
			for iz in range(g["z0"], g["z1"] + 1):
				var t := Transform3D(Basis.from_scale(Vector3(s, 1.0, s)), Vector3(ix * s, 0.0, iz * s))
				if g == W.GROUND_FAR and absf(iz * s) * 1.0 < absf(W.GROUND_NEAR["z0"]) + s * 0.5: continue  # 手前のマスと重ねない
				if (ix + iz) % 2 == 0: paper.append(t)
				else: blue.append(t)
	_add_many("board_paper", paper, _mat_plain)
	_add_many("board_blue", blue, _mat_plain)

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
func _add_many(key: String, ts: Array[Transform3D], mat: Material) -> void:
	if ts.is_empty(): return
	var path := W.MODEL_DIR + key + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("title_world: 無い物 " + path); return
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
		add_child(inst)
	root.free()

func _meshes(n: Node, xf: Transform3D) -> Array:
	var out := []
	var t := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and n.mesh: out.append([n.mesh, t])
	for c in n.get_children(): out.append_array(_meshes(c, t))
	return out

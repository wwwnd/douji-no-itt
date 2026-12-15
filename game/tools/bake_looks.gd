# 人形の見た目 4 種 × 2 人の 小さな絵(部屋の画面の「見た目を選ぶ」板)を作る:HAKO の GLB を 正面から少し上から撮って PNG にする。
#   xvfb-run -a godot --path game --rendering-driver opengl3 res://tools/bake_looks.tscn
# 撮る物は scripts/battle/board_config.gd の DOLL_LOOKS(GLB = assets/3d/<key>.glb)→ assets/ui/looks/<key>.png。
# GLB を足した・作り直したら、これを回して → godot --headless --path game --import。
extends Node

const C := preload("res://scripts/battle/board_config.gd")
const PX := Vector2i(192, 240)     # 絵の大きさ(ドット。板は 60 × 75 pt ほど・スマホは 1 pt = 3 ドット)
const OUT := "res://assets/ui/looks"
const OBJ_SHADER := preload("res://shaders/board_obj.gdshader")

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for doll in C.DOLL_LOOKS:
		for key in C.DOLL_LOOKS[doll]:
			await _bake(key, doll == "tomoshi")
	print("bake_looks: OK")
	get_tree().quit()

func _bake(key: String, glow: bool) -> void:
	var vp := SubViewport.new()
	vp.size = PX; vp.transparent_bg = true; vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	# 盤と同じ光と色の付け方(board_build.gd の _build_env・_actor。霧はなし)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = C.AMBIENT; env.ambient_light_energy = C.AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = C.SUN_COLOR; sun.light_energy = C.SUN_ENERGY; sun.rotation_degrees = C.SUN_ROT
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = C.FILL_COLOR; fill.light_energy = C.FILL_ENERGY; fill.rotation_degrees = C.FILL_ROT
	vp.add_child(fill)
	var root: Node3D = (load("res://assets/3d/%s.glb" % key) as PackedScene).instantiate()
	vp.add_child(root)
	var m := ShaderMaterial.new(); m.shader = OBJ_SHADER
	m.set_shader_parameter("glow_gain", C.GLOW_GAIN if glow else 0.0)
	m.set_shader_parameter("bands", C.SHADE_BANDS)
	m.set_shader_parameter("tint", Color.WHITE)
	m.set_shader_parameter("rim_color", C.RIM_DOLL * C.RIM_GAIN)
	m.set_shader_parameter("rim_power", C.RIM_POWER)
	m.set_shader_parameter("lift", C.ACTOR_LIFT)
	_set_mat(root, m)
	var box := _aabb(root, Transform3D.IDENTITY)
	var mid := box.get_center()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = maxf(box.size.y, box.size.x * float(PX.y) / PX.x) * 1.08
	var dist := box.size.length() * 2.0 + 1.0
	cam.position = mid + Vector3(0, dist * 0.18, dist)    # 正面から 少し上から
	cam.near = 0.01; cam.far = dist * 4.0
	vp.add_child(cam)
	cam.look_at(mid, Vector3.UP)
	for i in 4: await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT, key]))
	vp.queue_free()

func _set_mat(n: Node, m: Material) -> void:
	if n is MeshInstance3D: (n as MeshInstance3D).material_override = m
	for c in n.get_children(): _set_mat(c, m)

func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var t := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out = t * (n as MeshInstance3D).mesh.get_aabb(); first = false
	for c in n.get_children():
		var b := _aabb(c, t)
		if b.size == Vector3.ZERO: continue
		out = b if first else out.merge(b); first = false
	return out

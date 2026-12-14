# UI の素材を作る:HAKO の板(assets/3d/ui_*.glb)を 正面から 撮って、状態ごとの PNG(assets/ui/<名前>_<状態>.png)にする。
#   xvfb-run -a godot --path game --rendering-driver opengl3 res://tools/bake_ui.tscn
# 撮る大きさ・状態の色はこのファイルだけ(ゲームは UiSkin が PNG を 9 分割で使う。ふちの はばは ui_skin.gd の MARGIN)
extends Node

const ITEMS := [   # key・絵の大きさ(ドット)・板の大きさ(m)
	{"key": "ui_plate", "px": Vector2i(176, 88), "size": Vector2(1.0, 0.5)},
	{"key": "ui_plate_main", "px": Vector2i(176, 88), "size": Vector2(1.0, 0.5), "gain": {"hover": 1.06, "selected": 0.86}},
	{"key": "ui_panel", "px": Vector2i(256, 256), "size": Vector2(1.0, 1.0)},
	{"key": "ui_card", "px": Vector2i(126, 180), "size": Vector2(0.7, 1.0)},
]
const SCALE := 3      # 3 倍の細かさで撮る(スマホの画面は 1 pt = 3 ドット。ゲームでは UiSkin.SCALE で もとの大きさとして使う)
const STATES := {   # 状態 → 色(tint・gain・あざやかさ・縫い目の色)
	"normal": {"tint": Color(1, 1, 1), "gain": 1.0, "sat": 1.0, "stitch": Color(-1, -1, -1)},
	"hover": {"tint": Color(1.08, 1.05, 1.0), "gain": 1.3, "sat": 1.0, "stitch": Color(0.95, 0.88, 0.7)},
	"pressed": {"tint": Color(0.85, 0.85, 0.9), "gain": 0.72, "sat": 1.0, "stitch": Color(0.95, 0.88, 0.7)},
	"selected": {"tint": Color(1.25, 1.0, 0.8), "gain": 1.1, "sat": 1.0, "stitch": Color(1.0, 0.74, 0.4)},
	"disabled": {"tint": Color(0.8, 0.8, 0.85), "gain": 0.62, "sat": 0.25, "stitch": Color(0.4, 0.39, 0.42)},
}
const SHADER := preload("res://tools/ui_bake.gdshader")

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui"))
	for it in ITEMS:
		for st in STATES:
			await _bake(it, st, STATES[st])
	print("bake_ui: OK")
	get_tree().quit()

func _bake(it: Dictionary, st: String, s: Dictionary) -> void:
	var vp := SubViewport.new()
	vp.size = it["px"] * SCALE; vp.transparent_bg = true; vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.75); env.ambient_light_energy = 1.3
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var sun := DirectionalLight3D.new()       # 左上の 前から(ランタンの 暖かい 光)
	sun.light_color = Color(1.0, 0.9, 0.78); sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-35, -30, 0)
	vp.add_child(sun)
	var sz: Vector2 = it["size"]
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = sz.y; cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.position = Vector3(0, sz.y / 2, 3); cam.near = 0.1; cam.far = 10
	vp.add_child(cam)
	var m := ShaderMaterial.new(); m.shader = SHADER
	var t: Color = s["tint"]; var sc: Color = s["stitch"]
	m.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
	m.set_shader_parameter("sat", s["sat"])
	m.set_shader_parameter("gain", it.get("gain", {}).get(st, s["gain"]))   # 決定の板は 乗った・選ばれたを おさえる(字の差 4.5:1)
	m.set_shader_parameter("stitch", Vector3(sc.r, sc.g, sc.b))
	var root: Node3D = (load("res://assets/3d/%s.glb" % it["key"]) as PackedScene).instantiate()
	vp.add_child(root)
	if st == "pressed": root.position.y = -sz.y * 0.012     # 押した:少し 下へ
	_set_mat(root, m)
	for i in 3: await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://assets/ui/%s_%s.png" % [it["key"], st]))
	vp.queue_free()

func _set_mat(n: Node, m: Material) -> void:
	if n is MeshInstance3D: (n as MeshInstance3D).material_override = m
	for c in n.get_children(): _set_mat(c, m)

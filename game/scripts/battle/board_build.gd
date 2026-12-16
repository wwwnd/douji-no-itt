# 盤を作る:景色・地面・マス・歯車のマス・人形と敵の形(HAKO の GLB)・ランタン・舞う光。bv = 盤(BoardView)。GLB の名前の対応は board_config.gd の ENEMY_KEYS
extends RefCounted

const C := preload("res://scripts/battle/board_config.gd")
const Data := preload("res://rules/data/battle_data.gd")
const OBJ_SHADER := preload("res://shaders/board_obj.gdshader")
const MARK_SHADER := preload("res://shaders/tile_mark.gdshader")
const SOFT_SHADER := preload("res://shaders/board_soft.gdshader")
const EDGE_SHADER := preload("res://shaders/board_edge.gdshader")
const GROUND_SHADER := preload("res://shaders/board_ground.gdshader")

# ---- 作る ----
static func _tile_mat(bv: BoardView, tint: Color, flat: Array = []) -> ShaderMaterial:
	var m := _obj_mat(bv, 0.0)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("sat", C.TILE_SAT)
	if flat.size() == 2:      # 面ごとに 1 色(上の面・ふち)
		m.set_shader_parameter("flat_shade", 1.0)
		m.set_shader_parameter("flat_top", flat[0]); m.set_shader_parameter("flat_side", flat[1])
	return m

static func _obj_mat(bv: BoardView, glow: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = OBJ_SHADER
	m.set_shader_parameter("glow_gain", glow)
	m.set_shader_parameter("bands", C.SHADE_BANDS)
	m.set_shader_parameter("tint", Color.WHITE)
	return m

static func _build_env(bv: BoardView) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = C.AMBIENT
	env.ambient_light_energy = C.AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = C.FOG_COLOR
	env.fog_density = C.FOG_DENSITY
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new(); we.environment = env
	bv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = C.SUN_COLOR; sun.light_energy = C.SUN_ENERGY
	sun.rotation_degrees = C.SUN_ROT; sun.shadow_enabled = false
	bv.add_child(sun)
	var fill := DirectionalLight3D.new()      # 前からのうすい月の光(顔が読めるように)
	fill.light_color = C.FILL_COLOR; fill.light_energy = C.FILL_ENERGY
	fill.rotation_degrees = C.FILL_ROT; fill.shadow_enabled = false
	bv.add_child(fill)

static func _build_board(bv: BoardView) -> void:
	var quad := PlaneMesh.new(); quad.size = Vector2(C.MARK_SIZE, C.MARK_SIZE)
	for y in Data.BOARD_H:
		for x in Data.BOARD_W:
			var t := Vector2i(x, y)
			var paper := (x + y) % 2 == 0
			var tile := _model(bv, "board_paper" if paper else "board_blue", false)
			_set_mat(bv, tile, bv._mat_tile_paper if paper else bv._mat_tile_blue)
			tile.position = bv.tile_world(t) - Vector3(0, C.TILE_TOP, 0)
			tile.set_meta("base", tile.position)
			bv._tiles.append(tile)
			var mi := MeshInstance3D.new(); mi.mesh = quad
			var mat := ShaderMaterial.new(); mat.shader = MARK_SHADER
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = bv.tile_world(t) + Vector3(0, 0.012, 0)
			mi.visible = false
			bv.add_child(mi)
			bv._marks[t] = mi
			tile.set_meta("mark", mi)

## 歯車のマス(2 章):cells のマスを 歯車のマスの形に入れかえる(色は 青いマスと同じ)。何回呼んでもよい
static func set_gear_tiles(bv: BoardView, cells: Array) -> void:
	for t in cells:
		var i: int = t.y * Data.BOARD_W + t.x
		if i < 0 or i >= bv._tiles.size() or bv._tiles[i].has_meta("gear"): continue
		var old: Node3D = bv._tiles[i]
		var g := _model(bv, C.GEAR_TILE, false)
		_set_mat(bv, g, bv._mat_tile_blue)
		g.position = old.position; g.set_meta("base", old.get_meta("base")); g.set_meta("mark", old.get_meta("mark")); g.set_meta("gear", true)
		old.queue_free()
		bv._tiles[i] = g

## ぜんまい将軍の ねじを巻く:せなかの 鍵を ゆっくり回す(on = false で止める)。ねじ巻き中の印の光は fx_tiles("winding", …)
static func wind_key(bv: BoardView, enemy_idx: int, on: bool) -> void:
	if enemy_idx < 0 or enemy_idx >= bv.enemies.size(): return
	var key := _find_part(bv, bv._body(bv.enemies[enemy_idx]), C.GENERAL_KEY_PART)
	if key == null: return
	var pv: Node3D = key.get_parent()
	if not key.has_meta("pivot"):       # 鍵の軸(x = 0・y = GENERAL_KEY_Y の前後の線)を 回す軸にする
		pv = Node3D.new(); pv.position = Vector3(0, C.GENERAL_KEY_Y, 0)
		key.get_parent().add_child(pv)
		key.reparent(pv, false); key.position -= Vector3(0, C.GENERAL_KEY_Y, 0)
		key.set_meta("pivot", true)
	if pv.has_meta("tw"): (pv.get_meta("tw") as Tween).kill()
	if not on: return
	var tw := bv.create_tween().set_loops()
	tw.tween_property(pv, "rotation:z", TAU, C.GENERAL_KEY_SEC).as_relative()
	pv.set_meta("tw", tw)

static func _find_part(bv: BoardView, n: Node, name: String) -> Node3D:
	if n is MeshInstance3D and n.name == name: return n
	for c in n.get_children():
		var r := _find_part(bv, c, name)
		if r: return r
	return null

static func _build_ground(bv: BoardView) -> void:
	var r: Rect2 = C.GROUND_ART_RECT
	var pm := PlaneMesh.new(); pm.size = r.size      # 地面の絵 1 枚(盤のまわりの地面ぜんぶ。マスを並べるより軽い)
	var mi := MeshInstance3D.new(); mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(r.position.x + r.size.x / 2.0, C.GROUND["y"], r.position.y + r.size.y / 2.0)
	var m := ShaderMaterial.new(); m.shader = GROUND_SHADER
	m.set_shader_parameter("tint", C.GROUND_TINT)
	mi.material_override = m
	bv.add_child(mi)
	bv._ground_mat = m
	set_chapter(bv, 1)
	for p in C.PROPS:
		var n := _model(bv, p["key"], false)
		n.position = p["pos"]; n.rotation_degrees.y = p["rot"]; n.scale = Vector3.ONE * p["s"]
		if p["key"] == "altar":     # 祭壇だけ自分の色(色がもどると金)
			bv._altar_mat = bv._mat_plain.duplicate(); _set_mat(bv, n, bv._altar_mat)

## 章の地面の絵にする(C.GROUND_ART。無い章は 1 章の絵)。何回呼んでもよい
static func set_chapter(bv: BoardView, ch: int) -> void:
	var i := clampi(ch, 1, C.GROUND_ART.size()) - 1
	if bv._ground_ch == i: return
	bv._ground_ch = i
	bv._ground_mat.set_shader_parameter("art", load(C.GROUND_ART[i]))

## 人形・敵:置き場所(この Node3D)→ 中の body(GLB・のびちぢみ・倒れる)と 足もとの影。色は 1 体ずつ(当たると明るく)
static func _actor(bv: BoardView, key: String, rim: Color, edge: Color, glow: bool, idx: int) -> Node3D:
	var root := Node3D.new()
	bv.add_child(root)
	var n := _model(bv, key, glow)
	bv.remove_child(n); root.add_child(n)
	n.scale = Vector3.ONE * C.ACTOR_SCALE
	n.rotation.x = deg_to_rad(C.ACTOR_LEAN)
	var m: ShaderMaterial = (bv._mat_glow if glow else bv._mat_plain).duplicate()
	m.set_shader_parameter("rim_color", rim * C.RIM_GAIN)
	m.set_shader_parameter("rim_power", C.RIM_POWER)
	m.set_shader_parameter("lift", C.ENEMY_LIFT if rim == C.RIM_ENEMY else C.ACTOR_LIFT)
	var e := ShaderMaterial.new(); e.shader = EDGE_SHADER
	e.set_shader_parameter("color", edge); e.set_shader_parameter("width", C.EDGE_W)
	e.set_shader_parameter("push", C.EDGE_PUSH)
	_set_mat(bv, n, m)
	_add_edges(n, e)
	root.set_meta("mat", m)
	root.set_meta("phase", idx * 1.7)
	var sh := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = C.CONTACT_SHADOW * C.ACTOR_SCALE
	sh.mesh = pm
	var sm := ShaderMaterial.new(); sm.shader = SOFT_SHADER
	sm.set_shader_parameter("color", Color(C.CONTACT_SHADOW_COLOR, C.CONTACT_SHADOW_A))
	sh.material_override = sm
	sh.position = Vector3(0, 0.02, 0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)
	return root

static func _add_lantern(bv: BoardView, d: Node3D) -> void:
	var b := bv._body(d)
	bv._lamp = OmniLight3D.new()
	bv._lamp.light_color = C.LANTERN_COLOR; bv._lamp.light_energy = C.LANTERN_ENERGY
	bv._lamp.omni_range = C.LANTERN_RANGE; bv._lamp.position = C.LANTERN_OFFSET
	b.add_child(bv._lamp)
	bv._halo = MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2.ONE * C.HALO_SIZE
	bv._halo.mesh = q
	var hm := ShaderMaterial.new(); hm.shader = SOFT_SHADER
	hm.set_shader_parameter("mode", 1)
	hm.set_shader_parameter("color", Color(C.LANTERN_COLOR, C.HALO_A))
	bv._halo.material_override = hm
	bv._halo.position = C.LANTERN_OFFSET
	bv._halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(bv._halo)

## 空気の中の ちり(古い紙の粉)。ゆっくり上へ
static func _build_motes(bv: BoardView) -> void:
	var p := CPUParticles3D.new()
	p.amount = C.MOTE_COUNT
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = C.MOTE_BOX * 0.5
	p.direction = Vector3(0.3, 1, 0); p.spread = 30.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05; p.initial_velocity_max = 0.18
	p.position = Vector3(0, C.MOTE_BOX.y * 0.5, -0.5)
	var q := QuadMesh.new(); q.size = Vector2.ONE * C.MOTE_SIZE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(C.MOTE_COLOR, 0.0)); g.set_color(1, Color(C.MOTE_COLOR, 0.0))
	g.add_point(0.2, C.MOTE_COLOR); g.add_point(0.8, C.MOTE_COLOR)
	p.color_ramp = g
	bv.add_child(p)

static func _model(bv: BoardView, key: String, glow: bool) -> Node3D:
	var path: String = C.MODEL_DIR + key + ".glb"
	var n: Node3D
	if ResourceLoader.exists(path):
		n = (load(path) as PackedScene).instantiate()
	else:
		push_warning("board_view: 無い物 " + path); n = Node3D.new()
	_set_mat(bv, n, bv._mat_glow if glow else bv._mat_plain)
	bv.add_child(n)
	return n

## 縁の殻:体の 形ごとに、法線を ならした 写し(_edge_mesh)を 子に 置く。
## HAKO の形は 面ごとに 法線が ちがう(角ばった 見た目)ので、そのまま ふくらませると 面が ばらばらに はなれて すきまや とげが 出る
static func _add_edges(n: Node, e: Material) -> void:
	for c in n.get_children(): _add_edges(c, e)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var h := MeshInstance3D.new(); h.name = "edge"
		h.mesh = _edge_mesh((n as MeshInstance3D).mesh)
		h.material_override = e; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(h)

static var _edge_cache := {}

## 同じ 場所の 点の 法線を 平均した 写し(形の 色・UV は いらない)
static func _edge_mesh(src: Mesh) -> ArrayMesh:
	if _edge_cache.has(src): return _edge_cache[src]
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var sum := {}
		for i in pos.size():
			var k := (pos[i] * 2000.0).round()
			sum[k] = sum.get(k, Vector3.ZERO) + nor[i]
		var sm := PackedVector3Array(); sm.resize(pos.size())
		for i in pos.size():
			sm[i] = (sum[(pos[i] * 2000.0).round()] as Vector3).normalized()
		var b := []; b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = pos; b[Mesh.ARRAY_NORMAL] = sm; b[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	_edge_cache[src] = out
	return out

static func _set_mat(bv: BoardView, n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _set_mat(bv, c, m)

static func _many(bv: BoardView, key: String, ts: Array[Transform3D], mat: Material) -> void:
	var path: String = C.MODEL_DIR + key + ".glb"
	if ts.is_empty() or not ResourceLoader.exists(path): return
	var root: Node = (load(path) as PackedScene).instantiate()
	for mi in _meshes(bv, root, Transform3D()):
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi[0]; mm.instance_count = ts.size()
		for i in ts.size(): mm.set_instance_transform(i, ts[i] * mi[1])
		var inst := MultiMeshInstance3D.new(); inst.multimesh = mm; inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bv.add_child(inst)
	root.free()

static func _meshes(bv: BoardView, n: Node, xf: Transform3D) -> Array:
	var out := []
	var t := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and n.mesh: out.append([n.mesh, t])
	for c in n.get_children(): out.append_array(_meshes(bv, c, t))
	return out

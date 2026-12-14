## Skill VFX Forge: plays an effect made in the tool, in real 3D (right from every side, top-down too).
## It reads the same files as the tool (the effect's .json and its parts' .json) and draws them with
## the same shaders, moved over to Godot. Put the scene at the target's feet: +x of the node is the
## direction of the attack (caster -> target), y is up.
## Shake, flash and hitstop come as signals at their moment; by default the shake (current camera)
## and the flash (whole screen) are done here.
## Works in every renderer, also Compatibility (Web, phones).
class_name VfxForgeEffect
extends Node3D

signal finished
signal shake(strength: float, length: float)   ## metres
signal flash(color: Color, strength: float, length: float)
signal hitstop(length: float)

## the effect file, e.g. res://vfx_forge/mygame/fire_1.json
@export_file("*.json") var effect_file := ""
@export var autoplay := true
@export var loop := false
@export var free_when_finished := true
@export var speed := 1.0
## fewer particles for weak phones (0.5 = half)
@export_range(0.0, 2.0) var particle_amount := 1.0
## OmniLight3D where the effect gives light (turn off to save GPU on phones)
@export var lights := true
@export var camera_shake := true
@export var screen_flash := true
## true: the whole game slows down (Engine.time_scale) during the hitstop
@export var hitstop_time_scale := false
## overall brightness (the tool's picture is tonemapped; a game may want a little more or less)
@export var brightness := 1.0

const UNIT_M := 2.8                        # metres in one unit of the tool
const TARGET := Vector3(0.85, 0.0, 0.0)    # the tool's target (its feet), the scene's origin
const CHAR_POS := Vector3(-1.15, 0.0, 0.0) # the caster's feet in the tool
const CHAR_SCALE := 0.65 / 1.8
const ROOT := "res://vfx_forge/"
const Screen := preload("res://vfx_forge/vfx_forge_screen.gd")
const SH := "res://vfx_forge/shaders/"

var skill := {}            # the effect, defaults filled in like the tool's parse_skill
var _uses: Array = []      # one entry per part of the skill: {use, def, drawers, emitters}
var _stage: Node3D         # the tool's world: units, x toward the target
var _t := 0.0
var _playing := false
var _duration := 0.0       # last part's end
var _end := 0.0            # when the last particle is gone
var _screen := Screen.new()
var _cam_offset := Vector2.ZERO
var _fired := {}           # events already sent this play
var _quad_mesh: QuadMesh
var _cam := {}             # camera in tool units: eye, right, up, fwd

# ---------------------------------------------------------------- start
func _ready() -> void:
	visible = false
	if effect_file != "":
		load_effect(effect_file)
	if autoplay and not skill.is_empty():
		play()

## reads the effect and builds its nodes; call play() afterwards (autoplay does)
func load_effect(path: String) -> bool:
	effect_file = path
	var j = _read_json(path)
	if j == null:
		push_error("VfxForgeEffect: cannot read %s" % path)
		return false
	skill = _parse_skill(j)
	_build()
	return true

func play() -> void:
	_t = 0.0
	_fired.clear()
	_playing = true
	visible = true
	for u in _uses:
		for em in u.emitters:
			em.node.emitting = false
			em.started = false
	_update(0.0)

func stop() -> void:
	_playing = false
	visible = false
	for u in _uses:
		for em in u.emitters:
			em.node.emitting = false

func is_playing() -> bool:
	return _playing

## seconds until the last particle is gone
func length() -> float:
	return _end

func _process(delta: float) -> void:
	var real := delta / Engine.time_scale if _screen.in_hitstop() and Engine.time_scale > 0.0 else delta
	_apply_camera(_screen.update(real))
	if not _playing:
		if free_when_finished and not _screen.busy():
			queue_free()
		return
	_t += real * speed
	if _t >= _end:
		if loop:
			play()
			return
		stop()
		finished.emit()
		return
	_update(_t)

func _exit_tree() -> void:
	_apply_camera(Vector2.ZERO)

func _apply_camera(off: Vector2) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	cam.h_offset += off.x - _cam_offset.x
	cam.v_offset += off.y - _cam_offset.y
	_cam_offset = off

# ---------------------------------------------------------------- files
static func _read_json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())

static func _num(d: Dictionary, key: String, def: float) -> float:
	var v = d.get(key)
	return float(v) if (v is float or v is int) else def

static func _str(d: Dictionary, key: String, def: String) -> String:
	var v = d.get(key)
	return v if v is String else def

static func _vec(d: Dictionary, key: String, def: Array) -> Array:
	var v = d.get(key)
	var out := def.duplicate()
	if v is float or v is int:
		for i in out.size():
			out[i] = float(v)
	elif v is Array:
		for i in mini(out.size(), v.size()):
			out[i] = float(v[i])
	return out

func _parse_skill(j: Dictionary) -> Dictionary:
	var s := {}
	s.name = _str(j, "name", "skill")
	s.color_hot = _vec(j, "color_hot", [1.0, 0.86, 0.55])
	s.color_mid = _vec(j, "color_mid", [1.0, 0.42, 0.08])
	s.color_cool = _vec(j, "color_cool", [0.55, 0.07, 0.02])
	s.smoke_color = _vec(j, "smoke_color", [0.035, 0.032, 0.033])
	for k in ["zoom", "bloom", "exposure", "particles", "scale"]:
		s[k] = _num(j, k, 1.0)
	s.ai_textures = _num(j, "ai_textures", 0.0)
	s.pose = _str(j, "pose", "forward")
	var p: Dictionary = j.get("path", {})
	s.path_from = _str(p, "from", "hand")
	s.path_start = _num(p, "start", 0.6)
	s.path_end = _num(p, "end", 0.95)
	s.path_arc = _num(p, "arc", 0.28)
	s.impact_height = _num(p, "impact_height", 0.2)
	var h: Dictionary = j.get("hitstop", {})
	s.hitstop_at = _num(h, "at", -1.0)
	s.hitstop_len = _num(h, "length", 0.0)
	s.parts = []
	for u in j.get("parts", []):
		s.parts.append({
			"part": _str(u, "part", ""), "at": _str(u, "at", "impact"),
			"start": _num(u, "start", 0.0), "end": _num(u, "end", 1.0),
			"size": _num(u, "size", 1.0), "count": _num(u, "count", 1.0), "life": _num(u, "life", 1.0),
			"on": u.get("on", true) != false})
	return s

func _parse_emitter(e: Dictionary) -> Dictionary:
	return {
		"burst": e.get("burst", false) == true, "rate": _num(e, "rate", 0.0), "count": _num(e, "count", 0.0),
		"at": _num(e, "at", 0.0), "envelope": _str(e, "envelope", "flat"), "shape": _str(e, "shape", "ball"),
		"radius": _num(e, "radius", 0.0), "radius_end": _num(e, "radius_end", -1.0),
		"axis": _str(e, "axis", "up"), "dir": _str(e, "dir", "up"), "spread": _num(e, "spread", 3.1416),
		"speed": _vec(e, "speed", [0.0, 0.0]), "life": _vec(e, "life", [0.5, 1.0]), "size": _vec(e, "size", [0.05, 0.05]),
		"type": _str(e, "type", "fire"), "heat": _num(e, "heat", 1.0), "drag": _num(e, "drag", 1.0),
		"buoyancy": _num(e, "buoyancy", 0.0), "turbulence": _num(e, "turbulence", 0.0), "gravity": _num(e, "gravity", 0.0),
		"inherit": _num(e, "inherit", 0.0), "inward": _num(e, "inward", 0.0), "swirl": _num(e, "swirl", 0.0),
		"stretch": _num(e, "stretch", -1.0), "offset": _vec(e, "offset", [0.0, 0.0, 0.0]),
		"keep_size": e.get("keep_size", false) == true, "texture": _str(e, "texture", "")}

# ---------------------------------------------------------------- the tool's maths (fx/math3d.h, fx/stage.cpp)
static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

static func ease_back(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c := 1.9
	var y := x - 1.0
	return 1.0 + (c + 1.0) * y * y * y + c * y * y

static func hash_b(n: float) -> float:
	var v := sin(n * 12.9898) * 43758.5453
	return v - floorf(v)

static func rotate_about(v: Vector3, axis: Vector3, a: float) -> Vector3:
	var c := cos(a)
	var s := sin(a)
	return v * c + axis.cross(v) * s + axis * (axis.dot(v) * (1.0 - c))

static func envelope(name: String, u: float, since: float) -> float:
	match name:
		"ramp": return 0.3 + u
		"rise": return u
		"fade": return pow(maxf(0.0, 1.0 - u), 1.5)
		"in_out": return smooth(0.0, 0.12, u) * (1.0 - smooth(0.55, 0.85, u))
		"burst": return exp(-since * 3.0)
		"burst_fade": return exp(-since * 3.0) + 0.2 * pow(maxf(0.0, 1.0 - u), 1.5)
	return 1.0

func _impact_time() -> float:
	return skill.path_end + maxf(0.0, skill.hitstop_len)

func _pose_at(t: float) -> float:
	var up := smooth(0.0, minf(0.25, maxf(0.05, skill.path_start * 0.6)), t)
	return up * (1.0 - smooth(_impact_time() + 0.3, _impact_time() + 1.2, t))

func _hand_at(pose: float) -> Vector3:
	var hang := Vector3(0.02, 0.86, 0.25)
	var tip := Vector3(0.18, 2.0, 0.16) if skill.pose == "up" else Vector3(0.58, 1.40, 0.14)
	return CHAR_POS + hang.lerp(tip, pose) * CHAR_SCALE

func _sky_point() -> Vector3:
	return Vector3(0.45, 1.45 + 0.55 * maxf(0.0, skill.zoom - 1.0), -0.7)

func _impact_point() -> Vector3:
	if skill.path_from == "sky":
		return Vector3(TARGET.x, 0.02, 0.0)
	return Vector3(TARGET.x, skill.impact_height * skill.scale, 0.0)

# where a part plays and how fast that point moves: [pos, vel]
func _anchor(at: String, t: float) -> Array:
	match at:
		"feet": return [CHAR_POS + Vector3(0, 0.005, 0), Vector3.ZERO]
		"hand": return [_hand_at(_pose_at(t)), Vector3.ZERO]
		"sky": return [_sky_point(), Vector3.ZERO]
		"ground": return [Vector3(TARGET.x, 0.02, 0.0), Vector3.ZERO]
		"stage": return [Vector3(-0.1, 1.9 * skill.zoom, 0.0), Vector3.ZERO]
		"path": return _path_at(t)
	return [_impact_point(), Vector3.ZERO]

func _path_at(t: float) -> Array:
	var tt := maxf(0.01, skill.path_end - skill.path_start)
	var u := clampf((t - skill.path_start) / tt, 0.0, 1.0)
	var sky: bool = skill.path_from == "sky"
	var a := _sky_point() if sky else _hand_at(1.0)
	var b := _impact_point()
	if sky:
		return [a + (b - a) * (u * u), (b - a) * ((2.0 * u + 0.3) / tt)]
	var mid := (a + b) * 0.5 + Vector3(0, skill.path_arc * skill.scale, 0)
	var v := 1.0 - u
	return [a * (v * v) + mid * (2.0 * v * u) + b * (u * u), ((mid - a) * (2.0 * v) + (b - mid) * (2.0 * u)) * (1.0 / tt)]

func _direction(word: String, vel: Vector3) -> Vector3:
	match word:
		"down": return Vector3.DOWN
		"back": return (-vel).normalized() if vel.length() > 1e-6 else Vector3(-1, 0, 0)
		"fwd": return vel.normalized() if vel.length() > 1e-6 else Vector3(1, 0, 0)
		"cast": return Vector3.UP if skill.pose == "up" else Vector3(1, 0, 0)
		"rain": return Vector3(0.15, -1.0, 0.05).normalized()
	return Vector3.UP

func _color(name: String) -> Array:
	return skill.color_mid if name == "mid" else (skill.color_cool if name == "cool" else skill.color_hot)

# ---------------------------------------------------------------- building the nodes
func _build() -> void:
	if _stage:
		_stage.queue_free()
	_stage = Node3D.new()
	_stage.name = "Stage"
	_stage.scale = Vector3.ONE * UNIT_M
	_stage.position = -TARGET * UNIT_M
	add_child(_stage)
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(2, 2)
	_uses.clear()
	_duration = 0.0
	_end = 0.0
	for i in skill.parts.size():
		var use: Dictionary = skill.parts[i]
		var def = _read_json(ROOT + "parts/" + use.part + ".json")
		if def == null:
			push_error("VfxForgeEffect: part missing: %s" % use.part)
			continue
		var entry := {"use": use, "index": i, "shapes": [], "emitters": []}
		_duration = maxf(_duration, use.end)
		_end = maxf(_end, use.end)
		if use.on:
			for sh in def.get("shapes", []):
				var d := _make_drawer(sh, use)
				if not d.is_empty():
					entry.shapes.append(d)
			for e in def.get("emitters", []):
				var em := _make_emitter(_parse_emitter(e), use)
				if not em.is_empty():
					entry.emitters.append(em)
					_end = maxf(_end, use.start + em.def.at * (1.0 if em.def.burst else use.life) + em.life_max + (0.0 if em.def.burst else use.end - use.start))
		_uses.append(entry)
	_end = maxf(_end, _duration) + 0.05

func _skill_material(shader_name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + shader_name)
	var h: Array = skill.color_hot
	var md: Array = skill.color_mid
	var c: Array = skill.color_cool
	m.set_shader_parameter("col_hot", Vector3(h[0], h[1], h[2]))
	m.set_shader_parameter("col_mid", Vector3(md[0], md[1], md[2]))
	m.set_shader_parameter("col_cool", Vector3(c[0], c[1], c[2]))
	m.set_shader_parameter("gain", brightness * skill.exposure)
	return m

func _quad_node(shader_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.material_override = _skill_material(shader_name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	_stage.add_child(mi)
	return mi

func _load_texture(rel: String) -> Texture2D:
	if rel == "":
		return null
	var path := ROOT + rel
	if not ResourceLoader.exists(path):
		return null
	return load(path)

func _make_drawer(sh: Dictionary, use: Dictionary) -> Dictionary:
	var kind := _str(sh, "kind", "")
	var d := {"kind": kind, "sh": sh, "nodes": []}
	match kind:
		"circle":
			var tex := _load_texture(_str(sh, "texture", ""))
			var layers := maxi(1, int(_num(sh, "layers", 1.0))) if _str(sh, "orient", "floor") != "camera" else 1
			var pieces: Array = sh.get("pieces", [])
			d.disc = _circle_multimesh(sh, tex, layers, false)
			if pieces.size() > 0:
				d.pieces = _circle_multimesh(sh, tex, pieces.size() * layers, true)
		"hit", "ball", "pillar":
			d.nodes.append(_quad_node("vfx_hit.gdshader" if kind == "hit" else "vfx_body.gdshader"))
		"aura":
			d.nodes.append(_quad_node("vfx_body.gdshader"))
			d.nodes.append(_quad_node("vfx_body.gdshader"))
		"rings":
			for i in maxi(0, roundi(_num(sh, "count", 1.0) * use.count)):
				d.nodes.append(_quad_node("vfx_ring.gdshader"))
		"slash":
			d.nodes.append(_slash_node())
		"scorch":
			var n := _quad_node("vfx_scorch.gdshader")
			var st := _load_texture(_str(sh, "texture", ""))
			if st and skill.ai_textures > 0.0:
				n.material_override.set_shader_parameter("scorch_tex", st)
				n.material_override.set_shader_parameter("scorch_mix", skill.ai_textures)
			d.nodes.append(n)
		"light":
			if not lights:
				return {}
			var l := OmniLight3D.new()
			l.shadow_enabled = false
			l.visible = false
			_stage.add_child(l)
			d.nodes.append(l)
		"shake", "flash":
			pass   # events, see _events()
		_:
			return {}   # haze bends the picture behind it: not in the game version
	return d

func _circle_multimesh(sh: Dictionary, tex: Texture2D, count: int, window: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _quad_mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	var m := _skill_material("vfx_circle.gdshader")
	if tex:
		m.set_shader_parameter("circle_tex", tex)
	m.set_shader_parameter("circle_mix", skill.ai_textures if tex else 0.0)
	m.set_shader_parameter("spin", 0.8)
	m.set_shader_parameter("halo", 0.0 if window else _num(sh, "halo", 0.0))
	m.set_shader_parameter("chan", int(_num(sh, "channel", 0.0)))
	m.set_shader_parameter("window", 1.0 if window else 0.0)
	mi.material_override = m
	_stage.add_child(mi)
	return mi

func _slash_node() -> MeshInstance3D:
	var steps := 96
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in steps + 1:
		for side in 2:
			verts.append(Vector3.ZERO)
			uvs.append(Vector2(float(i) / steps, float(side)))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	mi.material_override = _skill_material("vfx_slash.gdshader")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	_stage.add_child(mi)
	return mi

const TYPES := {"fire": 0, "spark": 1, "smoke": 2, "ember": 3, "glint": 4}

func _make_emitter(e: Dictionary, use: Dictionary) -> Dictionary:
	var P: float = skill.particles * particle_amount
	var life_max: float = e.life[1] * use.life
	var ty: int = TYPES.get(e.type, 0)
	var p := GPUParticles3D.new()
	p.local_coords = true
	p.lifetime = maxf(0.05, life_max)
	p.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 9, 12))
	p.fixed_fps = 60
	p.interpolate = false
	p.emitting = false
	var peak := 1.0
	if e.burst:
		p.amount = maxi(1, roundi(e.count * P * use.count))
		p.one_shot = true
		p.explosiveness = 1.0
		if e.count * P * use.count < 0.5:
			return {}
	else:
		peak = 1.3 if e.envelope == "ramp" else (1.2 if e.envelope == "burst_fade" else 1.0)
		var n := ceili(e.rate * P * use.count * peak * life_max)
		if n < 1:
			return {}
		p.amount = n
		p.one_shot = false
		p.explosiveness = 0.0
	# moving: sim in the tool's units, like the tool
	var pm := _skill_material("vfx_particles.gdshader")
	var k: float = use.size * skill.scale
	var ks: float = skill.scale if e.keep_size else k
	pm.set_shader_parameter("shape", 1 if e.shape == "ring" else (2 if e.shape == "disc" else 0))
	pm.set_shader_parameter("speed_range", Vector2(e.speed[0] * k, e.speed[1] * k))
	pm.set_shader_parameter("life_range", Vector2(e.life[0] * use.life, e.life[1] * use.life))
	pm.set_shader_parameter("heat", e.heat)
	pm.set_shader_parameter("drag", e.drag)
	pm.set_shader_parameter("buoyancy", e.buoyancy * ks)
	pm.set_shader_parameter("turbulence", e.turbulence)
	pm.set_shader_parameter("gravity", e.gravity * ks)
	pm.set_shader_parameter("inward", e.inward * k)
	pm.set_shader_parameter("swirl", e.swirl * k)
	pm.set_shader_parameter("bounce", 1 if ty == 1 else 0)
	p.process_material = pm
	# looks
	var dm := _skill_material("vfx_particle_smoke.gdshader" if ty == 2 else "vfx_particle_draw.gdshader")
	dm.render_priority = 1 if ty == 2 else (2 if ty == 3 else 0)   # fire, smoke over it, embers on top
	dm.set_shader_parameter("type", ty)
	dm.set_shader_parameter("size_range", Vector2(e.size[0] * ks, e.size[1] * ks))
	var stretch: float = e.stretch if e.stretch >= 0.0 else (0.03 if ty == 1 else (0.01 if ty == 3 else 0.0))
	dm.set_shader_parameter("stretch", stretch)
	var sc: Array = skill.smoke_color
	dm.set_shader_parameter("smoke_color", Vector3(sc[0], sc[1], sc[2]))
	var pic := _load_texture(e.texture)
	if pic and skill.ai_textures > 0.0:
		dm.set_shader_parameter("picture", pic)
		dm.set_shader_parameter("tiles", maxi(1, pic.get_width() / maxi(1, pic.get_height())))
		dm.set_shader_parameter("picture_mix", skill.ai_textures)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.material = dm
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(p)
	return {"node": p, "def": e, "use": use, "peak": peak, "life_max": life_max, "started": false, "mat": pm, "k": k}

# ---------------------------------------------------------------- every frame (fx/shapes.cpp)
func _update(t: float) -> void:
	_camera_in_stage()
	var stop_now: bool = skill.hitstop_len > 0.0 and t >= skill.hitstop_at and t < skill.hitstop_at + skill.hitstop_len
	_events(t)
	for entry in _uses:
		var use: Dictionary = entry.use
		var len := maxf(0.01, use.end - use.start)
		var since: float = t - use.start
		var a := _anchor(use.at, t)
		var p := {"use": use, "index": entry.index, "t": t, "since": since, "len": len,
				"u": clampf(since / len, 0.0, 1.0), "k": use.size * skill.scale, "pos": a[0], "vel": a[1]}
		var playing: bool = t >= use.start and t < use.end
		for d in entry.shapes:
			_draw_shape(d, p, playing)
		for em in entry.emitters:
			_drive_emitter(em, p, t, stop_now)

func _camera_in_stage() -> void:
	var cam := get_viewport().get_camera_3d()
	var gb := _stage.global_transform
	if cam == null:
		_cam = {"eye": Vector3(0, 1, 3), "right": Vector3.RIGHT, "up": Vector3.UP, "fwd": Vector3.FORWARD}
		return
	var inv := gb.affine_inverse()
	var eye := inv * cam.global_position
	var b := gb.basis.inverse()
	var fwd := (b * -cam.global_basis.z).normalized()
	var right := fwd.cross(Vector3.UP)
	if right.length() < 1e-4:   # looking straight down: keep the camera's own right
		right = (b * cam.global_basis.x).normalized()
	right = right.normalized()
	_cam = {"eye": eye, "fwd": fwd, "right": right, "up": right.cross(fwd).normalized()}

func _events(t: float) -> void:
	if skill.hitstop_len > 0.0 and t >= skill.hitstop_at and not _fired.has("hitstop"):
		_fired["hitstop"] = true
		hitstop.emit(skill.hitstop_len)
		if hitstop_time_scale:
			_screen.start_hitstop(self, skill.hitstop_len)
	for entry in _uses:
		var use: Dictionary = entry.use
		if not use.on or t < use.start:
			continue
		for d in entry.shapes:
			var key := "%d:%s" % [entry.index, d.kind]
			if (d.kind == "shake" or d.kind == "flash") and not _fired.has(key):
				_fired[key] = true
				var sh: Dictionary = d.sh
				if d.kind == "shake":
					var s: float = _num(sh, "amount", 0.02) * use.size * UNIT_M
					var l := minf(use.end - use.start, 0.8)
					shake.emit(s, l)
					if camera_shake:
						_screen.add_shake(s, l)
				else:
					var c: Array = skill.color_hot
					var col := Color(c[0], c[1], c[2])
					var st := minf(1.0, _num(sh, "amount", 0.5) * use.size * 0.1)
					var l: float = _num(sh, "hold", 0.0) * use.life + 0.3
					flash.emit(col, st, l)
					if screen_flash:
						_screen.add_flash(self, col, st, l)

func _shape_strength(sh: Dictionary, p: Dictionary) -> float:
	var env := envelope(_str(sh, "envelope", "flat"), p.u, p.since)
	var fin := _num(sh, "fade_in", 0.0)
	var fout := _num(sh, "fade_out", 0.0)
	if fin > 0.0:
		env *= smooth(0.0, fin, p.since)
	if fout > 0.0:
		env *= 1.0 - smooth(p.len - fout, p.len, p.since)
	if sh.has("steps"):
		var lv := 0.0
		var prev_l := 0.0
		var prev_t := 0.0
		for st in sh.steps:
			var tk: float = float(st[0]) * p.use.life
			var l := float(st[1])
			lv += (l - prev_l) * smooth(prev_t, tk, p.since)
			prev_l = l
			prev_t = tk
		env *= lv
	return env

func _pulse_progress(sh: Dictionary, p: Dictionary) -> float:
	if _num(sh, "pulse_at", -1.0) < 0.0:
		return -1.0
	var pulse: float = (p.since - _num(sh, "pulse_at", 0.0) * p.use.life) / (0.8 * p.use.life)
	return -1.0 if pulse > 2.0 else pulse

func _hide(d: Dictionary) -> void:
	for n in d.nodes:
		n.visible = false
	if d.has("disc"):
		d.disc.multimesh.visible_instance_count = 0
	if d.has("pieces"):
		d.pieces.multimesh.visible_instance_count = 0

static func _quad_xform(c: Vector3, ax: Vector3, ay: Vector3) -> Transform3D:
	var nz := ax.cross(ay)
	nz = nz.normalized() * 0.001 if nz.length() > 1e-12 else Vector3(0, 0, 0.001)
	return Transform3D(Basis(ax, ay, nz), c)

static func _place(n: Node3D, c: Vector3, ax: Vector3, ay: Vector3) -> void:
	n.transform = _quad_xform(c, ax, ay)
	n.visible = true

func _billboard(n: Node3D, c: Vector3, hx: float, hy: float) -> void:
	_place(n, c, _cam.right * hx, _cam.up * hy)

func _draw_shape(d: Dictionary, p: Dictionary, playing: bool) -> void:
	var sh: Dictionary = d.sh
	if d.kind == "scorch":   # stays after its part ends, fading
		if p.since < 0.0:
			_hide(d)
		else:
			var n: MeshInstance3D = d.nodes[0]
			var r: float = _num(sh, "radius", 1.3) * p.use.size * skill.scale
			_place(n, Vector3(p.pos.x, 0.004, p.pos.z), Vector3(r, 0, 0), Vector3(0, 0, r))
			var m: ShaderMaterial = n.material_override
			m.set_shader_parameter("heat", exp(-p.since / maxf(0.2, _num(sh, "fade", 1.0) * p.use.life)))
			m.set_shader_parameter("time", p.t)
			m.set_shader_parameter("fade_out", 1.0 - smooth(_end - 0.5, _end, p.t))
		return
	if not playing:
		_hide(d)
		return
	var env := _shape_strength(sh, p)
	var pulse := _pulse_progress(sh, p)
	var at: Vector3 = p.pos + Vector3(0, _num(sh, "lift", 0.0) * p.k, 0)
	match d.kind:
		"light":
			if pulse >= 0.0:
				env *= 1.0 + exp(-pow((pulse - 0.25) / 0.3, 2.0))
			var l: OmniLight3D = d.nodes[0]
			var c := _color(_str(sh, "color", "hot"))
			var e: float = _num(sh, "intensity", 1.0) * env
			l.position = at
			l.light_color = Color(c[0], c[1], c[2])
			l.light_energy = e * 2.0 * brightness
			l.omni_range = (_num(sh, "radius", 0.5) * p.k + _num(sh, "radius_add", 0.0)) * 3.0
			l.visible = e > 0.001
		"circle": _draw_circle(d, sh, p, at, env, pulse)
		"slash": _draw_slash(d, sh, p, at, env)
		"ball": _draw_ball(d, sh, p, at, env)
		"pillar":
			var n: MeshInstance3D = d.nodes[0]
			var hp: float = _num(sh, "height", 1.0) * p.k
			var hh := hp * 0.5 * (0.4 + 0.6 * env)
			_place(n, Vector3(at.x, hh, at.z), _cam.right * (_num(sh, "width", 0.3) * p.k), Vector3.UP * hh)
			_body_params(n, 1, _num(sh, "intensity", 1.6) * env, 0.0, 5.0, p.t)
		"aura":
			var hp: float = _num(sh, "height", 0.8) * p.k * (0.25 + 0.75 * smooth(0.0, _num(sh, "rise", 0.4) * p.use.life, p.since))
			var r: float = _num(sh, "radius", 0.12) * p.k
			var c := Vector3(at.x, at.y + hp * 0.5, at.z)
			for side in 2:
				var cc: Vector3 = c + _cam.fwd * (r * 0.7 if side == 0 else -r * 0.7)
				_place(d.nodes[side], cc, _cam.right * r, Vector3.UP * (hp * 0.5))
				_body_params(d.nodes[side], 2, _num(sh, "intensity", 1.0) * env * (1.0 if side == 0 else 0.6), 0.0,
						_num(sh, "seed", 3.0) + side * 11.0, p.t)
		"hit": _draw_hit(d, sh, p, at, env)
		"rings": _draw_rings(d, sh, p, at)

func _body_params(n: MeshInstance3D, mode: int, inten: float, tail: float, seed: float, t: float) -> void:
	var m: ShaderMaterial = n.material_override
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("intensity", inten * 0.45)
	m.set_shader_parameter("tail", tail)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("time", t)

func _draw_ball(d: Dictionary, sh: Dictionary, p: Dictionary, at: Vector3, env: float) -> void:
	var grow := _num(sh, "grow", 0.0) > 0.0
	var b: float = _num(sh, "size", 0.06) * p.k * (0.3 + 0.7 * p.u if grow else 1.0)
	var inten: float = _num(sh, "intensity", 2.0) * env * (0.5 + 0.5 * p.u if grow else 1.0)
	var vel: Vector3 = p.vel
	var n: MeshInstance3D = d.nodes[0]
	if vel.length_squared() > 1e-8:
		var vs: Vector3 = vel - _cam.fwd * vel.dot(_cam.fwd)
		var dd: Vector3 = vs.normalized() if vs.length() > 1e-6 else _cam.right
		_place(n, at - dd * (b * 1.2), dd * (-b * 4.0), _cam.fwd.cross(dd) * (b * 1.8))
		_body_params(n, 0, inten, _num(sh, "tail", 2.2), _num(sh, "seed", 2.0), p.t)
	else:
		_place(n, at, _cam.up * (b * 2.2), _cam.right * (-b * 1.4))
		_body_params(n, 0, inten, _num(sh, "tail", 0.3), _num(sh, "seed", 1.0), p.t)

func _draw_hit(d: Dictionary, sh: Dictionary, p: Dictionary, at: Vector3, env: float) -> void:
	var n: MeshInstance3D = d.nodes[0]
	var hold := _num(sh, "hold", maxf(0.0, skill.hitstop_len))
	var dur: float = maxf(0.01, _num(sh, "dur", 0.18) * p.use.life)
	var pr: float = 0.0 if p.since < hold else (p.since - hold) / dur
	if pr >= 1.0:
		n.visible = false
		return
	var R: float = _num(sh, "radius", 0.3) * p.k
	var pop := minf(1.0, 0.55 + p.since / 0.034 * 0.45)
	var c: Vector3 = at + (_cam.eye - at).normalized() * 0.05
	_billboard(n, c, R, R)
	var m: ShaderMaterial = n.material_override
	m.set_shader_parameter("progress", pr)
	m.set_shader_parameter("intensity", _num(sh, "intensity", 1.5) * env)
	m.set_shader_parameter("spikes", _num(sh, "spikes", 8.0))
	m.set_shader_parameter("thin", _num(sh, "thin", 0.06))
	m.set_shader_parameter("core", _num(sh, "core", 0.18))
	m.set_shader_parameter("seed", _num(sh, "seed", 3.0) + p.index * 1.3)
	m.set_shader_parameter("grow", pop)

func _draw_rings(d: Dictionary, sh: Dictionary, p: Dictionary, at: Vector3) -> void:
	var ground := _str(sh, "ground", "alternate")
	var nodes: Array = d.nodes
	for i: int in nodes.size():
		var n: MeshInstance3D = nodes[i]
		var st: float = i * _num(sh, "interval", 0.13)
		var dur: float = _num(sh, "dur", 0.5) + _num(sh, "dur_step", 0.22) * i
		if p.since < st or p.since > st + dur:
			n.visible = false
			continue
		var pr: float = (p.since - st) / dur
		var on_floor: bool = ground == "always" or (ground == "alternate" and (i % 2 == 1 or at.y < 0.1))
		var R: float = p.k * (_num(sh, "radius", 2.0) + _num(sh, "step", 0.9) * i)
		var ease := 1.0 - pow(1.0 - pr, 3.0)
		if on_floor:
			_place(n, Vector3(at.x, 0.01, at.z), Vector3(R, 0, 0), Vector3(0, 0, R))
		else:
			_billboard(n, at, R, R)
		var m: ShaderMaterial = n.material_override
		m.set_shader_parameter("progress", ease)
		m.set_shader_parameter("intensity", _num(sh, "intensity", 1.0) + 0.2 * i)
		m.set_shader_parameter("thickness", _num(sh, "thick", 0.07))
		m.set_shader_parameter("seed", i * 7.0)

func _draw_slash(d: Dictionary, sh: Dictionary, p: Dictionary, at: Vector3, env: float) -> void:
	var n: MeshInstance3D = d.nodes[0]
	var d2r := PI / 180.0
	var U := Vector3(1, 0, 0)
	var V := Vector3(0, 1, 0)
	var N := Vector3(0, 0, 1)
	var roll := _num(sh, "roll", 0.0) * d2r
	var lean := _num(sh, "lean", 0.0) * d2r
	var yaw := _num(sh, "yaw", 0.0) * d2r
	U = rotate_about(U, N, roll); V = rotate_about(V, N, roll)
	U = rotate_about(U, Vector3(1, 0, 0), -lean); V = rotate_about(V, Vector3(1, 0, 0), -lean)
	U = rotate_about(U, Vector3.UP, yaw); V = rotate_about(V, Vector3.UP, yaw)
	var a0 := _num(sh, "from", 135.0) * d2r
	var a1 := _num(sh, "to", -45.0) * d2r
	var swing := maxf(0.01, _num(sh, "swing", 0.12))
	var fade: float = maxf(0.01, _num(sh, "fade", 0.12) * p.use.life)
	var tip := func(tt: float) -> float:
		var x := clampf(tt / swing, 0.0, 1.0)
		return a0 + (a1 - a0) * (1.0 - pow(1.0 - x, 3.0))
	var head: float = tip.call(p.since)
	var tail: float = tip.call(p.since - 4.0 * fade)
	var trail := _num(sh, "trail", 360.0) * d2r
	var dir := 1.0 if a1 > a0 else -1.0
	if (head - tail) * dir > trail:
		tail = head - dir * trail
	if absf(head - tail) < 1e-3:
		n.visible = false
		return
	n.transform = Transform3D()
	n.visible = true
	var m: ShaderMaterial = n.material_override
	m.set_shader_parameter("center", at)
	m.set_shader_parameter("axis_u", U)
	m.set_shader_parameter("axis_v", V)
	m.set_shader_parameter("radius", _num(sh, "radius", 0.4) * p.k)
	m.set_shader_parameter("width", _num(sh, "width", 0.15) * p.k)
	m.set_shader_parameter("tail_a", tail)
	m.set_shader_parameter("head_a", head)
	m.set_shader_parameter("peak", _num(sh, "peak", 0.7))
	m.set_shader_parameter("from_a", a0)
	m.set_shader_parameter("to_a", a1)
	m.set_shader_parameter("since", p.since)
	m.set_shader_parameter("swing", swing)
	m.set_shader_parameter("fade", fade)
	m.set_shader_parameter("intensity", _num(sh, "intensity", 1.0) * env)
	m.set_shader_parameter("core", _num(sh, "core", 1.0))
	m.set_shader_parameter("streaks", _num(sh, "streaks", 0.6))
	m.set_shader_parameter("seed", _num(sh, "seed", 1.0))

# magic circle: the whole disc (stacked copies for thickness) or one small quad per piece
func _draw_circle(d: Dictionary, sh: Dictionary, p: Dictionary, at: Vector3, env: float, pulse: float) -> void:
	var k: float = p.k
	var life: float = p.use.life
	var since: float = p.since
	var R: float = _num(sh, "radius", 0.35) * k * (0.2 + 0.8 * p.u if _num(sh, "grow", 0.0) > 0.0 else 1.0)
	var on_floor := _str(sh, "orient", "floor") != "camera"
	var layers := maxi(1, int(_num(sh, "layers", 1.0))) if on_floor else 1
	var height := _num(sh, "height", 0.0) * k
	var theta: float = p.t * _num(sh, "spin", 0.8) * 0.5
	var inten := _num(sh, "intensity", 1.2) * env
	var heat := _num(sh, "heat", 1.3)
	var layer_y := func(j: int) -> float: return height * (float(j) / float(layers - 1) if layers > 1 else 0.0)
	var enter := _str(sh, "enter", "fade" if _num(sh, "build", 0.0) > 0.0 else "")
	var e_at := _num(sh, "enter_at", _num(sh, "build_delay", 0.0)) * life
	var e_len := maxf(0.01, _num(sh, "enter_len", _num(sh, "build", 0.5)) * life)
	var stagger := _num(sh, "stagger", 0.0) * life
	var ep := 10.0 if enter == "" else (since - e_at) / e_len
	var per_piece := (enter == "drop" or enter == "pop_each") and d.has("pieces") and since < e_at + stagger + e_len
	var disc: MultiMesh = d.disc.multimesh
	(d.disc.material_override as ShaderMaterial).set_shader_parameter("time", p.t)
	if d.has("pieces"):
		(d.pieces.material_override as ShaderMaterial).set_shader_parameter("time", p.t)
	if not per_piece:
		if d.has("pieces"):
			d.pieces.multimesh.visible_instance_count = 0
		if ep <= 0.0:
			disc.visible_instance_count = 0
			return
		var x := clampf(ep, 0.0, 1.0)
		var scale := 1.0
		var turn := 0.0
		var build := -1.0
		var alpha := 1.0
		var flash := 0.0 if enter == "" else 0.9 * exp(-pow((ep - 1.0) / 0.3, 2.0))
		match enter:
			"fade":
				build = -1.0 if ep > 2.0 else maxf(0.0, ep)
				flash = 0.0
			"pop":
				scale = maxf(0.0, ease_back(x)); alpha = smooth(0.0, 0.3, x)
			"expand":
				scale = 0.8 + 0.2 * ease_out(x); alpha = smooth(0.0, 0.6, x)
			"spin":
				turn = _num(sh, "enter_turn", 90.0) * 0.0174533 * (1.0 - ease_out(x))
				scale = 1.0 + 0.3 * (1.0 - ease_out(x)); alpha = smooth(0.0, 0.5, x)
		var th := theta + turn
		var cs := cos(th)
		var sn := sin(th)
		var r := R * scale
		for j in layers:
			var lu := float(j) / float(layers)
			var c: Vector3 = at + Vector3(0, layer_y.call(j), 0)
			var ax: Vector3
			var ay: Vector3
			if on_floor:
				ax = Vector3(r, 0, 0); ay = Vector3(0, 0, r)
			else:
				c = at; ax = _cam.right * r; ay = _cam.up * r
			var fall := 1.0 if j == 0 else 0.5 * pow(1.0 - lu, 1.5)
			var core := _num(sh, "core", 0.25) if j == 0 else 0.0
			disc.set_instance_transform(j, _quad_xform(c, ax, ay))
			disc.set_instance_color(j, Color(inten * fall * alpha * (1.0 + flash), heat + 0.3 * flash, build, pulse))
			disc.set_instance_custom_data(j, Color(cs, sn, core, 0.0))
		disc.visible_instance_count = layers
		return

	# ---- one small quad per piece; pieces are in picture coordinates (disc radius 1)
	disc.visible_instance_count = 0
	var pm: MultiMesh = d.pieces.multimesh
	var pcs: Array = sh.pieces
	var n := pcs.size()
	var pw := _num(sh, "piece_w", 0.05)
	var ph := _num(sh, "piece_h", 0.05)
	var drop_h := _num(sh, "fall", 0.35) * k
	var cs := cos(theta)
	var sn := sin(theta)
	var ex := Vector3(1, 0, 0)
	var swirl_k := _num(sh, "swirl", 0.0)
	var count := 0
	for i in n:
		var qx := float(pcs[i][0])
		var qy := float(pcs[i][1])
		var delay: float = hash_b(float(i) + 0.37 * n) * stagger if enter == "drop" else stagger * float(i) / float(maxi(1, n))
		var pp := (since - e_at - delay) / e_len
		if pp <= 0.0:
			continue
		var px := clampf(pp, 0.0, 1.0)
		var ql := maxf(1e-4, sqrt(qx * qx + qy * qy))
		var rq := Vector2(qx / ql, qy / ql)
		var tq := Vector2(-qy / ql, qx / ql)
		var m := [tq.x * pw, tq.y * pw, rq.x * ph, rq.y * ph]
		var c := at + _to_floor(qx, qy, cs, sn, R)
		var ax := _to_floor(m[0], m[1], cs, sn, R)
		var ay := _to_floor(m[2], m[3], cs, sn, R)
		var a := 1.0
		var fl := 0.9 * exp(-pow((pp - 1.0) / 0.25, 2.0))
		if enter == "drop":
			var w := 1.0 - px
			var seed := hash_b(i * 3.1 + 1.0) * 6.28
			var sw := swirl_k * pow(w, 1.5)
			if sw != 0.0:
				c = at + rotate_about(c - at, Vector3.UP, sw)
				ax = rotate_about(ax, Vector3.UP, sw); ay = rotate_about(ay, Vector3.UP, sw)
			var tan_w := ax.normalized() if ax.length() > 1e-6 else ex
			c = c + Vector3(0, drop_h * pow(w, 1.4) + 0.002, 0) + tan_w * (sin(pp * 7.0 + seed) * 0.06 * k * w)
			var tilt := sin(pp * 9.0 + seed) * 1.0 * w
			var yaw := sin(pp * 5.0 + seed * 1.7) * 1.2 * w
			ay = rotate_about(ay, tan_w, tilt)
			ax = rotate_about(ax, Vector3.UP, yaw); ay = rotate_about(ay, Vector3.UP, yaw)
			a = smooth(0.0, 0.25, px)
		else:
			var sc := maxf(0.0, ease_back(px))
			ax *= sc; ay *= sc
			a = smooth(0.0, 0.3, px)
		pm.set_instance_transform(count, _quad_xform(c, ax, ay))
		pm.set_instance_color(count, Color(inten * a * (1.0 + fl), heat + 0.3 * fl, qx, qy))
		pm.set_instance_custom_data(count, Color(m[0], m[1], m[2], m[3]))
		count += 1
		if pp > 1.0 and on_floor:
			var grow := smooth(1.0, 1.4, pp)
			for j in range(1, layers):
				var lu := float(j) / float(layers)
				pm.set_instance_transform(count, _quad_xform(c + Vector3(0, layer_y.call(j), 0), ax, ay))
				pm.set_instance_color(count, Color(inten * 0.5 * pow(1.0 - lu, 1.5) * grow, heat + 0.3 * fl, qx, qy))
				pm.set_instance_custom_data(count, Color(m[0], m[1], m[2], m[3]))
				count += 1
	pm.visible_instance_count = count

# picture point (a, b) -> offset on the floor (p = R(theta) q, x = right, y -> +z)
static func _to_floor(a: float, b: float, cs: float, sn: float, R: float) -> Vector3:
	return Vector3((cs * a - sn * b) * R, 0.0, (sn * a + cs * b) * R)

# ---------------------------------------------------------------- particles (fx/skill_particles.cpp)
func _drive_emitter(em: Dictionary, p: Dictionary, t: float, stop_now: bool) -> void:
	var e: Dictionary = em.def
	var use: Dictionary = em.use
	var node: GPUParticles3D = em.node
	var k: float = em.k
	var m: ShaderMaterial = em.mat
	node.speed_scale = 0.04 if stop_now else 1.0
	var pos: Vector3 = p.pos + Vector3(e.offset[0], e.offset[1], e.offset[2]) * k
	var vel: Vector3 = p.vel
	var dir := _direction(e.dir, vel)
	var axis := Vector3.UP
	if e.axis == "cast":
		axis = _direction("cast", vel)
	elif e.axis == "camera":
		axis = (_cam.eye - pos).normalized()
	var r: float = e.radius + (e.radius_end - e.radius) * p.u if e.radius_end >= 0.0 else e.radius
	var spread: float = e.spread
	if pos.y < 0.1 and dir.y > 0.9:
		spread = minf(spread, 1.35)
	m.set_shader_parameter("center", pos)
	m.set_shader_parameter("radius", r * k)
	m.set_shader_parameter("axis", axis)
	m.set_shader_parameter("dir", dir)
	m.set_shader_parameter("spread", spread)
	m.set_shader_parameter("inherit", vel * e.inherit)
	m.set_shader_parameter("sim_time", t)
	if e.burst:
		if not em.started and t >= use.start + e.at:
			em.started = true
			node.restart()
			node.emitting = true
	else:
		var on: bool = t >= use.start + e.at * use.life and t < use.end
		if on:
			node.amount_ratio = clampf(envelope(e.envelope, p.u, p.since) / em.peak, 0.0, 1.0)
		if on != node.emitting:
			node.emitting = on

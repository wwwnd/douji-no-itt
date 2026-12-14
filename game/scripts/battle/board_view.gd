extends SubViewport
class_name BoardView
## 戦いの盤(5 × 5)を 3D で描く。HAKO の GLB(盤のマス・人形・敵・祭壇)をドット絵の大きさ(縦 360)に描く。
## 画面への出し方(空・ディザ)は shaders/battle_pixel.gdshader。置き方の数字は scripts/battle/board_config.gd。
## 画面の座標(BattleScreen の座標)⇔ マス の変換、マスの印、できごとの短い動き もここ。

const C := preload("res://scripts/battle/board_config.gd")
const Data := preload("res://rules/data/battle_data.gd")
const OBJ_SHADER := preload("res://shaders/board_obj.gdshader")
const MARK_SHADER := preload("res://shaders/tile_mark.gdshader")

var cam: Camera3D
var dolls: Array[Node3D] = []
var enemies: Array[Node3D] = []
var _marks := {}                  # Vector2i → MeshInstance3D
var _center := C.BOARD_CENTER_DEFAULT
var _zoom := 1.0                  # 1 より大きいと盤が小さく見える(frustum を広げる)
var _mat_plain: ShaderMaterial
var _mat_glow: ShaderMaterial
var _mat_ground: ShaderMaterial
var _t := 0.0

func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = Vector2i(C.PIX_H * 2, C.PIX_H)
	_mat_plain = _obj_mat(0.0)
	_mat_glow = _obj_mat(C.GLOW_GAIN)
	_mat_ground = _obj_mat(0.0); _mat_ground.set_shader_parameter("tint", C.GROUND_TINT)
	_build_env()
	_build_ground()
	_build_board()
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	add_child(cam)
	cam.look_at_from_position(C.CAM_POS, C.CAM_LOOK, Vector3.UP)
	_apply_frustum()

## 画面の形に合わせる(縦 PIX_H ドット固定・横だけ広げる)
func fit(aspect: float) -> void:
	size = Vector2i(maxi(16, int(round(C.PIX_H * aspect))), C.PIX_H)
	_apply_frustum()

## 盤のまん中を画面のどこに出すか(0〜1)
func set_board_center(uv: Vector2) -> void:
	_center = uv
	_apply_frustum()

## 盤が area(画面の座標)に収まり、まん中に来るように、広さとずらしを決める
func frame(area: Rect2, screen: Vector2) -> void:
	_zoom = 1.0
	_center = area.get_center() / screen
	_apply_frustum()
	for k in 6:
		var r := board_rect(screen)
		_zoom *= maxf(r.size.x / area.size.x, r.size.y / area.size.y)
		_apply_frustum()
		r = board_rect(screen)
		_center += (area.get_center() - r.get_center()) / screen
		_apply_frustum()

func _apply_frustum() -> void:
	if cam == null: return
	var h := 2.0 * C.CAM_NEAR * tan(deg_to_rad(C.CAM_FOV) * 0.5) * _zoom
	var w := h * float(size.x) / float(size.y)
	cam.set_frustum(h, Vector2((0.5 - _center.x) * w, (_center.y - 0.5) * h), C.CAM_NEAR, 80.0)

# ---- 座標 ----
static func tile_world(t: Vector2i) -> Vector3:
	return Vector3(t.x - (Data.BOARD_W - 1) * 0.5, C.TILE_TOP, t.y - (Data.BOARD_H - 1) * 0.5)

## 世界の点 → 画面の点(screen = 盤を出している画面の大きさ)
func to_screen(p: Vector3, screen: Vector2) -> Vector2:
	return cam.unproject_position(p) * screen / Vector2(size)

## 画面の点 → マス(盤の外なら (-1, -1))。マスの上の面の 4 すみを画面に写した四角形の中かで決める
## (frustum をずらしたカメラでは project_ray が合わないので、描くときと同じ写し方 unproject_position を使う)
func tile_at(sp: Vector2, screen: Vector2) -> Vector2i:
	for y in Data.BOARD_H:
		for x in Data.BOARD_W:
			var t := Vector2i(x, y)
			if Geometry2D.is_point_in_polygon(sp, tile_quad(t, screen)): return t
	return Vector2i(-1, -1)

func tile_quad(t: Vector2i, screen: Vector2) -> PackedVector2Array:
	var c := tile_world(t)
	return PackedVector2Array([to_screen(c + Vector3(-0.5, 0, -0.5), screen), to_screen(c + Vector3(0.5, 0, -0.5), screen),
		to_screen(c + Vector3(0.5, 0, 0.5), screen), to_screen(c + Vector3(-0.5, 0, 0.5), screen)])

## マスの上の面が画面で占める四角(点検用:タップできる大きさ)
func tile_rect(t: Vector2i, screen: Vector2) -> Rect2:
	var c := tile_world(t)
	var r := Rect2(to_screen(c + Vector3(-0.5, 0, -0.5), screen), Vector2.ZERO)
	for off in [Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)]:
		r = r.expand(to_screen(c + off, screen))
	return r

## マスのいちばん細い所の幅と高さ(奥の辺の幅・手前から奥までの高さ)。点検のテストが「44 pt 以上」を見る
func tile_min_size(t: Vector2i, screen: Vector2) -> Vector2:
	var c := tile_world(t)
	var bl := to_screen(c + Vector3(-0.5, 0, -0.5), screen); var br := to_screen(c + Vector3(0.5, 0, -0.5), screen)
	var fl := to_screen(c + Vector3(-0.5, 0, 0.5), screen)
	return Vector2(minf(bl.distance_to(br), to_screen(c + Vector3(-0.5, 0, 0.5), screen).distance_to(to_screen(c + Vector3(0.5, 0, 0.5), screen))), absf(fl.y - bl.y))

## 盤全体が画面で占める四角
func board_rect(screen: Vector2) -> Rect2:
	var r := tile_rect(Vector2i(0, 0), screen)
	r = r.merge(tile_rect(Vector2i(Data.BOARD_W - 1, Data.BOARD_H - 1), screen))
	r = r.merge(tile_rect(Vector2i(0, Data.BOARD_H - 1), screen))
	return r.merge(tile_rect(Vector2i(Data.BOARD_W - 1, 0), screen))

# ---- 置く ----
func set_state(s: Dictionary) -> void:
	if dolls.is_empty():
		for p in s["players"]:
			var d := _model(C.DOLL_KEYS[p["doll"]], p["doll"] == "tomoshi")
			if p["doll"] == "tomoshi":
				var lamp := OmniLight3D.new()
				lamp.light_color = C.LANTERN_COLOR; lamp.light_energy = C.LANTERN_ENERGY
				lamp.omni_range = C.LANTERN_RANGE; lamp.position = C.LANTERN_OFFSET
				d.add_child(lamp)
			dolls.append(d)
		for e in s["enemies"]:
			enemies.append(_model(C.ENEMY_KEYS[e["kind"]], true))
	for i in s["players"].size():
		var p: Dictionary = s["players"][i]
		var d := dolls[i]
		d.position = tile_world(p["pos"])
		d.rotation = Vector3(0, deg_to_rad(C.DOLL_ROT), 0)
		if p["hp"] <= 0: d.rotation.z = deg_to_rad(80)
		d.scale = Vector3.ONE
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		enemies[k].position = tile_world(e["pos"])
		enemies[k].rotation = Vector3(0, deg_to_rad(C.ENEMY_ROT), 0)
		enemies[k].scale = Vector3.ONE
		enemies[k].visible = e["hp"] > 0

## マスの印。marks = { Vector2i: {"intent": [bool, bool], "pick": bool, "plan": bool, "partner": bool, "me": bool, "enemy": 敵の番号} }
func set_marks(marks: Dictionary) -> void:
	for t in _marks:
		_marks[t].visible = marks.has(t)
	for t in marks:
		var m: Dictionary = marks[t]
		var mi: MeshInstance3D = _marks[t]
		var mat: ShaderMaterial = mi.material_override
		var it: Array = m.get("intent", [false, false])
		var fill := Color(0, 0, 0, 0)
		var sa := Color(0, 0, 0, 0); var sb := Color(0, 0, 0, 0)
		if it[0]: fill = BattleTheme.C_INTENT[0]; sa = BattleTheme.C_INTENT[0].lightened(0.25)
		if it[1]: fill = BattleTheme.C_INTENT[1] if not it[0] else fill.lerp(BattleTheme.C_INTENT[1], 0.5); sb = BattleTheme.C_INTENT[1].lightened(0.25)
		fill.a = BattleTheme.INTENT_FILL_A if (it[0] or it[1]) else 0.0
		sa.a = BattleTheme.INTENT_STRIPE_A if it[0] else 0.0
		sb.a = BattleTheme.INTENT_STRIPE_A if it[1] else 0.0
		var border := Color(0, 0, 0, 0)
		var dots := Color(0, 0, 0, 0)
		var bw := 0.07
		if m.get("me", false): border = BattleTheme.C_ME; border.a = 0.9; bw = 0.05
		if m.has("enemy"): border = BattleTheme.C_INTENT[mini(m["enemy"], 1)].lightened(0.2); border.a = 1.0; bw = 0.06
		if m.get("partner", false): dots = BattleTheme.C_PARTNER_PLAN; dots.a = 0.6
		if m.get("plan", false): dots = BattleTheme.C_PLAN; dots.a = 0.95; border = BattleTheme.C_PLAN; border.a = 0.9
		if m.get("pick", false):
			border = BattleTheme.C_PICK; border.a = 1.0; bw = 0.12
			if fill.a == 0.0: fill = BattleTheme.C_PICK; fill.a = BattleTheme.PICK_FILL_A
		mat.set_shader_parameter("fill", fill)
		mat.set_shader_parameter("stripe_a", sa)
		mat.set_shader_parameter("stripe_b", sb)
		mat.set_shader_parameter("dots", dots)
		mat.set_shader_parameter("border", border)
		mat.set_shader_parameter("border_w", bw)
		mi.set_meta("pick", m.get("pick", false))

func _process(dt: float) -> void:
	_t += dt
	var p := 0.5 + 0.5 * sin(_t * TAU / 1.4)     # 選べるマスだけ、ゆっくり明るさが波打つ(1 秒に 1 回より遅い)
	for t in _marks:
		var mi: MeshInstance3D = _marks[t]
		if mi.visible: mi.material_override.set_shader_parameter("pulse", p if mi.get_meta("pick", false) else 0.0)

# ---- 短い動き(どれも秒を返す。EV_MAX 以内) ----
func anim_move(who: int, to: Vector2i, dur: float) -> float:
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(dolls[who], "position", tile_world(to), dur)
	return dur

func anim_bump(who: int, dur: float) -> float:
	var base := dolls[who].position
	var tw := create_tween()
	tw.tween_property(dolls[who], "position", base + Vector3(0.12, 0, 0), dur * 0.25)
	tw.tween_property(dolls[who], "position", base - Vector3(0.12, 0, 0), dur * 0.5)
	tw.tween_property(dolls[who], "position", base, dur * 0.25)
	return dur

func anim_attack(who: int, enemy: int, dur: float) -> float:
	var a := dolls[who]; var base := a.position
	var toward := base.lerp(enemies[enemy].position, 0.25) + Vector3(0, C.HOP_H, 0)
	var tw := create_tween().set_trans(Tween.TRANS_QUAD)
	tw.tween_property(a, "position", toward, dur * 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_callback(anim_shake.bind(enemies[enemy], dur * 0.5))
	tw.tween_property(a, "position", base, dur * 0.6).set_ease(Tween.EASE_IN)
	return dur

func anim_shake(n: Node3D, dur: float) -> void:
	var base := n.position
	var tw := create_tween()
	for k in 3:
		tw.tween_property(n, "position", base + Vector3(0.08 * (1 if k % 2 == 0 else -1), 0, 0), dur / 4.0)
	tw.tween_property(n, "position", base, dur / 4.0)

func anim_enemy_down(enemy: int, dur: float) -> float:
	var n := enemies[enemy]
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector3(1.2, 0.05, 1.2), dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): n.visible = false)
	return dur

func anim_enemy_strike(enemy: int, dur: float) -> float:
	var n := enemies[enemy]; var base := n.position
	var tw := create_tween()
	tw.tween_property(n, "position", base + Vector3(0, C.HOP_H, 0.25), dur * 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position", base, dur * 0.6).set_ease(Tween.EASE_IN)
	return dur

func anim_player_hit(who: int, down: bool, dur: float) -> float:
	anim_shake(dolls[who], dur * 0.6)
	if down:
		create_tween().tween_property(dolls[who], "rotation:z", deg_to_rad(80), dur)
	return dur

# ---- 作る ----
func _obj_mat(glow: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = OBJ_SHADER
	m.set_shader_parameter("glow_gain", glow)
	m.set_shader_parameter("bands", C.SHADE_BANDS)
	m.set_shader_parameter("tint", Color.WHITE)
	return m

func _build_env() -> void:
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
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = C.SUN_COLOR; sun.light_energy = C.SUN_ENERGY
	sun.rotation_degrees = C.SUN_ROT; sun.shadow_enabled = false
	add_child(sun)

func _build_board() -> void:
	var quad := PlaneMesh.new(); quad.size = Vector2(C.MARK_SIZE, C.MARK_SIZE)
	for y in Data.BOARD_H:
		for x in Data.BOARD_W:
			var t := Vector2i(x, y)
			var tile := _model("board_paper" if (x + y) % 2 == 0 else "board_blue", false)
			tile.position = tile_world(t) - Vector3(0, C.TILE_TOP, 0)
			var mi := MeshInstance3D.new(); mi.mesh = quad
			var mat := ShaderMaterial.new(); mat.shader = MARK_SHADER
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = tile_world(t) + Vector3(0, 0.012, 0)
			mi.visible = false
			add_child(mi)
			_marks[t] = mi

func _build_ground() -> void:
	var g: Dictionary = C.GROUND
	var paper: Array[Transform3D] = []; var blue: Array[Transform3D] = []
	var hw := Data.BOARD_W / 2; var hh := Data.BOARD_H / 2
	for ix in range(g["x0"], g["x1"] + 1):
		for iz in range(g["z0"], g["z1"] + 1):
			if absi(ix) <= hw and absi(iz) <= hh: continue        # 盤の下はしかない
			var t := Transform3D(Basis(), Vector3(ix, g["y"] - C.TILE_TOP, iz))
			if (ix + iz) % 2 == 0: paper.append(t)
			else: blue.append(t)
	_many("board_paper", paper, _mat_ground)
	_many("board_blue", blue, _mat_ground)
	for p in C.PROPS:
		var n := _model(p["key"], false)
		n.position = p["pos"]; n.rotation_degrees.y = p["rot"]; n.scale = Vector3.ONE * p["s"]

func _model(key: String, glow: bool) -> Node3D:
	var path: String = C.MODEL_DIR + key + ".glb"
	var n: Node3D
	if ResourceLoader.exists(path):
		n = (load(path) as PackedScene).instantiate()
	else:
		push_warning("board_view: 無い物 " + path); n = Node3D.new()
	_set_mat(n, _mat_glow if glow else _mat_plain)
	add_child(n)
	return n

func _set_mat(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _set_mat(c, m)

func _many(key: String, ts: Array[Transform3D], mat: Material) -> void:
	var path: String = C.MODEL_DIR + key + ".glb"
	if ts.is_empty() or not ResourceLoader.exists(path): return
	var root: Node = (load(path) as PackedScene).instantiate()
	for mi in _meshes(root, Transform3D()):
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi[0]; mm.instance_count = ts.size()
		for i in ts.size(): mm.set_instance_transform(i, ts[i] * mi[1])
		var inst := MultiMeshInstance3D.new(); inst.multimesh = mm; inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
	root.free()

func _meshes(n: Node, xf: Transform3D) -> Array:
	var out := []
	var t := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and n.mesh: out.append([n.mesh, t])
	for c in n.get_children(): out.append_array(_meshes(c, t))
	return out

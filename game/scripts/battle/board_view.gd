extends SubViewport
class_name BoardView
## 戦いの盤(5 × 5)を 3D で描く。光(夕日の逆光・前からの月の光・ランタン)・ふちの光と 1 ドットの縁・足もとの影・ちり・
## 演出(入り・攻撃の手ごたえ・色がもどる・負けの夜)もここ。技の光の中身は SKILLVFXFORGE の書き出し(board_fx.gd)。
## HAKO の GLB(盤のマス・人形・敵・祭壇)をドット絵の大きさ(縦 360)に描く。
## 画面への出し方(空・ディザ)は shaders/battle_pixel.gdshader。置き方の数字は scripts/battle/board_config.gd。
## 画面の座標(BattleScreen の座標)⇔ マス の変換、マスの印、できごとの短い動き もここ。

const EnemyAI := preload("res://rules/enemy_ai.gd")
const C := preload("res://scripts/battle/board_config.gd")
const Data := preload("res://rules/data/battle_data.gd")
const OBJ_SHADER := preload("res://shaders/board_obj.gdshader")
const MARK_SHADER := preload("res://shaders/tile_mark.gdshader")
const SOFT_SHADER := preload("res://shaders/board_soft.gdshader")
const EDGE_SHADER := preload("res://shaders/board_edge.gdshader")

var cam: Camera3D
var dolls: Array[Node3D] = []     # 置き場所(position)。のびちぢみ・倒れるは中の body(_body())
var enemies: Array[Node3D] = []
var post: ShaderMaterial          # 画面への仕上げ(shaders/battle_pixel.gdshader)。BattleScreen が渡す。演出(色がもどる・ゆれ)はここへ
var _tiles: Array[Node3D] = []
var _altar_mat: ShaderMaterial
var _lamp: OmniLight3D
var _halo: MeshInstance3D
var _lamp_k := 1.0                # ランタンの明るさ(負けると小さく)
var _wave := 0.0; var _wave_len := 1.0; var _wave_from := 1.0; var _wave_to := 1.0
var _kick := 0.0
var _last_down := Vector2i(2, 2)   # 最後にたおした敵のマス(色がもどる所)
var _marks := {}                  # Vector2i → MeshInstance3D
var _center := C.BOARD_CENTER_DEFAULT
var _zoom := 1.0                  # 1 より大きいと盤が小さく見える(frustum を広げる)
var _mat_plain: ShaderMaterial
var _mat_glow: ShaderMaterial
var _mat_ground: ShaderMaterial
var _mat_tile_paper: ShaderMaterial
var _mat_tile_blue: ShaderMaterial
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
	_mat_tile_paper = _tile_mat(C.TILE_TINT_PAPER)
	_mat_tile_blue = _tile_mat(C.TILE_TINT_BLUE)
	_build_env()
	_build_ground()
	_build_board()
	_build_motes()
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

## 盤が area(画面の座標)に収まり、まん中に来るように、広さとずらしを決める。
## 見下ろしは CAM_PITCH_MIN(顔が見える)から始め、いちばん奥のマスの高さが min_tile(画面の座標)に届かなければ 2 度ずつ上げる
func frame(area: Rect2, screen: Vector2, min_tile: float = -1.0) -> void:
	if min_tile < 0.0: min_tile = BattleTheme.px(BattleTheme.TAP_MIN_PT) * screen.y / BattleTheme.BASE_H
	var pitch := C.CAM_PITCH_MIN
	while true:
		_place_cam(pitch)
		_fit_area(area, screen)
		if tile_min_size(Vector2i(0, 0), screen).y >= min_tile or pitch >= C.CAM_PITCH_MAX: break
		pitch = minf(pitch + 2.0, C.CAM_PITCH_MAX)

func _place_cam(pitch_deg: float) -> void:
	var dist := C.CAM_POS.distance_to(C.CAM_LOOK)
	var a := deg_to_rad(pitch_deg)
	cam.look_at_from_position(C.CAM_LOOK + Vector3(0, sin(a), cos(a)) * dist, C.CAM_LOOK, Vector3.UP)

func _fit_area(area: Rect2, screen: Vector2) -> void:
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
		var i := 0
		for p in s["players"]:
			var d := _actor(C.DOLL_KEYS[p["doll"]], C.RIM_DOLL, C.EDGE_DOLL, p["doll"] == "tomoshi", i)
			if p["doll"] == "tomoshi": _add_lantern(d)
			dolls.append(d); i += 1
		var kings := _king_roles(s["enemies"])
		for ki in s["enemies"].size():
			var e: Dictionary = s["enemies"][ki]
			var look := C.enemy_look(kings.get(ki, e["kind"]), EnemyAI.size_of(e))
			var a := _actor(look["key"], C.RIM_ENEMY, C.EDGE_ENEMY, true, i); i += 1
			(a.get_meta("mat") as ShaderMaterial).set_shader_parameter("tint", look["tint"])
			a.set_meta("look_scale", float(look["scale"]))
			if _king_mirror.has(ki): a.set_meta("mirror", true)
			enemies.append(a)
	for i in s["players"].size():
		var p: Dictionary = s["players"][i]
		var d := dolls[i]
		d.position = tile_world(p["pos"])
		d.rotation = Vector3(0, deg_to_rad(C.DOLL_ROT), 0)
		_set_down(d, p["hp"] <= 0)
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		enemies[k].position = enemy_world(e)
		enemies[k].rotation = Vector3(0, deg_to_rad(C.ENEMY_ROT), 0)
		var mir: bool = e.get("mirror", false) or enemies[k].get_meta("mirror", false)
		_body(enemies[k]).scale = Vector3(-1.0 if mir else 1.0, 1.0, 1.0) * _scale_of(enemies[k])
		_body(enemies[k]).rotation = Vector3(deg_to_rad(C.ACTOR_LEAN), 0, 0)
		enemies[k].visible = e["hp"] > 0
		var w: bool = e.get("winding", false) and e["hp"] > 0     # ねじを巻くターン:鍵が回り、足もとに印
		if w != enemies[k].get_meta("winding", false):
			enemies[k].set_meta("winding", w)
			wind_key(k, w)
			if w: fx_enemy("winding", k)
	_set_king_knots(s)
	if s.has("gears"):
		var cells := []
		for g in s["gears"]: cells.append(g["pos"])
		set_gear_tiles(cells)

## しっぽでつながる敵(ENEMIES の king。ねずみの王さま 3 体):x の順に 左 = 家来・まん中 = 王冠の王さま・右 = 家来
## (家来は GLB の kind + "_side"・左右反転。しっぽが王さまの方へ)。{敵の番号: GLB の kind}
func _king_roles(es: Array) -> Dictionary:
	_king_mirror.clear()
	var ks := []
	for k in es.size():
		if _is_king(es[k]): ks.append(k)
	if ks.size() < 2: return {}
	ks.sort_custom(func(a, b): return es[a]["pos"].x < es[b]["pos"].x)
	var out := {}
	for j in ks.size():
		var mid := ks.size() % 2 == 1 and j == ks.size() / 2
		var kind: String = es[ks[j]]["kind"]
		out[ks[j]] = kind if mid else kind + "_side"
		if not mid and j > ks.size() / 2: _king_mirror[ks[j]] = true
	return out

static func _is_king(e: Dictionary) -> bool:
	return Data.ENEMIES.get(e["kind"], {}).get("king", false)

var _king_mirror := {}
var _knots: Array[Node3D] = []

## しっぽでつながっている間:となりあう王さまの間に しっぽの結び目(rat_king_tail)を置く
func _set_king_knots(s: Dictionary) -> void:
	var tied: bool = s.get("tied", false)
	var ps := []
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if _is_king(e) and e["hp"] > 0: ps.append(enemy_world(e))
	ps.sort_custom(func(a, b): return a.x < b.x)
	var want := ps.size() - 1 if tied else 0
	while _knots.size() > maxi(want, 0): _knots.pop_back().queue_free()
	for j in maxi(want, 0):
		if j >= _knots.size():
			var n := _model(C.KING_TAIL_KEY, false)
			n.scale = Vector3.ONE * C.ACTOR_SCALE
			_knots.append(n)
		var a: Vector3 = ps[j]; var b: Vector3 = ps[j + 1]
		_knots[j].position = (a + b) * 0.5
		_knots[j].scale = Vector3(maxf(0.5, (b.x - a.x) * 0.5), 1.0, 1.0) * C.ACTOR_SCALE

func _set_down(d: Node3D, down: bool) -> void:
	var b := _body(d)
	b.rotation = Vector3(deg_to_rad(C.ACTOR_LEAN), 0, deg_to_rad(C.DOWN_TILT) if down else 0.0)
	b.scale = Vector3(1.0, C.DOWN_SQUASH if down else 1.0, 1.0) * _scale_of(d)
	d.set_meta("down", down)

## 敵の立つ所(2×2 の敵は 4 マスのまん中)
static func enemy_world(e: Dictionary) -> Vector3:
	var n := EnemyAI.size_of(e)
	return tile_world(e["pos"]) + Vector3(0.5, 0, 0.5) * float(n - 1)

## 敵が動く(とぶ・走る・歯車で流れる)
func anim_enemy_move(k: int, e: Dictionary, dur: float) -> float:
	if k >= enemies.size(): return 0.0
	if calm():
		enemies[k].position = enemy_world(e); return 0.0
	enemies[k].create_tween().tween_property(enemies[k], "position", enemy_world(e), dur)
	return dur

static func _body(n: Node3D) -> Node3D:
	return n.get_child(0)

## 体の大きさ(人形・敵の ACTOR_SCALE × 代わりの形の大きさ look_scale。のびちぢみの動きのあとも この大きさにもどす)
static func _scale_of(n: Node3D) -> float:
	return C.ACTOR_SCALE * float(n.get_meta("look_scale", 1.0))

## 「動きを減らす」の設定(設定の画面が作る。無ければ ふだんの動き)
static func calm() -> bool:
	return bool(Gfx.settings.get("reduce_motion", false))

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
		var sta := C.STRIPE_A_STRONG if bool(Gfx.settings.get("strong_marks", false)) else BattleTheme.INTENT_STRIPE_A   # 設定「予告の模様を濃く」
		sa.a = sta if it[0] else 0.0
		sb.a = sta if it[1] else 0.0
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
	var quiet := calm()
	# 選べるマスだけ、ゆっくり明るさが波打つ(2 秒で 1 回・幅 15 %。動きを減らす設定では止める:見直し #25)
	var p := 0.0 if quiet else 0.5 + 0.5 * sin(_t * TAU / 2.0)
	for t in _marks:
		var mi: MeshInstance3D = _marks[t]
		if mi.visible: mi.material_override.set_shader_parameter("pulse", p if mi.get_meta("pick", false) else 0.0)
	# 息をする(2 体はずらす)
	for n in dolls + enemies:
		if n.get_meta("down", false) or n.get_meta("busy", false) or not n.visible: continue
		var k := 0.0 if quiet else sin(_t * TAU / C.IDLE_SEC + n.get_meta("phase", 0.0))
		_body(n).scale = Vector3(1.0 - k * C.IDLE_BOB * 0.5, 1.0 + k * C.IDLE_BOB, 1.0 - k * C.IDLE_BOB * 0.5) * _scale_of(n)
	# ランタン:長さのちがう波を重ねた、ゆるい ゆらぎ(点滅でなく)
	if _lamp:
		var f := 0.0
		if not quiet:
			f = sin(_t * TAU / C.LANTERN_FLICKER_SEC.x) * 0.6 + sin(_t * TAU / C.LANTERN_FLICKER_SEC.y + 1.3) * 0.4
		var e := (1.0 + f * C.LANTERN_FLICKER) * _lamp_k
		_lamp.light_energy = C.LANTERN_ENERGY * e
		_halo.material_override.set_shader_parameter("strength", e)
	# 画面のゆれ(ドット)
	if post:
		if _kick > 0.0 and not quiet:
			_kick = maxf(0.0, _kick - dt)
			var a := C.CAM_KICK_PX * _kick / 0.2
			post.set_shader_parameter("shake_px", Vector2(randf_range(-a, a), randf_range(-a, a) * 0.5))
		else:
			_kick = 0.0
			post.set_shader_parameter("shake_px", Vector2.ZERO)

## 仕上げの数字を入れる(BattleScreen が post を渡したあとに呼ぶ)
func set_post(m: ShaderMaterial) -> void:
	post = m
	post.set_shader_parameter("horizon_glow", C.HORIZON_GLOW)
	post.set_shader_parameter("restore_sat", C.RESTORE_SAT)
	post.set_shader_parameter("restore_warm", C.RESTORE_WARM)
	post.set_shader_parameter("restore_steps", C.RESTORE_STEPS)
	post.set_shader_parameter("restore_levels_add", C.RESTORE_LEVELS_ADD)
	post.set_shader_parameter("restore_r", 0.0)
	post.set_shader_parameter("fade_out", 0.0)

# ---- 短い動き(どれも秒を返す。EV_MAX 以内) ----
## 戦いの始まり:マスが まん中から順に 下から上がり、人形と敵が すとんと立つ。秒を返す
func intro() -> float:
	var last := 0.0
	var quiet := calm()
	for n in _tiles:
		var base: Vector3 = n.get_meta("base")
		var dist := Vector2(base.x, base.z).length()
		var delay := 0.0 if quiet else dist * C.INTRO_STAGGER
		var dur := 0.01 if quiet else C.INTRO_TILE_SEC
		n.position = base - Vector3(0, C.INTRO_DROP, 0)
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(n, "position", base, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var mk: Node3D = n.get_meta("mark")      # 印もマスといっしょに上がる
		var mbase := mk.position
		mk.position = mbase - Vector3(0, C.INTRO_DROP, 0)
		var tm := create_tween()
		tm.tween_interval(delay)
		tm.tween_property(mk, "position", mbase, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		last = maxf(last, delay + dur)
	for n in dolls + enemies:
		var b := _body(n)
		var to := b.position
		b.position = to + Vector3(0, 1.4, 0)
		var tw := create_tween()
		tw.tween_interval(0.0 if quiet else last * 0.7)
		tw.tween_property(b, "position", to, 0.01 if quiet else 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if not quiet: tw.tween_callback(_squash.bind(n, 0.18))
	return last + 0.25

func anim_move(who: int, to: Vector2i, dur: float) -> float:
	var n := dolls[who]
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "position", tile_world(to), dur)
	if not calm():      # 小さく跳ねて歩く(人形らしく)
		var b := _body(n)
		var hop := create_tween()
		hop.tween_property(b, "position:y", 0.12, dur * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		hop.tween_property(b, "position:y", 0.0, dur * 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		hop.tween_callback(_squash.bind(n, 0.12))
	return dur

func anim_bump(who: int, dur: float) -> float:
	var base := dolls[who].position
	var tw := create_tween()
	tw.tween_property(dolls[who], "position", base + Vector3(0.12, 0, 0), dur * 0.25)
	tw.tween_property(dolls[who], "position", base - Vector3(0.12, 0, 0), dur * 0.5)
	tw.tween_property(dolls[who], "position", base, dur * 0.25)
	return dur

## 攻撃:予兆(しゃがむ)→ ヒット(前へ 0.4 マス)+ 止め → 余韻(もどる)(見直し #14)
func anim_attack(who: int, enemy: int, _dur: float = 0.0, combo := false) -> float:
	var a := dolls[who]; var base := a.position; var b := _body(a)
	var target := enemies[enemy]
	var toward := base + (target.position - base).normalized() * C.ATK_REACH
	a.set_meta("busy", true)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3(1.06, C.ATK_SQUAT, 1.06) * _scale_of(a), C.ATK_WIND).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(a, "position", toward + Vector3(0, C.HOP_H * 0.5, 0), C.ATK_HIT).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b, "scale", Vector3(0.94, 1.08, 0.94) * _scale_of(a), C.ATK_HIT)
	tw.tween_callback(func(): flash_hit(target); anim_shake(target, C.ATK_BACK); kick(0.12); vfx("combo" if combo else "sew", target.position, target.position - base))
	tw.tween_interval(C.ATK_STOP)
	tw.tween_property(a, "position", base, C.ATK_BACK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(b, "scale", Vector3.ONE * _scale_of(a), C.ATK_BACK)
	tw.tween_callback(func(): a.set_meta("busy", false))
	return C.ATK_WIND + C.ATK_HIT + C.ATK_STOP + C.ATK_BACK

func anim_shake(n: Node3D, dur: float) -> void:
	var base := n.position
	var amp := 0.03 if calm() else 0.08
	var tw := create_tween()
	for k in 3:
		tw.tween_property(n, "position", base + Vector3(amp * (1 if k % 2 == 0 else -1), 0, 0), dur / 4.0)
	tw.tween_property(n, "position", base, dur / 4.0)

## 当たった物を一瞬 紙の色に明るく
func flash_hit(n: Node3D) -> void:
	var m: ShaderMaterial = n.get_meta("mat")
	var tw := create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("hit", v), C.HIT_FLASH * (0.5 if calm() else 1.0), 0.0, C.HIT_FLASH_SEC)

## 着地の つぶれ(のびちぢみ)
func _squash(n: Node3D, dur: float) -> void:
	var b := _body(n)
	n.set_meta("busy", true)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3(1.12, 0.86, 1.12) * _scale_of(n), dur * 0.35)
	tw.tween_property(b, "scale", Vector3.ONE * _scale_of(n), dur * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): n.set_meta("busy", false))

## 画面を少しゆらす(秒)。動きを減らす設定では ゆらさない
func kick(sec: float) -> void:
	_kick = maxf(_kick, sec)

func anim_enemy_down(enemy: int, dur: float) -> float:
	var n := enemies[enemy]; var b := _body(n)
	_last_down = Vector2i(roundi(n.position.x + (Data.BOARD_W - 1) * 0.5), roundi(n.position.z + (Data.BOARD_H - 1) * 0.5))
	n.set_meta("busy", true)
	flash_hit(n)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3(1.25, 0.05, 1.25) * _scale_of(n), dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): n.visible = false; n.set_meta("busy", false))
	return dur

func anim_enemy_strike(enemy: int, dur: float) -> float:
	var n := enemies[enemy]; var base := n.position; var b := _body(n)
	n.set_meta("busy", true)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3(1.08, 0.88, 1.08) * _scale_of(n), dur * 0.25)
	tw.tween_property(n, "position", base + Vector3(0, C.HOP_H, 0.3), dur * 0.3).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b, "scale", Vector3.ONE * _scale_of(n), dur * 0.3)
	tw.tween_callback(kick.bind(0.2))
	tw.tween_property(n, "position", base, dur * 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): n.set_meta("busy", false))
	return dur

func anim_player_hit(who: int, down: bool, dur: float) -> float:
	var d := dolls[who]
	flash_hit(d)
	anim_shake(d, dur * 0.6)
	if down:     # 布がしぼむ(高さ 1 → 0.6)と、横に倒れる(見直し #24)
		var b := _body(d)
		d.set_meta("down", true)
		var tw := create_tween().set_parallel()
		tw.tween_property(b, "scale", Vector3(1.1, C.DOWN_SQUASH, 1.1) * _scale_of(d), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "rotation:z", deg_to_rad(C.DOWN_TILT), dur).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return dur

# ---- 勝ち負けの演出 ----
## 色がもどる:最後にたおした敵のマス(無ければ まん中)から、1 マス 0.12 秒で外へ。景色まで RESTORE_SEC。祭壇は灰 → 金。秒を返す
func restore_colors(from: Vector2i = Vector2i(-1, -1)) -> float:
	if post == null: return 0.0
	if from.x < 0: from = _last_down
	var scr := Vector2(size)
	var c := cam.unproject_position(tile_world(from)) / scr
	post.set_shader_parameter("restore_center", c)
	var aspect := scr.x / scr.y
	# 盤のいちばん遠いすみまでの きょり(画面の高さ = 1)→ 景色まで(画面のいちばん遠いすみ)
	var far_board := 0.0
	for t in [Vector2i(0, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(4, 4)]:
		var q := cam.unproject_position(tile_world(t)) / scr
		far_board = maxf(far_board, ((q - c) * Vector2(aspect, 1.0)).length())
	var far_all := 0.0
	for q in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		far_all = maxf(far_all, ((q - c) * Vector2(aspect, 1.0)).length())
	var tiles := 0
	for t in [Vector2i(0, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(4, 4)]:
		tiles = maxi(tiles, maxi(absi(t.x - from.x), absi(t.y - from.y)))
	var t_board := maxf(0.1, tiles * C.RESTORE_TILE_SEC)
	var quiet := calm()
	var tw := create_tween()
	if quiet:      # 動きを減らす:1 回で もどる
		tw.tween_method(func(v): post.set_shader_parameter("restore_r", v), far_all * 1.05, far_all * 1.05, 0.01)
	else:
		tw.tween_method(func(v): post.set_shader_parameter("restore_r", v), 0.01, far_board, t_board)
		tw.tween_method(func(v): post.set_shader_parameter("restore_r", v), far_board, far_all * 1.05, maxf(0.1, C.RESTORE_SEC - t_board))
	vfx("restore", tile_world(from))
	if _altar_mat:
		create_tween().tween_method(func(v): _altar_mat.set_shader_parameter("tint", v), Color.WHITE, C.ALTAR_GOLD, 0.01 if quiet else C.RESTORE_SEC)
	_lamp_k = 1.25
	return 0.02 if quiet else C.RESTORE_SEC

## 負け:夜になる(色がぬけて暗く)。ランタンの火だけ小さく残る。秒を返す
func night_falls() -> float:
	var sec := 0.01 if calm() else 1.0
	if post:
		create_tween().tween_method(func(v): post.set_shader_parameter("fade_out", v), 0.0, 0.62, sec)
	create_tween().tween_method(func(v): _lamp_k = v, 1.0, 0.45, sec)
	return sec

## 技の光(SKILLVFXFORGE の書き出し)を出す。無ければ何もしない。秒を返す
func vfx(name: String, at: Vector3, dir := Vector3.RIGHT) -> float:
	return BoardFx.play(self, name, at, dir)

## 灯す:人形の足もとに
func fx_doll(name: String, who: int) -> void:
	if who < dolls.size(): vfx(name, dolls[who].position)

## 照らす・敵の一撃:マスの上に(予告のマス)
## 敵の足もとに出す(ねじ巻き中の印など。大きな敵は enemy_world のまん中)
func fx_enemy(name: String, idx: int) -> void:
	if idx >= 0 and idx < enemies.size(): vfx(name, enemies[idx].position)

func fx_tiles(name: String, tiles: Array) -> void:
	for t in tiles: vfx(name, tile_world(t))

# ---- 作る ----
func _tile_mat(tint: Color) -> ShaderMaterial:
	var m := _obj_mat(0.0)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("sat", C.TILE_SAT)
	return m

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
	var fill := DirectionalLight3D.new()      # 前からのうすい月の光(顔が読めるように)
	fill.light_color = C.FILL_COLOR; fill.light_energy = C.FILL_ENERGY
	fill.rotation_degrees = C.FILL_ROT; fill.shadow_enabled = false
	add_child(fill)

func _build_board() -> void:
	var quad := PlaneMesh.new(); quad.size = Vector2(C.MARK_SIZE, C.MARK_SIZE)
	for y in Data.BOARD_H:
		for x in Data.BOARD_W:
			var t := Vector2i(x, y)
			var paper := (x + y) % 2 == 0
			var tile := _model("board_paper" if paper else "board_blue", false)
			_set_mat(tile, _mat_tile_paper if paper else _mat_tile_blue)
			tile.position = tile_world(t) - Vector3(0, C.TILE_TOP, 0)
			tile.set_meta("base", tile.position)
			_tiles.append(tile)
			var mi := MeshInstance3D.new(); mi.mesh = quad
			var mat := ShaderMaterial.new(); mat.shader = MARK_SHADER
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = tile_world(t) + Vector3(0, 0.012, 0)
			mi.visible = false
			add_child(mi)
			_marks[t] = mi
			tile.set_meta("mark", mi)

## 歯車のマス(2 章):cells のマスを 歯車のマスの形に入れかえる(色は 青いマスと同じ)。何回呼んでもよい
func set_gear_tiles(cells: Array) -> void:
	for t in cells:
		var i: int = t.y * Data.BOARD_W + t.x
		if i < 0 or i >= _tiles.size() or _tiles[i].has_meta("gear"): continue
		var old: Node3D = _tiles[i]
		var g := _model(C.GEAR_TILE, false)
		_set_mat(g, _mat_tile_blue)
		g.position = old.position; g.set_meta("base", old.get_meta("base")); g.set_meta("mark", old.get_meta("mark")); g.set_meta("gear", true)
		old.queue_free()
		_tiles[i] = g

## ぜんまい将軍の ねじを巻く:せなかの 鍵を ゆっくり回す(on = false で止める)。ねじ巻き中の印の光は fx_tiles("winding", …)
func wind_key(enemy_idx: int, on: bool) -> void:
	if enemy_idx < 0 or enemy_idx >= enemies.size(): return
	var key := _find_part(_body(enemies[enemy_idx]), C.GENERAL_KEY_PART)
	if key == null: return
	var pv: Node3D = key.get_parent()
	if not key.has_meta("pivot"):       # 鍵の軸(x = 0・y = GENERAL_KEY_Y の前後の線)を 回す軸にする
		pv = Node3D.new(); pv.position = Vector3(0, C.GENERAL_KEY_Y, 0)
		key.get_parent().add_child(pv)
		key.reparent(pv, false); key.position -= Vector3(0, C.GENERAL_KEY_Y, 0)
		key.set_meta("pivot", true)
	if pv.has_meta("tw"): (pv.get_meta("tw") as Tween).kill()
	if not on: return
	var tw := create_tween().set_loops()
	tw.tween_property(pv, "rotation:z", TAU, C.GENERAL_KEY_SEC).as_relative()
	pv.set_meta("tw", tw)

func _find_part(n: Node, name: String) -> Node3D:
	if n is MeshInstance3D and n.name == name: return n
	for c in n.get_children():
		var r := _find_part(c, name)
		if r: return r
	return null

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
		if p["key"] == "altar":     # 祭壇だけ自分の色(色がもどると金)
			_altar_mat = _mat_plain.duplicate(); _set_mat(n, _altar_mat)

## 人形・敵:置き場所(この Node3D)→ 中の body(GLB・のびちぢみ・倒れる)と 足もとの影。色は 1 体ずつ(当たると明るく)
func _actor(key: String, rim: Color, edge: Color, glow: bool, idx: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var n := _model(key, glow)
	remove_child(n); root.add_child(n)
	n.scale = Vector3.ONE * C.ACTOR_SCALE
	n.rotation.x = deg_to_rad(C.ACTOR_LEAN)
	var m: ShaderMaterial = (_mat_glow if glow else _mat_plain).duplicate()
	m.set_shader_parameter("rim_color", rim * C.RIM_GAIN)
	m.set_shader_parameter("rim_power", C.RIM_POWER)
	m.set_shader_parameter("lift", C.ACTOR_LIFT)
	var e := ShaderMaterial.new(); e.shader = EDGE_SHADER
	e.set_shader_parameter("color", edge); e.set_shader_parameter("width", C.EDGE_W)
	m.next_pass = e
	_set_mat(n, m)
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

func _add_lantern(d: Node3D) -> void:
	var b := _body(d)
	_lamp = OmniLight3D.new()
	_lamp.light_color = C.LANTERN_COLOR; _lamp.light_energy = C.LANTERN_ENERGY
	_lamp.omni_range = C.LANTERN_RANGE; _lamp.position = C.LANTERN_OFFSET
	b.add_child(_lamp)
	_halo = MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2.ONE * C.HALO_SIZE
	_halo.mesh = q
	var hm := ShaderMaterial.new(); hm.shader = SOFT_SHADER
	hm.set_shader_parameter("mode", 1)
	hm.set_shader_parameter("color", Color(C.LANTERN_COLOR, C.HALO_A))
	_halo.material_override = hm
	_halo.position = C.LANTERN_OFFSET
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(_halo)

## 空気の中の ちり(古い紙の粉)。ゆっくり上へ
func _build_motes() -> void:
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
	add_child(p)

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

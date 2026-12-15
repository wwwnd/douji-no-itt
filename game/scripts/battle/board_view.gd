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
const Anim := preload("res://scripts/battle/board_anim.gd")
const Build := preload("res://scripts/battle/board_build.gd")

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
var heads: Array[Vector3] = []    # 敵の形の上の すみ(世界の点)。動く敵は奥の列に来たときの点。frame() が頭が切れない広さにする
var _zoom := 1.0                  # 1 より大きいと盤が小さく見える(frustum を広げる)
var _mat_plain: ShaderMaterial
var _mat_glow: ShaderMaterial
var _mat_ground: ShaderMaterial
var _mat_tile_paper: ShaderMaterial
var _mat_tile_blue: ShaderMaterial
var _t := 0.0
var _post_vp: SubViewport         # 仕上げを描く所(set_post)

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
	_mat_tile_paper = _tile_mat(C.TILE_TINT_PAPER, C.TILE_FLAT_PAPER)
	_mat_tile_blue = _tile_mat(C.TILE_TINT_BLUE, C.TILE_FLAT_BLUE)
	_build_env()
	_build_ground()
	_build_board()
	_build_motes()
	Build._build_edge_masks(self)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	add_child(cam)
	cam.look_at_from_position(C.CAM_POS, C.CAM_LOOK, Vector3.UP)
	_apply_frustum()

## 画面の形に合わせる。real_h = 窓の本当の縦のドット数。1 ドットが画面の 整数 k ドットになるよう、縦を PIX_H に近い real_h / k に(半端な倍率だとドットが ふぞろい)
func fit(aspect: float, real_h: int = 0) -> void:
	var h := C.PIX_H
	if real_h > 0:
		var k := maxi(C.DOT_MIN, int(round(float(real_h) / C.PIX_H)))
		while ceil(float(real_h) / k) > C.PIX_MAX: k += 1
		h = int(ceil(float(real_h) / k))
	size = Vector2i(maxi(16, int(round(h * aspect))), h)
	if _post_vp: _post_vp.size = size
	_apply_frustum()

## 盤が area(画面の座標)に収まり、まん中に来るように、広さとずらしを決める。敵の頭(heads)は head_top(画面の座標)より下、
## 上の帯の物(blocks:画面の四角)の真下に来る頭は その物より下に(スマホで奥の敵が見切れない・上の帯に隠れない)。
## 見下ろしは CAM_PITCH_MIN(顔が見える)から始め、いちばん奥のマスの高さが min_tile(画面の座標)に届かなければ 2 度ずつ上げる
func frame(area: Rect2, screen: Vector2, min_tile: float = -1.0, head_top: float = -1.0, blocks: Array = []) -> void:
	if min_tile < 0.0: min_tile = BattleTheme.px(BattleTheme.TAP_MIN_PT) * screen.y / BattleTheme.BASE_H
	var pitch := C.CAM_PITCH_MIN
	var best := pitch; var best_h := -1.0
	while true:
		_place_cam(pitch)
		_fit_area(area, screen, head_top, blocks)
		var th := tile_min_size(Vector2i(0, 0), screen).y
		if th >= min_tile: return
		if th > best_h: best_h = th; best = pitch
		if pitch >= C.CAM_PITCH_MAX: break
		pitch = minf(pitch + 2.0, C.CAM_PITCH_MAX)
	_place_cam(best)       # どの角度でも届かない:いちばん大きく見える角度
	_fit_area(area, screen, head_top, blocks)

func _place_cam(pitch_deg: float) -> void:
	var dist := C.CAM_POS.distance_to(C.CAM_LOOK)
	var a := deg_to_rad(pitch_deg)
	cam.look_at_from_position(C.CAM_LOOK + Vector3(0, sin(a), cos(a)) * dist, C.CAM_LOOK, Vector3.UP)

func _fit_area(area: Rect2, screen: Vector2, head_top: float = -1.0, blocks: Array = []) -> void:
	_zoom = 1.0
	_center = area.get_center() / screen
	_apply_frustum()
	for k in 6:
		var r := _fit_rect(screen, area.position.y, head_top, blocks)
		_zoom *= maxf(r.size.x / area.size.x, r.size.y / area.size.y)
		_apply_frustum()
		r = _fit_rect(screen, area.position.y, head_top, blocks)
		_center += (area.get_center() - r.get_center()) / screen
		_apply_frustum()

## 収める四角:盤 + 敵の頭(頭は 盤の置き場所の上 area_top から、head_top か 真上の物の下 までは はみ出してよい。head_top < 0 は頭を見ない)
func _fit_rect(screen: Vector2, area_top: float, head_top: float, blocks: Array) -> Rect2:
	var r := board_rect(screen)
	if head_top < 0.0: return r
	for p in heads:
		var sp := to_screen(p, screen)
		var limit := head_top
		for b in blocks:
			if sp.x >= (b as Rect2).position.x and sp.x <= (b as Rect2).end.x: limit = maxf(limit, (b as Rect2).end.y)
		var y := sp.y + area_top - limit
		if y < r.position.y: r = Rect2(r.position.x, y, r.size.x, r.end.y - y)
	return r

## 敵の形の上の すみを覚える(set_state で敵を作ったとき)。動く敵(move)は奥の列に来ても切れないよう奥の列の点も。変わったら true
func _measure_heads(s: Dictionary) -> bool:
	var pts: Array[Vector3] = []
	var back_z := tile_world(Vector2i(0, 0)).z
	for k in enemies.size():
		var e: Dictionary = s["enemies"][k]
		var mover: bool = Data.ENEMIES.get(e["kind"], {}).has("move")
		for n in _mesh_nodes(enemies[k]):
			var vi := n as VisualInstance3D
			var bb := vi.get_aabb()
			var xf := enemies[k].transform * _body(enemies[k]).transform
			var rel := _rel_xform(vi, enemies[k])
			for i in 8:
				var p := xf * rel * bb.get_endpoint(i)
				if p.y < C.TILE_TOP + 0.3: continue
				pts.append(p)
				if mover: pts.append(Vector3(p.x, p.y, p.z - enemies[k].position.z + back_z))
	var changed := pts.size() != heads.size()
	heads = pts
	return changed

static func _mesh_nodes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D: out.append(n)
	for c in n.get_children(): out += _mesh_nodes(c)
	return out

## 体(_body)から見た 形の置き方(木の中の transform を かけ合わせる。木の外でも使える)
static func _rel_xform(n: Node3D, actor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != _body(actor):
		if cur is Node3D: xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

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
## 置く。敵をはじめて作ったときに頭の高さが変わったら true(BattleScreen が置き方をやり直す)
func set_state(s: Dictionary) -> bool:
	var made := dolls.is_empty()
	if dolls.is_empty():
		var i := 0
		for p in s["players"]:
			var d := _actor(C.doll_key(p["doll"], int(p.get("look", 0))), C.RIM_DOLL, C.EDGE_DOLL, p["doll"] == "tomoshi", i)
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
	return made and _measure_heads(s)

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
## 仕上げ(shaders/battle_pixel.gdshader)を、盤と同じドットの大きさの絵に描いて返す。仕上げの色は 1 ドットの中で同じなので、
## 画面の大きさで描くのと同じ絵になり、描く数は 1 / k²(k = 1 ドットが画面の何ドットか)。画面は最近点で のばして出すだけ
func set_post(m: ShaderMaterial) -> Texture2D:
	post = m
	_post_vp = SubViewport.new(); _post_vp.disable_3d = true
	_post_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_post_vp.size = size
	var r := TextureRect.new(); r.texture = get_texture(); r.material = m
	r.stretch_mode = TextureRect.STRETCH_SCALE; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_vp.add_child(r)
	add_child(_post_vp)
	post.set_shader_parameter("horizon_glow", C.HORIZON_GLOW)
	post.set_shader_parameter("restore_sat", C.RESTORE_SAT)
	post.set_shader_parameter("restore_warm", C.RESTORE_WARM)
	post.set_shader_parameter("exposure", C.EXPOSURE); post.set_shader_parameter("gamma", C.GAMMA)
	post.set_shader_parameter("mud", Vector3(C.MUD.r, C.MUD.g, C.MUD.b)); post.set_shader_parameter("restore_gain", C.RESTORE_GAIN)
	post.set_shader_parameter("restore_steps", C.RESTORE_STEPS)
	post.set_shader_parameter("restore_levels_add", C.RESTORE_LEVELS_ADD)
	post.set_shader_parameter("restore_r", 0.0)
	post.set_shader_parameter("fade_out", 0.0)
	post.set_shader_parameter("edge_doll", _fogged(C.EDGE_DOLL)); post.set_shader_parameter("edge_enemy", _fogged(C.EDGE_ENEMY))
	return _post_vp.get_texture()

## 縁の色に、盤の物と同じ霧(カメラから盤のまん中までの きょり)をかけた色(仕上げは 3D を描いた後の色に縁を足すので)
static func _fogged(c: Color) -> Vector3:
	var f := 1.0 - exp(-C.CAM_POS.distance_to(C.CAM_LOOK) * C.FOG_DENSITY)
	var lin := c.srgb_to_linear().lerp(C.FOG_COLOR.srgb_to_linear(), f).linear_to_srgb()
	return Vector3(lin.r, lin.g, lin.b)

# ---- 短い動き・勝ち負けの演出・技の光(board_anim.gd)----
func intro() -> float: return Anim.intro(self)
func anim_move(who: int, to: Vector2i, dur: float) -> float: return Anim.anim_move(self, who, to, dur)
func anim_bump(who: int, dur: float) -> float: return Anim.anim_bump(self, who, dur)
func anim_attack(who: int, enemy: int, _dur: float = 0.0, combo := false) -> float: return Anim.anim_attack(self, who, enemy, _dur, combo)
func _squash(n: Node3D, dur: float) -> void: Anim._squash(self, n, dur)
func kick(sec: float) -> void: Anim.kick(self, sec)
func anim_enemy_down(enemy: int, dur: float) -> float: return Anim.anim_enemy_down(self, enemy, dur)
func anim_enemy_strike(enemy: int, dur: float) -> float: return Anim.anim_enemy_strike(self, enemy, dur)
func anim_player_hit(who: int, down: bool, dur: float) -> float: return Anim.anim_player_hit(self, who, down, dur)
func restore_colors(from: Vector2i = Vector2i(-1, -1)) -> float: return Anim.restore_colors(self, from)
func night_falls() -> float: return Anim.night_falls(self)
func vfx(name: String, at: Vector3, dir := Vector3.RIGHT) -> float: return Anim.vfx(self, name, at, dir)
func fx_doll(name: String, who: int) -> void: Anim.fx_doll(self, name, who)
func fx_enemy(name: String, idx: int) -> void: Anim.fx_enemy(self, name, idx)
func fx_tiles(name: String, tiles: Array) -> void: Anim.fx_tiles(self, name, tiles)

# ---- 作る(景色・マス・人形と敵の形)(board_build.gd)----
func _tile_mat(tint: Color, flat: Array = []) -> ShaderMaterial: return Build._tile_mat(self, tint, flat)
func _obj_mat(glow: float) -> ShaderMaterial: return Build._obj_mat(self, glow)
func _build_env() -> void: Build._build_env(self)
func _build_board() -> void: Build._build_board(self)
func set_gear_tiles(cells: Array) -> void: Build.set_gear_tiles(self, cells)
func wind_key(enemy_idx: int, on: bool) -> void: Build.wind_key(self, enemy_idx, on)
func _build_ground() -> void: Build._build_ground(self)
func _actor(key: String, rim: Color, edge: Color, glow: bool, idx: int) -> Node3D: return Build._actor(self, key, rim, edge, glow, idx)
func _add_lantern(d: Node3D) -> void: Build._add_lantern(self, d)
func _build_motes() -> void: Build._build_motes(self)
func _model(key: String, glow: bool) -> Node3D: return Build._model(self, key, glow)
func _set_mat(n: Node, m: Material) -> void: Build._set_mat(self, n, m)
func _meshes(n: Node, xf: Transform3D) -> Array: return Build._meshes(self, n, xf)


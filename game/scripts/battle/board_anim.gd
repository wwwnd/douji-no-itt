# 盤の短い動き(どれも秒を返す。EV_MAX 以内)・勝ち負けの演出(色がもどる・夜)・技の光(vfx)。bv = 盤(BoardView)。数字は board_config.gd(C)
extends RefCounted

const C := preload("res://scripts/battle/board_config.gd")
const Data := preload("res://rules/data/battle_data.gd")

# ---- 短い動き(どれも秒を返す。EV_MAX 以内) ----
## 戦いの始まり:マスが まん中から順に 下から上がり、人形と敵が すとんと立つ。秒を返す
static func intro(bv: BoardView) -> float:
	var last := 0.0
	var quiet := bv.calm()
	for n in bv._tiles:
		var base: Vector3 = n.get_meta("base")
		var dist := Vector2(base.x, base.z).length()
		var delay := 0.0 if quiet else dist * C.INTRO_STAGGER
		var dur := 0.01 if quiet else C.INTRO_TILE_SEC
		n.position = base - Vector3(0, C.INTRO_DROP, 0)
		var tw := bv.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(n, "position", base, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var mk: Node3D = n.get_meta("mark")      # 印もマスといっしょに上がる
		var mbase := mk.position
		mk.position = mbase - Vector3(0, C.INTRO_DROP, 0)
		var tm := bv.create_tween()
		tm.tween_interval(delay)
		tm.tween_property(mk, "position", mbase, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		last = maxf(last, delay + dur)
	for n in bv.dolls + bv.enemies:
		var b := bv._body(n)
		var to := b.position
		b.position = to + Vector3(0, 1.4, 0)
		var tw := bv.create_tween()
		tw.tween_interval(0.0 if quiet else last * 0.7)
		tw.tween_property(b, "position", to, 0.01 if quiet else 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if not quiet: tw.tween_callback(bv._squash.bind(n, 0.18))
	return last + 0.25

static func anim_move(bv: BoardView, who: int, to: Vector2i, dur: float) -> float:
	var n := bv.dolls[who]
	var tw := bv.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "position", bv.tile_world(to), dur)
	if not bv.calm():      # 小さく跳ねて歩く(人形らしく)
		var b := bv._body(n)
		var hop := bv.create_tween()
		hop.tween_property(b, "position:y", 0.12, dur * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		hop.tween_property(b, "position:y", 0.0, dur * 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		hop.tween_callback(bv._squash.bind(n, 0.12))
	return dur

static func anim_bump(bv: BoardView, who: int, dur: float) -> float:
	var base := bv.dolls[who].position
	var tw := bv.create_tween()
	tw.tween_property(bv.dolls[who], "position", base + Vector3(0.12, 0, 0), dur * 0.25)
	tw.tween_property(bv.dolls[who], "position", base - Vector3(0.12, 0, 0), dur * 0.5)
	tw.tween_property(bv.dolls[who], "position", base, dur * 0.25)
	return dur

## 攻撃:予兆(しゃがむ)→ ヒット(前へ 0.4 マス)+ 止め → 余韻(もどる)(見直し #14)
static func anim_attack(bv: BoardView, who: int, enemy: int, _dur: float = 0.0, combo := false) -> float:
	var a := bv.dolls[who]; var base := a.position; var b := bv._body(a)
	var target := bv.enemies[enemy]
	var toward := base + (target.position - base).normalized() * C.ATK_REACH
	a.set_meta("busy", true)
	var tw := bv.create_tween()
	tw.tween_property(b, "scale", Vector3(1.06, C.ATK_SQUAT, 1.06) * bv._scale_of(a), C.ATK_WIND).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(a, "position", toward + Vector3(0, C.HOP_H * 0.5, 0), C.ATK_HIT).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b, "scale", Vector3(0.94, 1.08, 0.94) * bv._scale_of(a), C.ATK_HIT)
	tw.tween_callback(func(): flash_hit(bv, target); anim_shake(bv, target, C.ATK_BACK); kick(bv, 0.12); vfx(bv, "combo" if combo else "sew", target.position, target.position - base))
	tw.tween_interval(C.ATK_STOP)
	tw.tween_property(a, "position", base, C.ATK_BACK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(b, "scale", Vector3.ONE * bv._scale_of(a), C.ATK_BACK)
	tw.tween_callback(func(): a.set_meta("busy", false))
	return C.ATK_WIND + C.ATK_HIT + C.ATK_STOP + C.ATK_BACK

static func anim_shake(bv: BoardView, n: Node3D, dur: float) -> void:
	var base := n.position
	var amp := 0.03 if bv.calm() else 0.08
	var tw := bv.create_tween()
	for k in 3:
		tw.tween_property(n, "position", base + Vector3(amp * (1 if k % 2 == 0 else -1), 0, 0), dur / 4.0)
	tw.tween_property(n, "position", base, dur / 4.0)

## 当たった物を一瞬 紙の色に明るく
static func flash_hit(bv: BoardView, n: Node3D) -> void:
	var m: ShaderMaterial = n.get_meta("mat")
	var tw := bv.create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("hit", v), C.HIT_FLASH * (0.5 if bv.calm() else 1.0), 0.0, C.HIT_FLASH_SEC)

## 着地の つぶれ(のびちぢみ)
static func _squash(bv: BoardView, n: Node3D, dur: float) -> void:
	var b := bv._body(n)
	n.set_meta("busy", true)
	var tw := bv.create_tween()
	tw.tween_property(b, "scale", Vector3(1.12, 0.86, 1.12) * bv._scale_of(n), dur * 0.35)
	tw.tween_property(b, "scale", Vector3.ONE * bv._scale_of(n), dur * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): n.set_meta("busy", false))

## 画面を少しゆらす(秒)。動きを減らす設定では ゆらさない
static func kick(bv: BoardView, sec: float) -> void:
	bv._kick = maxf(bv._kick, sec)

static func anim_enemy_down(bv: BoardView, enemy: int, dur: float) -> float:
	var n := bv.enemies[enemy]; var b := bv._body(n)
	bv._last_down = Vector2i(roundi(n.position.x + (Data.BOARD_W - 1) * 0.5), roundi(n.position.z + (Data.BOARD_H - 1) * 0.5))
	n.set_meta("busy", true)
	flash_hit(bv, n)
	var tw := bv.create_tween()
	tw.tween_property(b, "scale", Vector3(1.25, 0.05, 1.25) * bv._scale_of(n), dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): n.visible = false; n.set_meta("busy", false))
	return dur

static func anim_enemy_strike(bv: BoardView, enemy: int, dur: float) -> float:
	var n := bv.enemies[enemy]; var base := n.position; var b := bv._body(n)
	n.set_meta("busy", true)
	var tw := bv.create_tween()
	tw.tween_property(b, "scale", Vector3(1.08, 0.88, 1.08) * bv._scale_of(n), dur * 0.25)
	tw.tween_property(n, "position", base + Vector3(0, C.HOP_H, 0.3), dur * 0.3).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b, "scale", Vector3.ONE * bv._scale_of(n), dur * 0.3)
	tw.tween_callback(bv.kick.bind(0.2))
	tw.tween_property(n, "position", base, dur * 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): n.set_meta("busy", false))
	return dur

static func anim_player_hit(bv: BoardView, who: int, down: bool, dur: float) -> float:
	var d := bv.dolls[who]
	flash_hit(bv, d)
	anim_shake(bv, d, dur * 0.6)
	if down:     # 布がしぼむ(高さ 1 → 0.6)と、横に倒れる(見直し #24)
		var b := bv._body(d)
		d.set_meta("down", true)
		var tw := bv.create_tween().set_parallel()
		tw.tween_property(b, "scale", Vector3(1.1, C.DOWN_SQUASH, 1.1) * bv._scale_of(d), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "rotation:z", deg_to_rad(C.DOWN_TILT), dur).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return dur

# ---- 勝ち負けの演出 ----
## 色がもどる:最後にたおした敵のマス(無ければ まん中)から、1 マス 0.12 秒で外へ。景色まで RESTORE_SEC。祭壇は灰 → 金。秒を返す
static func restore_colors(bv: BoardView, from: Vector2i = Vector2i(-1, -1)) -> float:
	if bv.post == null: return 0.0
	if from.x < 0: from = bv._last_down
	var scr := Vector2(bv.size)
	var c := bv.cam.unproject_position(bv.tile_world(from)) / scr
	bv.post.set_shader_parameter("restore_center", c)
	var aspect := scr.x / scr.y
	# 盤のいちばん遠いすみまでの きょり(画面の高さ = 1)→ 景色まで(画面のいちばん遠いすみ)
	var far_board := 0.0
	for t in [Vector2i(0, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(4, 4)]:
		var q := bv.cam.unproject_position(bv.tile_world(t)) / scr
		far_board = maxf(far_board, ((q - c) * Vector2(aspect, 1.0)).length())
	var far_all := 0.0
	for q in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		far_all = maxf(far_all, ((q - c) * Vector2(aspect, 1.0)).length())
	var tiles := 0
	for t in [Vector2i(0, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(4, 4)]:
		tiles = maxi(tiles, maxi(absi(t.x - from.x), absi(t.y - from.y)))
	var t_board := maxf(0.1, tiles * C.RESTORE_TILE_SEC)
	var quiet := bv.calm()
	var tw := bv.create_tween()
	if quiet:      # 動きを減らす:1 回で もどる
		tw.tween_method(func(v): bv.post.set_shader_parameter("restore_r", v), far_all * 1.05, far_all * 1.05, 0.01)
	else:
		tw.tween_method(func(v): bv.post.set_shader_parameter("restore_r", v), 0.01, far_board, t_board)
		tw.tween_method(func(v): bv.post.set_shader_parameter("restore_r", v), far_board, far_all * 1.05, maxf(0.1, C.RESTORE_SEC - t_board))
	vfx(bv, "restore", bv.tile_world(from))
	if bv._altar_mat:
		bv.create_tween().tween_method(func(v): bv._altar_mat.set_shader_parameter("tint", v), Color.WHITE, C.ALTAR_GOLD, 0.01 if quiet else C.RESTORE_SEC)
	bv._lamp_k = 1.25
	return 0.02 if quiet else C.RESTORE_SEC

## 負け:夜になる(色がぬけて暗く)。ランタンの火だけ小さく残る。秒を返す
static func night_falls(bv: BoardView) -> float:
	var sec := 0.01 if bv.calm() else 1.0
	if bv.post:
		bv.create_tween().tween_method(func(v): bv.post.set_shader_parameter("fade_out", v), 0.0, 0.62, sec)
	bv.create_tween().tween_method(func(v): bv._lamp_k = v, 1.0, 0.45, sec)
	return sec

## 技の光(SKILLVFXFORGE の書き出し)を出す。無ければ何もしない。秒を返す
static func vfx(bv: BoardView, name: String, at: Vector3, dir := Vector3.RIGHT) -> float:
	return BoardFx.play(bv, name, at, dir)

## 灯す:人形の足もとに
static func fx_doll(bv: BoardView, name: String, who: int) -> void:
	if who < bv.dolls.size(): vfx(bv, name, bv.dolls[who].position)

## 照らす・敵の一撃:マスの上に(予告のマス)
## 敵の足もとに出す(ねじ巻き中の印など。大きな敵は enemy_world のまん中)
static func fx_enemy(bv: BoardView, name: String, idx: int) -> void:
	if idx >= 0 and idx < bv.enemies.size(): vfx(bv, name, bv.enemies[idx].position)

static func fx_tiles(bv: BoardView, name: String, tiles: Array) -> void:
	for t in tiles: vfx(bv, name, bv.tile_world(t))

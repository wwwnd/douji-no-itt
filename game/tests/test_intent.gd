# 敵の予告のテスト(人のいる所をねらう割合 aim_rate)
extends RefCounted

const H = preload("res://tests/helpers.gd")
const Data = preload("res://rules/data/battle_data.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")

static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

static func _players(a: Vector2i, b: Vector2i, hp_b := 30) -> Array:
	return [{"pos": a, "hp": 30}, {"pos": b, "hp": hp_b}]

# 前の決め方(ねらわない)をそのまま写した物。割合 0.0 はこれと同じになるはず
static func _old_intent(kind: String, rng: RandomNumberGenerator) -> Array:
	var tiles := []
	if Data.ENEMIES[kind]["intent"] == "row":
		var y := rng.randi_range(0, Data.BOARD_H - 1)
		for x in Data.BOARD_W:
			tiles.append(Vector2i(x, y))
	else:
		var c := Vector2i(rng.randi_range(0, Data.BOARD_W - 1), rng.randi_range(0, Data.BOARD_H - 1))
		for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if EnemyAI.inside(c + d):
				tiles.append(c + d)
	return tiles

func test_rate_one_hits_a_player(t) -> void:
	var miss := 0
	for seed_value in 50:
		var pl := _players(Vector2i(0, 4), Vector2i(4, 1))
		for kind in Data.ENEMIES:
			if Data.ENEMIES[kind]["intent"] == "ring": continue   # まわり 8 マスは敵のまわり(近づいてから当たる)
			var tiles := EnemyAI.choose_intent({"kind": kind}, _rng(seed_value), pl, 0, 1.0)
			if not (tiles.has(pl[0]["pos"]) or tiles.has(pl[1]["pos"])):
				miss += 1
	t.same(miss, 0, "割合 1.0 なら予告に人のマスが入る")

func test_rate_one_cross_centers_on_player(t) -> void:
	var pl := _players(Vector2i(2, 2), Vector2i(2, 2))
	var tiles := EnemyAI.choose_intent({"kind": "sabi_heitai"}, _rng(5), pl, 0, 1.0)
	t.same(tiles.size(), 5, "十字のまん中が人のマス(盤の中なら 5 マス)")
	t.check(tiles.has(Vector2i(2, 2)), "まん中に人")

func test_rate_one_skips_down_player(t) -> void:
	var hit_down := 0
	for seed_value in 30:
		var pl := _players(Vector2i(0, 0), Vector2i(4, 4), 0)
		var tiles := EnemyAI.choose_intent({"kind": "sabi_heitai"}, _rng(seed_value), pl, 0, 1.0)
		if not tiles.has(Vector2i(0, 0)):
			hit_down += 1
	t.same(hit_down, 0, "倒れた人はねらわない(生きている人だけ)")

func test_rate_zero_same_as_before(t) -> void:
	var diff := 0
	for seed_value in 30:
		for kind in ["kage_nezumi", "sabi_heitai"]:   # 前からいる 2 種
			var a := _rng(seed_value)
			var b := _rng(seed_value)
			var got := EnemyAI.choose_intent({"kind": kind}, a, _players(Vector2i(1, 1), Vector2i(3, 3)), 0, 0.0)
			if got != _old_intent(kind, b) or a.state != b.state:
				diff += 1
	t.same(diff, 0, "割合 0.0 なら前と同じマス・同じ乱数の進み")

func test_slots_split_players(t) -> void:
	var pl := _players(Vector2i(0, 0), Vector2i(4, 4))
	var a := EnemyAI.choose_intent({"kind": "sabi_heitai"}, _rng(1), pl, 0, 1.0)
	var b := EnemyAI.choose_intent({"kind": "sabi_heitai"}, _rng(1), pl, 1, 1.0)
	t.check(a.has(Vector2i(0, 0)) and b.has(Vector2i(4, 4)), "0 番の敵は 1 人目、1 番の敵は 2 人目をねらう")

func test_nobody_alive_falls_back(t) -> void:
	var pl := [{"pos": Vector2i(0, 0), "hp": 0}, {"pos": Vector2i(4, 4), "hp": 0}]
	var tiles := EnemyAI.choose_intent({"kind": "sabi_heitai"}, _rng(2), pl, 0, 1.0)
	t.check(tiles.size() >= 3, "だれも生きていなくても予告は出る")

func test_rate_in_data(t) -> void:
	for kind in Data.ENEMIES:
		var r = Data.ENEMIES[kind].get("aim_rate")
		t.check(r is float and r >= 0.0 and r <= 1.0, "%s の aim_rate は 0〜1" % kind)

func test_same_seed_same_battle_with_aim(t) -> void:
	var a := _play(11)
	var b := _play(11)
	t.same(var_to_str(a), var_to_str(b), "ねらう予告があっても同じ種なら同じ結果")

static func _play(seed_value: int) -> Dictionary:
	var s := H.Setup.new_battle(seed_value)
	for k in 3:
		s = H.run(s, [[], []])["state"]
	return s

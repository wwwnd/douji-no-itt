# 敵の予告(次のターンにねらうマス)を決める。
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")

static func inside(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < Data.BOARD_W and t.y < Data.BOARD_H

# aim_rate の割合で「生きている人のマス」を中心にし、ほかは盤のどこかを乱数で決める。
# ねらう人は敵の番号 slot で分ける(0 番 → 生きている 1 人目、1 番 → 2 人目、…)。2 人とも動かないとよけられない。
# rate < 0 なら data の aim_rate(テストは直接わたす)。aim_rate が 0 なら乱数を余分に使わない(前と同じ結果)。
static func choose_intent(enemy: Dictionary, rng: RandomNumberGenerator, players: Array = [],
		slot: int = 0, rate: float = -1.0) -> Array:
	return _choose(enemy, rng, players, slot, rate)["tiles"]

# 次のターンの準備:予告のマス(intent)・ねらう人(aim。-1 = どこか)・次のダメージ(dmg)を敵に書く。
# dmg は本体の乱数を使わず、種・ターン・敵の番号から決める(予告の並びを前と同じに保つ)。
static func prepare(enemy: Dictionary, rng: RandomNumberGenerator, players: Array, slot: int,
		seed_value: int, turn: int) -> void:
	var c := _choose(enemy, rng, players, slot, -1.0)
	enemy["intent"] = c["tiles"]
	enemy["aim"] = c["aim"]
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([seed_value, turn, slot, "dmg"])
	enemy["dmg"] = int(Data.ENEMIES[enemy["kind"]]["damage"]) + int(Data.DAMAGE_ROLL[roll.randi_range(0, Data.DAMAGE_ROLL.size() - 1)])

# ほつれ:そのターンに「縫う」を FRAY_RATE 倍で受ける敵の番号(生きている敵から種で。いなければ -1)
static func choose_fray(s: Dictionary) -> int:
	if not s.get("fray_on", true):
		return -1
	var alive := []
	for k in s["enemies"].size():
		if s["enemies"][k]["hp"] > 0:
			alive.append(k)
	if alive.is_empty():
		return -1
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([s["seed"], s["turn"], "fray"])
	return alive[roll.randi_range(0, alive.size() - 1)]

static func _choose(enemy: Dictionary, rng: RandomNumberGenerator, players: Array, slot: int, rate: float) -> Dictionary:
	var info: Dictionary = Data.ENEMIES[enemy["kind"]]
	if rate < 0.0:
		rate = info.get("aim_rate", 0.0)
	var center = null  # Vector2i か null(null = 乱数で決める)
	var aim := -1
	if rate > 0.0 and rng.randf() < rate:
		var idx := []
		for i in players.size():
			if players[i]["hp"] > 0:
				idx.append(i)
		if not idx.is_empty():
			aim = idx[slot % idx.size()]
			center = players[aim]["pos"]
	var tiles := []
	if info["intent"] == "row":  # 横 1 列まるごと
		var y: int = center.y if center != null else rng.randi_range(0, Data.BOARD_H - 1)
		for x in Data.BOARD_W:
			tiles.append(Vector2i(x, y))
	elif info["intent"] == "cross":  # 十字(まん中 + 上下左右)
		var c: Vector2i = center if center != null else \
			Vector2i(rng.randi_range(0, Data.BOARD_W - 1), rng.randi_range(0, Data.BOARD_H - 1))
		for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if inside(c + d):
				tiles.append(c + d)
	return {"tiles": tiles, "aim": aim}

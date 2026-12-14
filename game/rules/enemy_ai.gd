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
	var info: Dictionary = Data.ENEMIES[enemy["kind"]]
	if rate < 0.0:
		rate = info.get("aim_rate", 0.0)
	var center = null  # Vector2i か null(null = 乱数で決める)
	if rate > 0.0 and rng.randf() < rate:
		var alive := players.filter(func(p): return p["hp"] > 0)
		if not alive.is_empty():
			center = alive[slot % alive.size()]["pos"]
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
	return tiles

# 敵の予告(次のターンにねらうマス)を決める。
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")

static func inside(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < Data.BOARD_W and t.y < Data.BOARD_H

static func choose_intent(enemy: Dictionary, rng: RandomNumberGenerator) -> Array:
	var shape: String = Data.ENEMIES[enemy["kind"]]["intent"]
	var tiles := []
	if shape == "row":  # 横 1 列まるごと
		var y := rng.randi_range(0, Data.BOARD_H - 1)
		for x in Data.BOARD_W:
			tiles.append(Vector2i(x, y))
	elif shape == "cross":  # 十字(まん中 + 上下左右)
		var c := Vector2i(rng.randi_range(0, Data.BOARD_W - 1), rng.randi_range(0, Data.BOARD_H - 1))
		for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if inside(c + d):
				tiles.append(c + d)
	return tiles

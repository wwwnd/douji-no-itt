# テスト用の小道具。戦いを作って、手札や場所を好きに置きかえる。
extends RefCounted

const Setup = preload("res://rules/battle_setup.gd")
const Rules = preload("res://rules/battle_rules.gd")

# 敵 1 体(影ねずみ)だけの、決まった形の戦い
static func simple(seed_value := 1) -> Dictionary:
	var s := Setup.new_battle(seed_value, [{"kind": "kage_nezumi", "pos": Vector2i(2, 0)}])
	s["players"][0]["pos"] = Vector2i(1, 3)
	s["players"][1]["pos"] = Vector2i(3, 3)
	s["enemies"][0]["intent"] = [] as Array
	return s

static func give(s: Dictionary, who: int, cards: Array) -> void:
	s["players"][who]["hand"] = cards.duplicate()

static func aim(s: Dictionary, enemy: int, tiles: Array) -> void:
	s["enemies"][enemy]["intent"] = tiles.duplicate()

static func run(s: Dictionary, sel: Array) -> Dictionary:
	return Rules.resolve_turn(s, sel)

static func types(events: Array) -> Array:
	var out := []
	for e in events:
		out.append(e["type"])
	return out

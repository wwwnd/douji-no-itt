# 戦いのはじめの状態を作る。状態はただの Dictionary(通信でそのまま送れる)。
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")
const Deck = preload("res://rules/deck.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")

const DOLL_ORDER := ["tomoshi", "hariko"]  # プレイヤー 0 = ともし守り、1 = 針子

static func new_battle(seed_value: int, lineup: Array = Data.FIRST_BATTLE) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s := {"seed": seed_value, "turn": 1, "result": "", "players": [], "enemies": []}
	var ignore := []  # はじめの引きはできごとにしない
	for i in DOLL_ORDER.size():
		var d: Dictionary = Data.DOLLS[DOLL_ORDER[i]]
		var p := {"doll": DOLL_ORDER[i], "hp": d["hp"], "block": 0, "pos": d["start"],
			"energy": Data.ENERGY, "draw": d["deck"].duplicate(), "hand": [], "discard": []}
		Deck.shuffle(p["draw"], rng)
		Deck.draw(p, Data.HAND_SIZE, rng, ignore, i)
		s["players"].append(p)
	for e in lineup:
		var enemy := {"kind": e["kind"], "hp": Data.ENEMIES[e["kind"]]["hp"], "pos": e["pos"], "intent": []}
		enemy["intent"] = EnemyAI.choose_intent(enemy, rng, s["players"], s["enemies"].size())
		s["enemies"].append(enemy)
	s["rng_state"] = rng.state
	return s

# 釣り合いの試し:ルールの芯を 簡単な 2 人の AI で 300 回ずつ戦わせ、平均を出す。
# 動かし方:~/.tools/godot/godot --headless --path game -s res://tools/balance_sim.gd
# AI:予告のマスにいたら 歩くで安全なマスへ 1 歩 → 縫うを全部 HP のいちばん少ない敵へ → 余りで灯す。
# 敵の予告は本物のルール(data の aim_rate)のまま。元は docs/設計図/構想/釣り合いの試し.md の道具。
extends SceneTree

const Setup = preload("res://rules/battle_setup.gd")
const Rules = preload("res://rules/battle_rules.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const RUNS := 300
const MAX_TURNS := 30

static func _danger(s: Dictionary, t: Vector2i) -> bool:
	for e in s["enemies"]:
		if e["hp"] > 0 and e["intent"].has(t):
			return true
	return false

static func _blocked(s: Dictionary, t: Vector2i) -> bool:
	for e in s["enemies"]:
		if e["hp"] > 0 and e["pos"] == t:
			return true
	return false

static func pick(s: Dictionary, i: int, target: int) -> Array:
	var p: Dictionary = s["players"][i]
	var hand: Array = p["hand"].duplicate()
	var en: int = p["energy"]
	var out := []
	if p["hp"] <= 0:
		return out
	if _danger(s, p["pos"]) and hand.has("aruku"):
		for d in DIRS:
			var t: Vector2i = p["pos"] + d
			if EnemyAI.inside(t) and not _blocked(s, t) and not _danger(s, t):
				out.append({"card": "aruku", "dir": d})
				hand.erase("aruku")
				en -= 1
				break
	while en > 0 and hand.has("nuu"):
		out.append({"card": "nuu", "target": target})
		hand.erase("nuu")
		en -= 1
	while en > 0 and hand.has("tomosu"):
		out.append({"card": "tomosu"})
		hand.erase("tomosu")
		en -= 1
	return out

static func run_one(seed_value: int, lineup: Array) -> Array:
	var s := Setup.new_battle(seed_value, lineup)
	var hp0: int = s["players"][0]["hp"] + s["players"][1]["hp"]
	var turns := 0
	while s["result"] == "" and turns < MAX_TURNS:
		turns += 1
		var target := 0
		var best := 999
		for k in s["enemies"].size():
			var e: Dictionary = s["enemies"][k]
			if e["hp"] > 0 and e["hp"] < best:
				best = e["hp"]
				target = k
		s = Rules.resolve_turn(s, [pick(s, 0, target), pick(s, 1, target)])["state"]
	return [turns, hp0 - s["players"][0]["hp"] - s["players"][1]["hp"], s["result"]]

static func report(name: String, lineup: Array) -> void:
	var tt := 0
	var ll := 0
	var wins := 0
	for k in RUNS:
		var r := run_one(k + 1, lineup)
		tt += r[0]
		ll += r[1]
		if r[2] == "win":
			wins += 1
	print("%s:平均 %.1f ターン・2 人の HP の減り 平均 %.1f・勝ち %d/%d" % [name, float(tt) / RUNS, float(ll) / RUNS, wins, RUNS])

func _init() -> void:
	report("1-a はじめの戦い", [{"kind": "kage_nezumi", "pos": Vector2i(1, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(3, 0)}])
	report("1-b ねずみ×3", [{"kind": "kage_nezumi", "pos": Vector2i(0, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(2, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(4, 0)}])
	report("兵隊×3", [{"kind": "sabi_heitai", "pos": Vector2i(0, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(2, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(4, 0)}])
	quit()

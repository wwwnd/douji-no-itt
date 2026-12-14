# 釣り合いの試し(ルールの芯を 簡単な 2 人の AI で 300 回ずつ戦わせる)。ゲーム本体は使わない。
# 動かし方:~/.tools/godot/godot --headless --path game -s res://../tools/balance_sim.gd 2>&1 | grep ターン
# HOMING = 敵が「人のいる所」を予告する案(docs/設計図/構想/釣り合いの試し.md)。
extends SceneTree
const Setup = preload("res://rules/battle_setup.gd")
const Rules = preload("res://rules/battle_rules.gd")
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

func danger(s, t):
	for e in s["enemies"]:
		if e["hp"] > 0 and e["intent"].has(t): return true
	return false

func occupied(s, t):
	for e in s["enemies"]:
		if e["hp"] > 0 and e["pos"] == t: return true
	return false

func pick(s, i, target):
	var p = s["players"][i]
	var hand: Array = p["hand"].duplicate()
	var en: int = p["energy"]
	var out := []
	if p["hp"] <= 0: return out
	if danger(s, p["pos"]) and hand.has("aruku"):
		for d in DIRS:
			var t = p["pos"] + d
			if t.x >= 0 and t.x < 5 and t.y >= 0 and t.y < 5 and not occupied(s, t) and not danger(s, t):
				out.append({"card": "aruku", "dir": d}); hand.erase("aruku"); en -= 1; break
	while en > 0 and hand.has("nuu"):
		out.append({"card": "nuu", "target": target}); hand.erase("nuu"); en -= 1
	while en > 0 and hand.has("tomosu"):
		out.append({"card": "tomosu"}); hand.erase("tomosu"); en -= 1
	return out

var HOMING := false
func home(s):
	if not HOMING: return
	var k := 0
	for e in s["enemies"]:
		var alive := []
		for p in s["players"]:
			if p["hp"] > 0: alive.append(p)
		if alive.is_empty(): return
		var p = alive[k % alive.size()]; k += 1
		var c: Vector2i = p["pos"]
		var tiles := []
		if e["kind"] == "kage_nezumi":
			for x in 5: tiles.append(Vector2i(x, c.y))
		else:
			tiles.append(c)
			for d in DIRS:
				var t = c + d
				if t.x >= 0 and t.x < 5 and t.y >= 0 and t.y < 5: tiles.append(t)
		e["intent"] = tiles

func run_one(seed, lineup):
	var s = Setup.new_battle(seed, lineup)
	home(s)
	var turns := 0
	while s["result"] == "" and turns < 30:
		turns += 1
		var target := 0; var best := 999
		for k in s["enemies"].size():
			var e = s["enemies"][k]
			if e["hp"] > 0 and e["hp"] < best: best = e["hp"]; target = k
		s = Rules.resolve_turn(s, [pick(s, 0, target), pick(s, 1, target)])["state"]
		home(s)
	var lost: int = 60 - s["players"][0]["hp"] - s["players"][1]["hp"]
	return [turns, lost, s["result"]]

func report(name, lineup):
	var tt := 0; var ll := 0; var wins := 0; var n := 300
	var dist := {}
	for seed in n:
		var r = run_one(seed + 1, lineup)
		tt += r[0]; ll += r[1]; if r[2] == "win": wins += 1
		dist[r[0]] = dist.get(r[0], 0) + 1
	print("%s: 平均 %.1f ターン・2 人の HP 減り 平均 %.1f・勝ち %d/%d・ターン分布 %s" % [name, float(tt)/n, float(ll)/n, wins, n, str(dist)])

func _init():
	report("1-a はじめの戦い(HP34)", [{"kind": "kage_nezumi", "pos": Vector2i(1, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(3, 0)}])
	report("1-b ねずみ×3(HP42)", [{"kind": "kage_nezumi", "pos": Vector2i(0, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(2, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(4, 0)}])
	report("兵隊×3(HP60・2章のつもり)", [{"kind": "sabi_heitai", "pos": Vector2i(0, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(2, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(4, 0)}])
	HOMING = true
	print("--- ねらう予告(敵が人のいる所を予告する)")
	report("1-a はじめの戦い(HP34)", [{"kind": "kage_nezumi", "pos": Vector2i(1, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(3, 0)}])
	report("1-b ねずみ×3(HP42)", [{"kind": "kage_nezumi", "pos": Vector2i(0, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(2, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(4, 0)}])
	report("兵隊×3(HP60・2章のつもり)", [{"kind": "sabi_heitai", "pos": Vector2i(0, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(2, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(4, 0)}])
	quit()

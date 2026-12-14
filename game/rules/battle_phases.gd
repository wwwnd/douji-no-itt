# ターンの 4 つの段(移動 → 守り → 攻撃 → 敵の行動)。battle_rules.gd から呼ぶ。
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")

static func _kind(play: Dictionary) -> String:
	return Data.CARDS[play["card"]]["kind"]

static func _enemy_at(s: Dictionary, t: Vector2i) -> bool:
	for e in s["enemies"]:
		if e["hp"] > 0 and e["pos"] == t:
			return true
	return false

# 1. 移動:1 マスずつ進む。盤の外・敵のマスには入れない。2 人が同じマスなら両方その場
static func move(s: Dictionary, plays: Array, events: Array) -> void:
	var start := []
	var goal := []
	for i in s["players"].size():
		var cur: Vector2i = s["players"][i]["pos"]
		start.append(cur)
		for play in plays[i]:
			if _kind(play) != "move":
				continue
			for k in Data.CARDS[play["card"]]["steps"]:
				var nxt: Vector2i = cur + play["dir"]
				if EnemyAI.inside(nxt) and not _enemy_at(s, nxt):
					cur = nxt
		goal.append(cur)
	var changed := true
	while changed:  # 同じマスになった 2 人を元に戻す(戻した先でまたぶつかるかも見る)
		changed = false
		for i in goal.size():
			for j in goal.size():
				if i < j and goal[i] == goal[j]:
					events.append({"type": "bump", "who": [i, j], "tile": goal[i]})
					goal[i] = start[i]
					goal[j] = start[j]
					changed = true
	for i in goal.size():
		if goal[i] != start[i]:
			s["players"][i]["pos"] = goal[i]
			events.append({"type": "move", "who": i, "from": start[i], "to": goal[i]})

# 2. 守り:守りを足す。照らすで敵の予告をずらす
static func guard(s: Dictionary, plays: Array, events: Array) -> void:
	for i in plays.size():
		for play in plays[i]:
			var card: Dictionary = Data.CARDS[play["card"]]
			if card["kind"] == "guard":
				s["players"][i]["block"] += card["block"]
				events.append({"type": "guard", "who": i, "block": s["players"][i]["block"]})
			elif card["kind"] == "shift":
				var e: Dictionary = s["enemies"][play["target"]]
				var moved := []
				for t in e["intent"]:
					var n: Vector2i = t + play["dir"] * card["tiles"]
					if EnemyAI.inside(n):
						moved.append(n)
				e["intent"] = moved
				events.append({"type": "shift", "who": i, "enemy": play["target"], "intent": moved})

# 3. 攻撃:同じ敵を 2 人がたたくと、それぞれ 1.5 倍(切り捨て)。ほつれの敵は 2 倍(連携とは重ねない)
static func attack(s: Dictionary, plays: Array, events: Array) -> void:
	var attackers := {}  # 敵の番号 → たたいた人の一覧
	for i in plays.size():
		for play in plays[i]:
			if _kind(play) == "attack":
				var list: Array = attackers.get(play["target"], [])
				if not list.has(i):
					list.append(i)
				attackers[play["target"]] = list
	for i in plays.size():
		for play in plays[i]:
			if _kind(play) != "attack":
				continue
			var t: int = play["target"]
			var e: Dictionary = s["enemies"][t]
			var combo: bool = attackers[t].size() >= 2
			var dmg: int = Data.CARDS[play["card"]]["damage"]
			var fray: bool = t == s.get("fray", -1)
			if fray:   # ほつれは連携と重ねない(2 倍だけ。重ねると 3 倍になり、ほつれの敵が 1 ターンで消える)
				dmg *= Data.FRAY_RATE
			elif combo:
				dmg = int(floor(dmg * Data.COMBO_RATE))
			var was_alive: bool = e["hp"] > 0
			e["hp"] = max(0, e["hp"] - dmg)
			events.append({"type": "attack", "who": i, "enemy": t, "damage": dmg, "combo": combo, "fray": fray})
			if was_alive and e["hp"] == 0:
				events.append({"type": "enemy_down", "enemy": t})
	if s["enemies"].all(func(e): return e["hp"] <= 0):
		s["result"] = "win"
		events.append({"type": "win"})

# 4. 敵の行動:予告のマスにいる人に当たる(守りが先に減る)。そのあと次の予告を決める
static func enemies_act(s: Dictionary, rng: RandomNumberGenerator, events: Array) -> void:
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if e["hp"] <= 0:
			continue
		var power: int = e.get("dmg", Data.ENEMIES[e["kind"]]["damage"])
		var hits := []
		var downs := []
		for i in s["players"].size():
			var p: Dictionary = s["players"][i]
			if p["hp"] <= 0 or not e["intent"].has(p["pos"]):
				continue
			var blocked: int = min(p["block"], power)
			p["block"] -= blocked
			p["hp"] = max(0, p["hp"] - (power - blocked))
			hits.append({"who": i, "damage": power - blocked, "blocked": blocked})
			if p["hp"] == 0:
				downs.append({"type": "player_down", "who": i})
		events.append({"type": "enemy_attack", "enemy": k, "tiles": e["intent"], "hits": hits})
		events.append_array(downs)
		EnemyAI.prepare(e, rng, s["players"], k, s["seed"], s["turn"] + 1)
		events.append({"type": "intent", "enemy": k, "tiles": e["intent"], "dmg": e["dmg"], "aim": e["aim"]})
	if s["players"].all(func(p): return p["hp"] <= 0):
		s["result"] = "lose"
		events.append({"type": "lose"})

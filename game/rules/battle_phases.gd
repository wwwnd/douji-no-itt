# ターンの 4 つの段(移動 → 守り → 攻撃 → 敵の行動)。battle_rules.gd から呼ぶ。
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")

static func _kind(play: Dictionary) -> String:
	return Data.card(play["card"])["kind"]

static func _enemy_at(s: Dictionary, t: Vector2i) -> bool:
	return EnemyAI.enemy_at(s, t) >= 0

# 遺物の効きめの合計(2 人の物)
static func relic_fx(s: Dictionary, key: String) -> int:
	var n := 0
	for r in s.get("relics", []):
		n += int(Data.RELICS.get(r, {}).get("fx", {}).get(key, 0))
	return n

# 1. 移動:1 マスずつ進む。盤の外・敵のマスには入れない。2 人が同じマスなら両方その場。入れかわりは 2 人の場所を入れかえる(歩いたあと)
static func move(s: Dictionary, plays: Array, events: Array) -> void:
	var start := []
	var goal := []
	var swap := false
	for i in s["players"].size():
		var cur: Vector2i = s["players"][i]["pos"]
		start.append(cur)
		for play in plays[i]:
			var c := Data.card(play["card"])
			if c["kind"] == "swap":
				swap = true
			if c["kind"] != "move":
				continue
			for k in c["steps"]:
				var nxt: Vector2i = cur + play["dir"]
				if EnemyAI.inside(nxt) and not _enemy_at(s, nxt):
					cur = nxt
		goal.append(cur)
	if swap and goal.size() == 2 and s["players"][0]["hp"] > 0 and s["players"][1]["hp"] > 0:
		goal = [goal[1], goal[0]]
		events.append({"type": "swap"})
	var changed := true
	while changed:  # 同じマスになった 2 人を元に戻す(戻した先でまたぶつかるかも見る)
		changed = false
		for i in goal.size():
			for j in goal.size():
				if i < j and goal[i] == goal[j] and not (goal[i] == start[i] and goal[j] == start[j]):   # はじめから同じマス(倒れた相棒の上)なら そのまま
					events.append({"type": "bump", "who": [i, j], "tile": goal[i]})
					goal[i] = start[i]
					goal[j] = start[j]
					changed = true
	for i in goal.size():
		if goal[i] != start[i]:
			s["players"][i]["pos"] = goal[i]
			events.append({"type": "move", "who": i, "from": start[i], "to": goal[i]})

static func _near(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1

# 2. 守り:守りを足す(糸灯りはとなりの相棒にも・夜明けは 2 人とも)。照らすで敵の予告をずらす。灯台はまわりの予告を消す。ひと休みは HP
static func guard(s: Dictionary, plays: Array, events: Array) -> void:
	for i in plays.size():
		for play in plays[i]:
			var card := Data.card(play["card"])
			var me: Dictionary = s["players"][i]
			match card["kind"]:
				"guard":
					me["block"] += card["block"]
					events.append({"type": "guard", "who": i, "block": me["block"]})
					var other: Dictionary = s["players"][1 - i] if s["players"].size() == 2 else {}
					if card.get("share", 0) > 0 and not other.is_empty() and other["hp"] > 0 and _near(me["pos"], other["pos"]):
						other["block"] += card["share"]
						events.append({"type": "guard", "who": 1 - i, "block": other["block"]})
				"guard_all":
					for j in s["players"].size():
						if s["players"][j]["hp"] > 0:
							s["players"][j]["block"] += card["block"]
							events.append({"type": "guard", "who": j, "block": s["players"][j]["block"]})
				"swap":
					if card.get("block", 0) > 0:
						me["block"] += card["block"]
						events.append({"type": "guard", "who": i, "block": me["block"]})
				"heal":
					var mx: int = me.get("max_hp", Data.DOLLS[me["doll"]]["hp"])
					me["hp"] = mini(mx, me["hp"] + card["heal"])
					events.append({"type": "heal", "who": i, "hp": me["hp"]})
				"shift":
					var e: Dictionary = s["enemies"][play["target"]]
					var moved := []
					for t in e["intent"]:
						var n: Vector2i = t + play["dir"] * card["tiles"]
						if EnemyAI.inside(n):
							moved.append(n)
					e["intent"] = moved
					events.append({"type": "shift", "who": i, "enemy": play["target"], "intent": moved})
				"clear":
					var r: int = card["radius"]
					var gone := []
					for k in s["enemies"].size():
						var e: Dictionary = s["enemies"][k]
						var keep := []
						for t in e["intent"]:
							if absi(t.x - me["pos"].x) <= r and absi(t.y - me["pos"].y) <= r:
								if not gone.has(t): gone.append(t)
							else:
								keep.append(t)
						e["intent"] = keep
					events.append({"type": "clear", "who": i, "tiles": gone})

# 3. 攻撃:同じ敵を 2 人がたたくと、それぞれ 1.5 倍(切り捨て)。ほつれの敵は 2 倍・ねじを巻いている敵に 2 人なら 2 倍(連携とは重ねない)。
# しっぽのマスに立って攻撃の札を出すと、しっぽを縫いとめる(2 本とも切れると王さまはばらばら)
static func attack(s: Dictionary, plays: Array, events: Array) -> void:
	var attackers := {}  # 敵の番号 → たたいた人の一覧
	for i in plays.size():
		for play in plays[i]:
			if _kind(play) == "attack":
				for t in _targets(s, play):
					var list: Array = attackers.get(t, [])
					if not list.has(i):
						list.append(i)
					attackers[t] = list
	var plus := relic_fx(s, "attack_plus")
	for i in plays.size():
		var cut_done := false
		for play in plays[i]:
			if _kind(play) != "attack":
				continue
			var card := Data.card(play["card"])
			if not cut_done and s.has("tails"):
				cut_done = _cut_tail(s, i, events)
			for t in _targets(s, play):
				var e: Dictionary = s["enemies"][t]
				var combo: bool = attackers[t].size() >= 2
				var fray: bool = t == s.get("fray", -1)
				var wind: bool = combo and e.get("winding", false)
				for h in int(card.get("hits", 1)):
					var dmg: int = int(card["damage"]) + plus
					if fray:   # ほつれは連携と重ねない(2 倍だけ。重ねると 3 倍になり、ほつれの敵が 1 ターンで消える)
						dmg *= Data.FRAY_RATE
					elif wind:
						dmg *= Data.WIND_RATE
					elif combo:
						dmg = int(floor(dmg * Data.COMBO_RATE))
					var was_alive: bool = e["hp"] > 0
					if not was_alive: break
					e["hp"] = max(0, e["hp"] - dmg)
					events.append({"type": "attack", "who": i, "enemy": t, "damage": dmg, "combo": combo, "fray": fray, "wind": wind})
					if e["hp"] == 0:
						events.append({"type": "enemy_down", "enemy": t})
				if card.get("stop", false) and e["hp"] > 0:
					e["stopped"] = true
					events.append({"type": "stop", "who": i, "enemy": t})
	if s["enemies"].all(func(e): return e["hp"] <= 0):
		s["result"] = "win"
		events.append({"type": "win"})

# 攻撃の札が当たる敵の番号(row = ねらった敵と同じ横の列の、生きている敵みんな)
static func _targets(s: Dictionary, play: Dictionary) -> Array:
	var t: int = play["target"]
	if not Data.card(play["card"]).get("row", false):
		return [t]
	var y: int = s["enemies"][t]["pos"].y
	var out := []
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if e["hp"] > 0 and (k == t or e["pos"].y == y):
			out.append(k)
	return out

static func _cut_tail(s: Dictionary, i: int, events: Array) -> bool:
	var pos: Vector2i = s["players"][i]["pos"]
	for k in s["tails"].size():
		if s["tails"][k] != null and s["tails"][k] == pos:
			s["tails"][k] = null
			events.append({"type": "tail_cut", "who": i, "tile": pos})
			if s["tails"].all(func(x): return x == null) and s.get("tied", false):
				s["tied"] = false
				events.append({"type": "untied"})
			return true
	return false

# 4. 敵の行動:予告のマスにいる人に当たる(守りが先に減る)。ためている敵・縫いとめた敵・ねじを巻く敵はたたかない。
# そのあと歯車のマスで流れ、次の予告を決める(動く敵はここで動く)
static func enemies_act(s: Dictionary, rng: RandomNumberGenerator, events: Array) -> void:
	_spread_gears(s, rng, events)
	var acted := []
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		acted.append(false)
		if e["hp"] <= 0:
			continue
		if e.get("stopped", false):
			e.erase("stopped")
			events.append({"type": "stopped", "enemy": k})
			acted[k] = e.get("wait", 0) <= 0
			continue
		if e.get("wait", 0) > 0:   # ためている(予告はそのまま)
			e["wait"] -= 1
			events.append({"type": "charge", "enemy": k, "wait": e["wait"]})
			continue
		acted[k] = true
		if e.get("winding", false):   # ねじを巻いている(たたかない)
			events.append({"type": "winding", "enemy": k})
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
			var floor_hp: int = Data.SAFE_HP if s.get("safe", false) else 0
			var before: int = p["hp"]
			p["hp"] = max(mini(floor_hp, before), p["hp"] - (power - blocked))
			var saved: bool = s.get("safe", false) and before - p["hp"] < power - blocked
			hits.append({"who": i, "damage": before - p["hp"] if saved else power - blocked, "blocked": blocked})
			if before > 0 and p["hp"] == 0:
				downs.append({"type": "player_down", "who": i})
			elif saved:
				downs.append({"type": "saved", "who": i})
		events.append({"type": "enemy_attack", "enemy": k, "tiles": e["intent"], "hits": hits})
		events.append_array(downs)
	if s["players"].all(func(p): return p["hp"] <= 0):
		s["result"] = "lose"
		events.append({"type": "lose"})
		return
	_push_gears(s, events)
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if e["hp"] <= 0 or not acted[k]:
			continue
		var from: Vector2i = e["pos"]
		EnemyAI.prepare(e, rng, s["players"], k, s["seed"], s["turn"] + 1, s)
		if e["pos"] != from:
			events.append({"type": "enemy_move", "enemy": k, "from": from, "to": e["pos"]})
	EnemyAI.king_fix(s)
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if e["hp"] > 0:
			events.append({"type": "intent", "enemy": k, "tiles": e["intent"], "dmg": e.get("dmg", 0), "aim": e.get("aim", -1),
				"wait": e.get("wait", 0), "wind_in": e.get("wind_in", -1)})

# 歯車のマス:乗っている人と敵(1 マスの敵)は 1 マス流れる(盤の外・ふさがったマスには流れない)。マスはともし守りだけに見える
static func _push_gears(s: Dictionary, events: Array) -> void:
	for g in s.get("gears", []):
		var to: Vector2i = g["pos"] + g["dir"]
		if not EnemyAI.inside(to) or EnemyAI.enemy_at(s, to) >= 0 or EnemyAI.player_at(s, to) >= 0:
			continue
		var i := EnemyAI.player_at(s, g["pos"])
		if i >= 0:
			s["players"][i]["pos"] = to
			events.append({"type": "push", "who": i, "from": g["pos"], "to": to})
			continue
		var k := EnemyAI.enemy_at(s, g["pos"])
		if k >= 0 and EnemyAI.size_of(s["enemies"][k]) == 1 and s["enemies"][k]["pos"] == g["pos"]:
			s["enemies"][k]["pos"] = to
			events.append({"type": "enemy_move", "enemy": k, "from": g["pos"], "to": to})

# ぜんまい将軍の HP が半分を切ったら、歯車のマスが盤に広がる(1 回だけ)
static func _spread_gears(s: Dictionary, rng: RandomNumberGenerator, events: Array) -> void:
	for e in s["enemies"]:
		if not Data.ENEMIES[e["kind"]].has("wind") or e["hp"] <= 0 or e.get("spread", false):
			continue
		if e["hp"] * 2 > int(e.get("max_hp", e["hp"])):
			continue
		e["spread"] = true
		if not s.has("gears"): s["gears"] = []
		add_gears(s, Data.GEAR_BOSS_TILES - s["gears"].size(), rng)
		events.append({"type": "gears", "tiles": s["gears"].map(func(g): return g["pos"])})

## 歯車のマスを n 枚ふやす(人・敵・ほかの歯車のいないマス。向きも種から)
static func add_gears(s: Dictionary, n: int, rng: RandomNumberGenerator) -> void:
	var dirs := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	var tries := 0
	while n > 0 and tries < 200:
		tries += 1
		var t := Vector2i(rng.randi_range(0, Data.BOARD_W - 1), rng.randi_range(1, Data.BOARD_H - 1))
		if EnemyAI.enemy_at(s, t) >= 0 or EnemyAI.player_at(s, t) >= 0: continue
		if s["gears"].any(func(g): return g["pos"] == t): continue
		var d: Vector2i = dirs[rng.randi_range(0, 3)]
		s["gears"].append({"pos": t, "dir": d})
		n -= 1

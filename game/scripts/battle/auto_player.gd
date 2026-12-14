extends RefCounted
## 試し用の自動の手(--auto のとき・画面の試し)。人がタップするのと同じ順で使えるよう、出すカードの列を返す。
## 予告のマスにいれば外へ歩く → 縫う(HP がいちばん少ない敵。2 人が同じ敵をねらうので連携になる)→ 残りは灯す。
## lose = true(--lose・負けの画面の試し):わざと負ける。予告のマスへ歩いて入り、守りも攻めもしない。

const Data := preload("res://rules/data/battle_data.gd")
const EnemyAI := preload("res://rules/enemy_ai.gd")
const DIRS := [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]

static func plan(s: Dictionary, seat: int, lose := false) -> Array:
	var p: Dictionary = s["players"][seat]
	if p["hp"] <= 0: return []
	if lose: return _plan_lose(s, p)
	var hand: Array = p["hand"].duplicate()
	var energy: int = p["energy"]
	var out := []
	var danger := {}
	var occupied := {}
	for e in s["enemies"]:
		if e["hp"] > 0:
			occupied[e["pos"]] = true
			for t in e["intent"]: danger[t] = true
	var pos: Vector2i = p["pos"]
	if danger.has(pos) and hand.has("aruku"):
		for d in DIRS:
			var n: Vector2i = pos + d
			if EnemyAI.inside(n) and not occupied.has(n) and not danger.has(n):
				out.append({"card": "aruku", "dir": d}); hand.erase("aruku"); energy -= 1; pos = n
				break
	var target := -1
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if e["hp"] > 0 and (target < 0 or e["hp"] < s["enemies"][target]["hp"]): target = k
	while energy > 0 and target >= 0 and hand.has("nuu"):
		out.append({"card": "nuu", "target": target}); hand.erase("nuu"); energy -= 1
	if danger.has(pos):
		while energy > 0 and hand.has("tomosu"):
			out.append({"card": "tomosu"}); hand.erase("tomosu"); energy -= 1
	return out

static func _plan_lose(s: Dictionary, p: Dictionary) -> Array:
	var danger := {}
	var occupied := {}
	for e in s["enemies"]:
		if e["hp"] > 0:
			occupied[e["pos"]] = true
			for t in e["intent"]: danger[t] = true
	var pos: Vector2i = p["pos"]
	if danger.has(pos) or not p["hand"].has("aruku"): return []
	for d in DIRS:
		var n: Vector2i = pos + d
		if EnemyAI.inside(n) and not occupied.has(n) and danger.has(n):
			return [{"card": "aruku", "dir": d}]
	return []

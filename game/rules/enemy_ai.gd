# 敵の予告(次のターンにねらうマス)を決める。動く敵(とぶ・走る・近づく)・ためる敵・ねじを巻く敵・しっぽでつながる王さまも。
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")

const CROSS := [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const XS := [Vector2i.ZERO, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
const STEPS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

static func inside(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < Data.BOARD_W and t.y < Data.BOARD_H

static func size_of(e: Dictionary) -> int:
	return int(Data.ENEMIES[e["kind"]].get("size", 1))

## その敵がマス t に立っているか(2×2 の敵は 4 マス)
static func occupies(e: Dictionary, t: Vector2i) -> bool:
	var n := size_of(e)
	var p: Vector2i = e["pos"]
	return t.x >= p.x and t.y >= p.y and t.x < p.x + n and t.y < p.y + n

static func tiles_of(e: Dictionary) -> Array:
	var out := []
	for dy in size_of(e):
		for dx in size_of(e):
			out.append(e["pos"] + Vector2i(dx, dy))
	return out

## 生きている敵のいるマスか
static func enemy_at(s: Dictionary, t: Vector2i, except := -1) -> int:
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if k != except and e["hp"] > 0 and occupies(e, t):
			return k
	return -1

static func player_at(s: Dictionary, t: Vector2i) -> int:
	for i in s["players"].size():
		if s["players"][i]["hp"] > 0 and s["players"][i]["pos"] == t:
			return i
	return -1

# aim_rate の割合で「生きている人のマス」を中心にし、ほかは盤のどこかを乱数で決める。
# ねらう人は敵の番号 slot で分ける(0 番 → 生きている 1 人目、1 番 → 2 人目、…)。2 人とも動かないとよけられない。
# rate < 0 なら data の aim_rate(テストは直接わたす)。aim_rate が 0 なら乱数を余分に使わない(前と同じ結果)。
static func choose_intent(enemy: Dictionary, rng: RandomNumberGenerator, players: Array = [],
		slot: int = 0, rate: float = -1.0) -> Array:
	return _choose(enemy, rng, players, slot, rate)["tiles"]

# 次のターンの準備:動く敵は動き、予告のマス(intent)・ねらう人(aim。-1 = どこか)・次のダメージ(dmg)を敵に書く。
# dmg は本体の乱数を使わず、種・ターン・敵の番号から決める(予告の並びを前と同じに保つ)。
# s = 戦いの状態(筋書き・ほかの敵・しっぽ。無くてもよい)
static func prepare(enemy: Dictionary, rng: RandomNumberGenerator, players: Array, slot: int,
		seed_value: int, turn: int, s: Dictionary = {}) -> void:
	var info: Dictionary = Data.ENEMIES[enemy["kind"]]
	if info.has("wind"):   # ねじを巻くターン:攻撃しない(予告なし)。のこりのターンはツムギだけに見える
		var w: int = info["wind"]
		enemy["winding"] = turn % w == 0
		enemy["wind_in"] = (w - turn % w) % w
		if enemy["winding"]:
			enemy["intent"] = []
			enemy["aim"] = -1
			enemy["dmg"] = 0
			return
	var scripted = _script_at(s, turn, slot)
	var c: Dictionary
	if scripted != null:   # 筋書き(練習の戦い):決めたマスを中心に。ダメージは揺らさない
		var center: Vector2i = scripted if scripted is Vector2i else players[int(scripted)]["pos"]
		_move_before(enemy, rng, s, slot, center, turn)
		c = {"tiles": shape_tiles(enemy, center, rng), "aim": -1}
		for i in players.size():
			if players[i]["hp"] > 0 and c["tiles"].has(players[i]["pos"]): c["aim"] = i; break
	else:
		c = _choose(enemy, rng, players, slot, -1.0, s, turn)
	enemy["intent"] = c["tiles"]
	enemy["aim"] = c["aim"]
	if info.has("every"):
		enemy["wait"] = int(info["every"]) - 1
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([seed_value, turn, slot, "dmg"])
	var base: int = int(info["damage"])
	if scripted != null or s.get("script", []).size() >= turn:
		enemy["dmg"] = base
	else:
		enemy["dmg"] = base + int(Data.DAMAGE_ROLL[roll.randi_range(0, Data.DAMAGE_ROLL.size() - 1)])
	if enemy["dmg"] < 1: enemy["dmg"] = 1

static func _script_at(s: Dictionary, turn: int, slot: int):
	var sc: Array = s.get("script", [])
	if turn < 1 or turn > sc.size(): return null
	var at: Dictionary = sc[turn - 1].get("at", {})
	return at.get(slot)

# ほつれ:そのターンに「縫う」を FRAY_RATE 倍で受ける敵の番号(生きている敵から種で。いなければ -1)。筋書きがあればそれ
static func choose_fray(s: Dictionary) -> int:
	if not s.get("fray_on", true):
		return -1
	var alive := []
	for k in s["enemies"].size():
		if s["enemies"][k]["hp"] > 0:
			alive.append(k)
	if alive.is_empty():
		return -1
	var sc: Array = s.get("script", [])
	var t: int = s["turn"]
	if t >= 1 and t <= sc.size() and sc[t - 1].has("fray") and alive.has(sc[t - 1]["fray"]):
		return sc[t - 1]["fray"]
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([s["seed"], s["turn"], "fray"])
	return alive[roll.randi_range(0, alive.size() - 1)]

static func _choose(enemy: Dictionary, rng: RandomNumberGenerator, players: Array, slot: int, rate: float,
		s: Dictionary = {}, turn := 1) -> Dictionary:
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
	if info["intent"] in ["row", "rows2"]:
		var y: int = center.y if center != null else rng.randi_range(0, Data.BOARD_H - 1)
		center = Vector2i(0, y)
	elif info["intent"] in ["col", "cols2"]:
		var x: int = center.x if center != null else rng.randi_range(0, Data.BOARD_W - 1)
		center = Vector2i(x, 0)
	elif center == null:
		center = Vector2i(rng.randi_range(0, Data.BOARD_W - 1), rng.randi_range(0, Data.BOARD_H - 1))
	_move_before(enemy, rng, s, slot, center, turn)
	var tiles := shape_tiles(enemy, center, rng, players)
	return {"tiles": tiles, "aim": aim}

## 予告の形をマスにする(center = 中心のマス。横の列は y・縦の列は x だけ使う)
static func shape_tiles(enemy: Dictionary, center: Vector2i, rng: RandomNumberGenerator = null, players: Array = []) -> Array:
	var info: Dictionary = Data.ENEMIES[enemy["kind"]]
	var tiles := []
	match info["intent"]:
		"row":
			for x in Data.BOARD_W: tiles.append(Vector2i(x, center.y))
		"rows2":
			var y2: int = center.y - 1 if center.y >= Data.BOARD_H - 1 else center.y + 1
			for y in [center.y, y2]:
				for x in Data.BOARD_W: tiles.append(Vector2i(x, y))
		"col":
			for y in Data.BOARD_H:
				var t := Vector2i(center.x, y)
				if not (enemy.has("pos") and occupies(enemy, t)): tiles.append(t)
		"cols2":
			var x2: int = center.x - 1 if center.x >= Data.BOARD_W - 1 else center.x + 1
			for x in [center.x, x2]:
				for y in Data.BOARD_H: tiles.append(Vector2i(x, y))
		"cross":
			for d in CROSS:
				if inside(center + d): tiles.append(center + d)
		"cross2":   # 十字を 2 つ:ねらった所と、もう 1 人(いなければ盤のどこか)
			var centers := [center]
			var other = null
			for p in players:
				if p["hp"] > 0 and p["pos"] != center: other = p["pos"]
			if other == null and rng != null:
				other = Vector2i(rng.randi_range(0, Data.BOARD_W - 1), rng.randi_range(0, Data.BOARD_H - 1))
			if other != null: centers.append(other)
			for c in centers:
				for d in CROSS:
					var t: Vector2i = c + d
					if inside(t) and not tiles.has(t): tiles.append(t)
		"x":
			for d in XS:
				if inside(center + d): tiles.append(center + d)
		"box":
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var t: Vector2i = center + Vector2i(dx, dy)
					if inside(t): tiles.append(t)
		"ring":     # 自分のまわり 8 マス(近づいてから)
			var me: Vector2i = enemy.get("pos", center)
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var t: Vector2i = me + Vector2i(dx, dy)
					if (dx != 0 or dy != 0) and inside(t): tiles.append(t)
	return tiles

## 予告を決める前に動く敵:hop(1 マスとぶ・乱数)/dash(前の予告の列へ走る)/approach(ねらう所へ 1 マス)。s が無ければ動かない
static func _move_before(enemy: Dictionary, rng: RandomNumberGenerator, s: Dictionary, slot: int, center: Vector2i, turn: int) -> void:
	if s.is_empty() or not enemy.has("pos"): return
	var how: String = Data.ENEMIES[enemy["kind"]].get("move", "")
	if how == "": return
	var first := turn <= 1   # 戦いのはじめの予告では動かない
	var free := func(t: Vector2i) -> bool:
		return inside(t) and enemy_at(s, t, slot) < 0 and player_at(s, t) < 0
	match how:
		"hop":
			if first: return
			var opts := []
			for d in STEPS:
				if free.call(enemy["pos"] + d): opts.append(enemy["pos"] + d)
			if not opts.is_empty(): enemy["pos"] = opts[rng.randi_range(0, opts.size() - 1)]
		"dash":
			if enemy.has("dash_x"):
				var goal := Vector2i(int(enemy["dash_x"]), enemy["pos"].y)
				var cur: Vector2i = enemy["pos"]
				var step := Vector2i(signi(goal.x - cur.x), 0)
				while cur != goal and free.call(cur + step): cur += step
				enemy["pos"] = cur
			enemy["dash_x"] = center.x
		"approach":
			if first: return
			var d: Vector2i = center - enemy["pos"]
			var step := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
			if step != Vector2i.ZERO and free.call(enemy["pos"] + step) and center != enemy["pos"] + step:
				enemy["pos"] += step

## しっぽの先(毎ターン種で。切れたしっぽは null)
static func choose_tails(s: Dictionary) -> void:
	if not s.has("tails"): return
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([s["seed"], s["turn"], "tail"])
	for i in s["tails"].size():
		if s["tails"][i] != null:
			var opts: Array = Data.KING_TAILS[i]
			s["tails"][i] = opts[roll.randi_range(0, opts.size() - 1)]

## 王さまの先頭(しっぽでつながっている間、この 1 体だけがたたく):まん中 → 左 → 右 の生きている体
static func king_leader(s: Dictionary) -> int:
	var kings := []
	for k in s["enemies"].size():
		if Data.ENEMIES[s["enemies"][k]["kind"]].get("king", false) and s["enemies"][k]["hp"] > 0: kings.append(k)
	if kings.is_empty(): return -1
	return kings[kings.size() / 2] if kings.size() == 3 else kings[0]

static func king_alive(s: Dictionary) -> int:
	var n := 0
	for e in s["enemies"]:
		if Data.ENEMIES[e["kind"]].get("king", false) and e["hp"] > 0: n += 1
	return n

## しっぽでつながっている間:先頭の 1 体だけが予告を持ち、ダメージは 生きている体の数 × damage(の揺れを足した物)。ほかの体は予告なし
static func king_fix(s: Dictionary) -> void:
	if not s.get("tied", false): return
	var lead := king_leader(s)
	var n := king_alive(s)
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if not Data.ENEMIES[e["kind"]].get("king", false) or e["hp"] <= 0: continue
		if k == lead:
			var base: int = Data.ENEMIES[e["kind"]]["damage"]
			e["dmg"] = int(round(base * n * Data.KING_TIE_RATE)) + (int(e["dmg"]) - base)
		else:
			e["intent"] = []
			e["dmg"] = 0
			e["aim"] = -1

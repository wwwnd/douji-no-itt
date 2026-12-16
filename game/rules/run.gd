# 1 回(ラン)の流れ:章の地図 → マス(戦い・強い敵・宝・ふしぎ・店・休む・ボス)→ ごほうび → … → ボス → 次の章。
# サーバーも手もとの試しもここを呼ぶ(ルールは全部ここと battle_*)。状態はただの Dictionary。乱数は種 1 つから(rng_state に続きを持つ)。
# 2 人の選び方:地図は 2 人が同じマスを押したら進む(ちがうときは相棒の選びが見える)。ごほうび・休む・店は席ごとに自分の分。ふしぎは 2 人が選んでから。
# くわしくは docs/設計図/章と地図.md
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")
const CD = preload("res://rules/data/chapter_data.gd")
const Setup = preload("res://rules/battle_setup.gd")
const Deck = preload("res://rules/deck.gd")


# ---- はじめ ----
# looks = 2 人の人形の見た目(0〜3。部屋で選ぶ・盤の形だけ。ルールには使わない)
static func new_run(seed_value: int, chapter := 1, looks: Array = []) -> Dictionary:
	var run := {"seed": seed_value, "rng_state": 0, "chapter": chapter, "step": 0, "phase": "map", "at": -1, "visited": [],
		"picks": [null, null], "players": [], "relics": [], "unlocked": [], "gifted": [], "offers": [[], []], "battle": {},
		"got": [{}, {}], "battles_won": 0, "turns": 0, "retries": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	run["rng_state"] = rng.state
	for i in Setup.DOLL_ORDER.size():
		var doll: String = Setup.DOLL_ORDER[i]
		var d: Dictionary = Data.DOLLS[doll]
		run["players"].append({"doll": doll, "hp": d["hp"], "max_hp": d["hp"], "gold": 0,
			"deck": (d["first_deck"] if chapter == 1 else d["deck"]).duplicate(), "next_block": 0,
			"look": int(looks[i]) if i < looks.size() else 0})
	if chapter > 1:   # 2 章から始める(テスト・釣り合いの試し):前の章でもらうはずの札も(山札は deck に入っている)
		for ch in chapter - 1:
			for step in CD.CHAPTERS[ch].get("fixed", []):
				if CD.BATTLES.get(step[1], {}).has("gift"): run["gifted"].append(step[1])
	_start_chapter(run, chapter)
	return run

static func _start_chapter(run: Dictionary, chapter: int) -> void:
	run["chapter"] = chapter
	run["map"] = build_map(map_seed(int(run["seed"]), chapter), chapter)
	run["at"] = -1
	run["visited"] = []
	run["phase"] = "map"
	run["picks"] = [null, null]
	for p in run["players"]:
		p["hp"] = mini(p["max_hp"], p["hp"] + int(ceil(p["max_hp"] * CD.CHAPTER_HEAL))) if chapter > 1 else p["hp"]
	run["checkpoint"] = {"players": run["players"].duplicate(true), "relics": run["relics"].duplicate(),
		"unlocked": run["unlocked"].duplicate(), "gifted": run["gifted"].duplicate()}
	run["step"] += 1

## 章の地図の種(1 回の種から。セーブから地図を作り直すときも同じ物:rules/run_save.gd)
static func map_seed(seed_value: int, chapter: int) -> int:
	return seed_value + chapter * 7919

static func chapter_info(run: Dictionary) -> Dictionary:
	return CD.CHAPTERS[clampi(int(run["chapter"]), 1, CD.CHAPTERS.size()) - 1]

static func _rng(run: Dictionary) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(run["seed"])
	rng.state = int(run["rng_state"])
	return rng

static func _save_rng(run: Dictionary, rng: RandomNumberGenerator) -> void:
	run["rng_state"] = rng.state

# ---- 地図 ----
# nodes:[{id, kind, battle, col, lane(0 = 上の道・1 = 下の道・0.5 = 1 本道), next:[id]}]・cols = 列の数(ボスまで)
static func build_map(seed_value: int, chapter: int) -> Dictionary:
	var info: Dictionary = CD.CHAPTERS[clampi(chapter, 1, CD.CHAPTERS.size()) - 1]
	var nodes := []
	if info.has("fixed"):
		for i in info["fixed"].size():
			var f: Array = info["fixed"][i]
			nodes.append({"id": i, "kind": f[0], "battle": f[1], "event": "", "col": i, "lane": 0.5,
				"next": [i + 1] if i + 1 < info["fixed"].size() else []})
		return {"nodes": nodes, "cols": nodes.size()}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var battles: Array = info["battles"].duplicate()
	Deck.shuffle(battles, rng)
	var events: Array = info.get("events", []).duplicate()
	Deck.shuffle(events, rng)
	var forks: Array = info["fork"].duplicate(true)
	Deck.shuffle(forks, rng)
	var add := func(kind: String, col: int, lane: float) -> int:
		var n := {"id": nodes.size(), "kind": kind, "battle": "", "event": "", "col": col, "lane": lane, "next": []}
		match kind:
			"battle": n["battle"] = battles.pop_front() if not battles.is_empty() else info["battles"][0]
			"elite": n["battle"] = info["elite"]
			"boss": n["battle"] = info["boss"]
			"event": n["event"] = events.pop_front() if not events.is_empty() else info["events"][0]
		nodes.append(n)
		return n["id"]
	var prev := []
	var col := 0
	for k in info["first"]:
		var id: int = add.call(k, col, 0.5)
		for p in prev: nodes[p]["next"].append(id)
		prev = [id]; col += 1
	var ends := []
	for lane in 2:
		var last: Array = prev.duplicate()
		var c := col
		for k in forks[lane]:
			var id: int = add.call(k, c, float(lane))
			for p in last: nodes[p]["next"].append(id)
			last = [id]; c += 1
		ends.append_array(last)
	col += forks[0].size()
	prev = ends
	for k in info["last"]:
		var id: int = add.call(k, col, 0.5)
		for p in prev: nodes[p]["next"].append(id)
		prev = [id]; col += 1
	return {"nodes": nodes, "cols": col}

## いま選べるマス(はじめは 1 列目)
static func choices(run: Dictionary) -> Array:
	if run["phase"] != "map": return []
	var out := []
	if int(run["at"]) < 0:
		for n in run["map"]["nodes"]:
			if n["col"] == 0: out.append(n["id"])
		return out
	return run["map"]["nodes"][run["at"]]["next"].duplicate()

static func node(run: Dictionary, id: int) -> Dictionary:
	return run["map"]["nodes"][id]

# ---- 2 人の選び(サーバーの "choose")----
# pick:地図 "<マスの番号>"/ごほうび "card:<i>" "skip"/宝・章の終わり "ok"/休む "heal" "up:<札>"/店 "card:<i>" "relic" "remove:<札>" "done"/ふしぎ "a" "b" のあと "ok"
# 返す値:"" = 受けた・ほかはわけ(bad_pick など)。run はその場で書きかえる
static func choose(run: Dictionary, seat: int, pick) -> String:
	if not (pick is String) or seat < 0 or seat > 1:
		return "bad_pick"
	match run["phase"]:
		"map": return _choose_map(run, seat, pick)
		"reward": return _choose_reward(run, seat, pick)
		"treasure", "chapter_clear": return _choose_ok(run, seat, pick)
		"rest": return _choose_rest(run, seat, pick)
		"shop": return _choose_shop(run, seat, pick)
		"event": return _choose_event(run, seat, pick)
	return "bad_phase"

static func _choose_map(run: Dictionary, seat: int, pick: String) -> String:
	if not pick.is_valid_int() or not choices(run).has(int(pick)):
		return "bad_pick"
	run["picks"][seat] = int(pick)
	if run["picks"][0] != null and run["picks"][0] == run["picks"][1]:
		_enter(run, int(pick))
	return ""

static func _both(run: Dictionary) -> bool:
	return run["picks"][0] != null and run["picks"][1] != null

static func _choose_ok(run: Dictionary, seat: int, pick: String) -> String:
	if pick != "ok": return "bad_pick"
	run["picks"][seat] = "ok"
	if _both(run):
		if run["phase"] == "chapter_clear": _start_chapter(run, int(run["chapter"]) + 1)
		else: _to_map(run)
	return ""

static func _choose_reward(run: Dictionary, seat: int, pick: String) -> String:
	if run["picks"][seat] != null: return "already"
	var p: Dictionary = run["players"][seat]
	if pick.begins_with("card:"):
		var i := int(pick.substr(5))
		var offers: Array = run["offers"][seat]
		if not pick.substr(5).is_valid_int() or i < 0 or i >= offers.size(): return "bad_pick"
		p["deck"].append(offers[i])
		run["got"][seat] = {"card": offers[i]}
	elif pick != "skip":
		return "bad_pick"
	run["picks"][seat] = pick
	if _both(run):
		var n := node(run, run["at"])
		if n["kind"] == "boss":
			run["phase"] = "chapter_clear" if int(run["chapter"]) < CD.CHAPTERS.size() else "clear"
			run["picks"] = [null, null]
			run["step"] += 1
		else:
			_to_map(run)
	return ""

static func _choose_rest(run: Dictionary, seat: int, pick: String) -> String:
	if run["picks"][seat] != null: return "already"
	var p: Dictionary = run["players"][seat]
	if pick == "heal":
		p["hp"] = mini(p["max_hp"], p["hp"] + CD.REST_HEAL)
		run["got"][seat] = {"hp": CD.REST_HEAL}
	elif pick.begins_with("up:"):
		var id := pick.substr(3)
		if not can_upgrade(p, id): return "bad_pick"
		p["deck"][p["deck"].find(id)] = id + Data.UP_MARK
		run["got"][seat] = {"up": id + Data.UP_MARK}
	else:
		return "bad_pick"
	run["picks"][seat] = pick
	if _both(run): _to_map(run)
	return ""

static func can_upgrade(p: Dictionary, id: String) -> bool:
	return p["deck"].has(id) and not id.ends_with(Data.UP_MARK) and Data.has_card(id + Data.UP_MARK)

## 休むで強くできる札(重ならない名前)
static func upgradable(p: Dictionary) -> Array:
	var out := []
	for c in p["deck"]:
		if can_upgrade(p, c) and not out.has(c): out.append(c)
	return out

static func _choose_shop(run: Dictionary, seat: int, pick: String) -> String:
	if run["picks"][seat] != null: return "already"
	var p: Dictionary = run["players"][seat]
	var shop: Dictionary = run["shop"]
	if pick == "done":
		run["picks"][seat] = "done"
		if _both(run): _to_map(run)
		return ""
	if pick.begins_with("card:") and pick.substr(5).is_valid_int():
		var i := int(pick.substr(5))
		var offers: Array = run["offers"][seat]
		if i < 0 or i >= offers.size() or offers[i].get("sold", false): return "bad_pick"
		if p["gold"] < offers[i]["price"]: return "no_gold"
		p["gold"] -= offers[i]["price"]
		p["deck"].append(offers[i]["card"])
		offers[i]["sold"] = true
		run["got"][seat] = {"card": offers[i]["card"]}
	elif pick == "relic":
		if shop.get("relic", "") == "" or shop.get("relic_sold", false): return "bad_pick"
		if p["gold"] < CD.PRICE["relic"]: return "no_gold"
		p["gold"] -= CD.PRICE["relic"]
		run["relics"].append(shop["relic"])
		_relic_now(run, shop["relic"])
		shop["relic_sold"] = true
		run["got"][seat] = {"relic": shop["relic"]}
	elif pick.begins_with("remove:"):
		var id := pick.substr(7)
		if shop["removed"][seat] or not p["deck"].has(id) or p["deck"].size() <= Data.HAND_SIZE: return "bad_pick"
		if p["gold"] < CD.PRICE["remove"]: return "no_gold"
		p["gold"] -= CD.PRICE["remove"]
		p["deck"].erase(id)
		shop["removed"][seat] = true
		run["got"][seat] = {"removed": id}
	else:
		return "bad_pick"
	run["step"] += 1
	return ""

static func _choose_event(run: Dictionary, seat: int, pick: String) -> String:
	var ev: Dictionary = run["event"]
	if ev.get("done", false):
		return _choose_ok(run, seat, pick)
	if run["picks"][seat] != null: return "already"
	if not pick in ["a", "b"]: return "bad_pick"
	var e: Dictionary = CD.EVENTS[ev["key"]]
	if run["players"][seat]["gold"] < int(e[pick].get("gold_need", 0)): return "no_gold"
	run["picks"][seat] = pick
	if _both(run):
		var same: bool = run["picks"][0] == run["picks"][1]
		var rng := _rng(run)
		var relic_given := false
		ev["result"] = [{}, {}]
		ev["same"] = same
		for i in 2:
			var ch: String = run["picks"][i]
			var fx: Dictionary = e[ch]["fx"].duplicate()
			if same:   # おそろい:same のおまけを足す
				var extra: Dictionary = e["same"].get(ch, {})
				for k in extra:
					fx[k] = fx[k] + extra[k] if fx.has(k) and fx[k] is int and extra[k] is int else extra[k]
			if fx.has("relic") and relic_given:   # 遺物は 2 人で 1 つ
				fx.erase("relic")
			ev["result"][i] = _apply_fx(run, i, fx, rng)
			if ev["result"][i].has("relic"): relic_given = true
		_save_rng(run, rng)
		ev["done"] = true
		run["picks"] = [null, null]
		run["step"] += 1
	return ""

# ふしぎの効きめを席 i に(おきたことを返す:{hp, gold, card, up, removed, next_block, relic})
static func _apply_fx(run: Dictionary, i: int, fx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var p: Dictionary = run["players"][i]
	var out := {}
	for k in fx:
		match k:
			"hp":
				var before: int = p["hp"]
				p["hp"] = clampi(p["hp"] + int(fx[k]), 1, p["max_hp"])
				out["hp"] = p["hp"] - before
			"gold":
				p["gold"] = maxi(0, p["gold"] + int(fx[k]))
				out["gold"] = int(fx[k])
			"next_block":
				p["next_block"] += int(fx[k]); out["next_block"] = int(fx[k])
			"card":
				var pool := card_pool(run, i, str(fx[k]))
				if not pool.is_empty():
					var c: String = pool[rng.randi_range(0, pool.size() - 1)]
					p["deck"].append(c); out["card"] = c
			"upgrade":
				var ups := upgradable(p)
				if not ups.is_empty():
					var c: String = ups[rng.randi_range(0, ups.size() - 1)]
					p["deck"][p["deck"].find(c)] = c + Data.UP_MARK; out["up"] = c + Data.UP_MARK
			"remove":
				for c in CD.REMOVABLE:
					if p["deck"].has(c) and p["deck"].size() > Data.HAND_SIZE:
						p["deck"].erase(c); out["removed"] = c; break
			"relic":
				var r := _new_relic(run, rng)
				if r != "":
					run["relics"].append(r); _relic_now(run, r); out["relic"] = r
	return out

## 札の候補:kind = "pool"(この人形と共通の札で、出るようになった物)・"attack"・"guard"(守り・ずらす)・"rare"(宝)
static func card_pool(run: Dictionary, seat: int, kind: String = "pool") -> Array:
	var doll: String = run["players"][seat]["doll"]
	var all: bool = chapter_info(run).get("unlock_all", false)
	var out := []
	for id in Data.CARDS:
		var c: Dictionary = Data.CARDS[id]
		if not (c["doll"] == doll or c["doll"] == "any"): continue
		if c["rare"] == "start": continue
		if not all and not run["unlocked"].has(id): continue
		match kind:
			"attack", "guard": if not c["kind"] in CD.CARD_POOL_KINDS[kind]: continue
			"rare": if c["rare"] != "rare": continue
			_: if c["rare"] == "rare" and not all: continue
		out.append(id)
	if out.is_empty():
		out.append(Data.DOLLS[doll]["fill"][0])
	return out

## 札を n 枚(重ならない・宝は RARE_WEIGHT の重さ)。候補が足りなければ はじめの札でうめる
static func roll_cards(run: Dictionary, seat: int, n: int, rng: RandomNumberGenerator) -> Array:
	var pool := card_pool(run, seat)
	var out := []
	var tries := 0
	while out.size() < n and tries < 60:
		tries += 1
		var common := pool.filter(func(c): return Data.CARDS[c]["rare"] != "rare" and not out.has(c))
		var rare := pool.filter(func(c): return Data.CARDS[c]["rare"] == "rare" and not out.has(c))
		var from: Array = rare if not rare.is_empty() and (common.is_empty() or rng.randi_range(1, 100) <= CD.RARE_WEIGHT) else common
		if from.is_empty(): break
		out.append(from[rng.randi_range(0, from.size() - 1)])
	var doll: String = run["players"][seat]["doll"]
	for c in Data.DOLLS[doll]["fill"]:
		if out.size() >= n: break
		if not out.has(c): out.append(c)
	return out

static func _new_relic(run: Dictionary, rng: RandomNumberGenerator) -> String:
	var left := []
	for r in Data.RELICS:
		if not run["relics"].has(r): left.append(r)
	if left.is_empty(): return ""
	return left[rng.randi_range(0, left.size() - 1)]

# 遺物を手に入れたときにすぐ効く物(最大 HP)
static func _relic_now(run: Dictionary, r: String) -> void:
	var add: int = int(Data.RELICS[r]["fx"].get("max_hp", 0))
	if add > 0:
		for p in run["players"]:
			p["max_hp"] += add; p["hp"] += add

static func _to_map(run: Dictionary) -> void:
	run["phase"] = "map"
	run["picks"] = [null, null]
	run["offers"] = [[], []]
	run["step"] += 1

# ---- マスに入る ----
static func _enter(run: Dictionary, id: int) -> void:
	var n := node(run, id)
	run["at"] = id
	run["visited"].append(id)
	run["picks"] = [null, null]
	run["got"] = [{}, {}]
	run["step"] += 1
	var rng := _rng(run)
	match n["kind"]:
		"battle", "elite", "boss":
			var b: Dictionary = CD.BATTLES[n["battle"]]
			if b.has("gift") and not run["gifted"].has(n["battle"]):
				run["gifted"].append(n["battle"])
				for i in 2:
					run["players"][i]["deck"].append_array(b["gift"][i])
			run["phase"] = "battle"
			run["battle"] = Setup.from_def(rng.randi(), n["battle"], run["players"],
				{"chapter": run["chapter"], "stage": n["col"] + 1, "stages": run["map"]["cols"], "timed": chapter_info(run).get("timed", true), "hp_rate": chapter_info(run).get("hp_rate", 1.0),
				"relics": run["relics"], "kind": n["kind"]})
			for p in run["players"]: p["next_block"] = 0
		"treasure":
			var r := _new_relic(run, rng)
			if r != "":
				run["relics"].append(r); _relic_now(run, r)
			run["got"] = [{"relic": r}, {"relic": r}]
			run["phase"] = "treasure"
		"rest":
			run["phase"] = "rest"
		"shop":
			run["shop"] = {"relic": _new_relic(run, rng), "relic_sold": false, "removed": [false, false]}
			for i in 2:
				var offers := []
				for c in roll_cards(run, i, CD.SHOP_CARDS, rng):
					offers.append({"card": c, "price": CD.PRICE[Data.CARDS[c]["rare"] if Data.CARDS[c]["rare"] == "rare" else "common"], "sold": false})
				run["offers"][i] = offers
			run["phase"] = "shop"
		"event":
			run["event"] = {"key": n["event"], "done": false}
			run["phase"] = "event"
	_save_rng(run, rng)

# ---- 戦いのあと(2 人とも「次へ」「もう一度」を押したら)----
# 勝ち:HP を 1 回へもどし(倒れていた人は 1)、糸巻き・遺物・思い出の品・ごほうびの札 → reward。負け:この章のはじめから(山札・HP・遺物は章のはじめの形)
static func finish_battle(run: Dictionary) -> void:
	var b: Dictionary = run["battle"]
	if b.is_empty() or b.get("result", "") == "": return
	run["turns"] += int(b["turn"])
	if b["result"] != "win":
		retry_chapter(run)
		return
	var n := node(run, run["at"])
	var rng := _rng(run)
	var heal := 0
	for r in run["relics"]: heal += int(Data.RELICS[r]["fx"].get("win_heal", 0))
	for i in 2:
		var p: Dictionary = run["players"][i]
		p["hp"] = mini(p["max_hp"], maxi(1, int(b["players"][i]["hp"])) + heal)
		p["gold"] += int(CD.GOLD.get(n["kind"], 0))
	for c in CD.BATTLES[n["battle"]].get("unlock", []):
		if not run["unlocked"].has(c): run["unlocked"].append(c)
	run["got"] = [{"gold": CD.GOLD.get(n["kind"], 0)}, {"gold": CD.GOLD.get(n["kind"], 0)}]
	var ks := str(CD.BATTLES[n["battle"]].get("keepsake", ""))
	if ks != "":     # 思い出の品:2 人とも同じ物(持っているかは各自の端末の部屋が見る。scripts/nest.gd)
		for g in run["got"]: g["keepsake"] = ks
	if n["kind"] == "elite":
		var r := _new_relic(run, rng)
		if r != "":
			run["relics"].append(r); _relic_now(run, r)
			for g in run["got"]: g["relic"] = r
	for i in 2:
		run["offers"][i] = roll_cards(run, i, CD.REWARD_CARDS, rng)
	_save_rng(run, rng)
	run["battles_won"] += 1
	run["battle"] = {}
	run["phase"] = "reward"
	run["picks"] = [null, null]
	run["step"] += 1

static func retry_chapter(run: Dictionary) -> void:
	var cp: Dictionary = run["checkpoint"]
	run["players"] = cp["players"].duplicate(true)
	run["relics"] = cp["relics"].duplicate()
	run["unlocked"] = cp["unlocked"].duplicate()
	run["gifted"] = cp["gifted"].duplicate()
	run["retries"] += 1
	run["battle"] = {}
	run["at"] = -1
	run["visited"] = []
	run["offers"] = [[], []]
	run["phase"] = "map"
	run["picks"] = [null, null]
	run["step"] += 1

# ---- 席ごとに送る形(相棒のごほうびの札・山札の中身は数だけ。地図の選びは 2 人とも見える)----
static func view_for(run: Dictionary, seat: int) -> Dictionary:
	var v: Dictionary = run.duplicate(true)
	for k in ["seed", "rng_state", "checkpoint", "battle"]: v.erase(k)
	for i in 2:
		if i != seat:
			v["players"][i]["deck_count"] = v["players"][i]["deck"].size()
			v["players"][i].erase("deck")
			v["offers"][i] = v["offers"][i].size()
	if v["phase"] != "map":
		v["picks"][1 - seat] = v["picks"][1 - seat] != null
	v["choices"] = choices(run)
	return v

# ---- 試し用:その戦いのマスへ飛ぶ(地図に無ければ、はじめの戦いのマスをその戦いにする)。画面の点検・手もとの試し ----
static func jump_to(run: Dictionary, key: String) -> void:
	var id := -1
	for n in run["map"]["nodes"]:
		if n["battle"] == key: id = n["id"]; break
	if id < 0:
		for n in run["map"]["nodes"]:
			if n["kind"] == "battle": n["battle"] = key; id = n["id"]; break
	_enter(run, id)

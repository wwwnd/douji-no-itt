# 2 人セットのセーブ(途中の続き)の形。1 回(rules/run.gd の run)から「続きに要る物」だけ取り出す(pack)/
# 端末から来た物を確かめて 1 回にもどす(unpack。形がおかしければ {}。サーバーが落ちないように中身を全部見る)。
# 残すのは地図・ごほうび・休む・宝・店・ふしぎ・章の終わりの場面だけ(戦いの途中は相棒にしか見えない物が入るので残さない)。
# 地図は種と章から作り直せるので入れない。種と乱数の続き(64 ビット)は JSON の数だと くずれるので字にする。
# くわしくは docs/設計図/部屋.md の「2 人のセーブ」
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")
const CD = preload("res://rules/data/chapter_data.gd")
const Setup = preload("res://rules/battle_setup.gd")
const Run = preload("res://rules/run.gd")

const VERSION := 1
const PHASES := ["map", "reward", "treasure", "rest", "shop", "event", "chapter_clear"]   # 残せる場面
const INTS := ["chapter", "step", "at", "battles_won", "turns", "retries"]
const MAX_LIST := 200        # 山札・行ったマスなどの長さの上限(形の点検)

## 残せる場面か(戦い・全部クリアは残さない)
static func can_pack(run: Dictionary) -> bool:
	return PHASES.has(str(run.get("phase", "")))

## 1 回 → セーブ(地図・戦いを外し、種と乱数は字に)。残せない場面なら {}
static func pack(run: Dictionary) -> Dictionary:
	if not can_pack(run): return {}
	var d: Dictionary = run.duplicate(true)
	d.erase("map"); d.erase("battle")
	d["seed"] = str(run["seed"]); d["rng_state"] = str(run["rng_state"])
	d["v"] = VERSION
	return d

## セーブ → 1 回(地図を作り直す)。形がおかしければ {}
static func unpack(raw) -> Dictionary:
	if not (raw is Dictionary) or int(raw.get("v", 0)) != VERSION: return {}
	var d: Dictionary = raw.duplicate(true)
	if not (d.get("seed") is String and str(d["seed"]).is_valid_int()) or not (d.get("rng_state") is String and str(d["rng_state"]).is_valid_int()): return {}
	for k in INTS:
		if not (d.get(k) is int): return {}
	var phase := str(d.get("phase", ""))
	var chapter: int = d["chapter"]
	if not PHASES.has(phase) or chapter < 1 or chapter > CD.CHAPTERS.size() or d["step"] < 0: return {}
	var run := {"seed": int(d["seed"]), "rng_state": int(d["rng_state"]), "phase": phase, "battle": {}}
	for k in INTS: run[k] = d[k]
	run["map"] = Run.build_map(Run.map_seed(run["seed"], chapter), chapter)
	var n_nodes: int = run["map"]["nodes"].size()
	if run["at"] < -1 or run["at"] >= n_nodes: return {}
	if phase != "map" and phase != "chapter_clear" and run["at"] < 0: return {}
	var visited = _ints(d.get("visited"), n_nodes)
	if visited == null: return {}
	run["visited"] = visited
	var players = _players(d.get("players"))
	if players == null: return {}
	run["players"] = players
	for k in ["relics", "unlocked", "gifted"]:
		var l = _ids(d.get(k), k)
		if l == null: return {}
		run[k] = l
	var cp = d.get("checkpoint")
	if not (cp is Dictionary): return {}
	var cpp = _players(cp.get("players"))
	if cpp == null: return {}
	run["checkpoint"] = {"players": cpp}
	for k in ["relics", "unlocked", "gifted"]:
		var l = _ids(cp.get(k), k)
		if l == null: return {}
		run["checkpoint"][k] = l
	# 選び:地図は 2 人とも選び直す。ほかの場面は「もう選んだか」を残す(ごほうびを 2 回もらわない)
	var picks = d.get("picks")
	if not (picks is Array) or picks.size() != 2: return {}
	run["picks"] = [null, null]
	if phase != "map":
		for i in 2:
			if picks[i] != null and not (picks[i] is String and str(picks[i]).length() <= 40): return {}
			run["picks"][i] = picks[i]
	var got = d.get("got")
	if not (got is Array) or got.size() != 2: return {}
	run["got"] = [_got(got[0]), _got(got[1])]
	var offers = d.get("offers")
	if not (offers is Array) or offers.size() != 2: return {}
	run["offers"] = [[], []]
	for i in 2:
		var o = _offers(offers[i], phase)
		if o == null: return {}
		run["offers"][i] = o
	if phase == "shop":
		var s = d.get("shop")
		if not (s is Dictionary) or not (s.get("relic") is String) or not (s.get("relic_sold") is bool): return {}
		if s["relic"] != "" and not Data.RELICS.has(s["relic"]): return {}
		var rm = s.get("removed")
		if not (rm is Array) or rm.size() != 2 or not (rm[0] is bool) or not (rm[1] is bool): return {}
		run["shop"] = {"relic": s["relic"], "relic_sold": s["relic_sold"], "removed": [rm[0], rm[1]]}
	if phase == "event":
		var e = d.get("event")
		if not (e is Dictionary) or not CD.EVENTS.has(str(e.get("key", ""))) or not (e.get("done") is bool): return {}
		run["event"] = {"key": str(e["key"]), "done": e["done"]}
		if e["done"]:
			var res = e.get("result")
			if not (res is Array) or res.size() != 2: return {}
			run["event"]["result"] = [_got(res[0]), _got(res[1])]
			run["event"]["same"] = bool(e.get("same", false))
	return run

# 0〜n-1 の数の列
static func _ints(raw, n: int):
	if not (raw is Array) or raw.size() > MAX_LIST: return null
	for x in raw:
		if not (x is int) or x < 0 or x >= n: return null
	return raw.duplicate()

# 名前の列(kind = relics:遺物・unlocked:札・gifted:戦い)
static func _ids(raw, kind: String):
	if not (raw is Array) or raw.size() > MAX_LIST: return null
	for x in raw:
		if not (x is String): return null
		match kind:
			"relics": if not Data.RELICS.has(x): return null
			"unlocked": if not Data.has_card(x): return null
			"gifted": if not CD.BATTLES.has(x): return null
	return raw.duplicate()

# 2 人の人形(席の順は DOLL_ORDER)
static func _players(raw):
	if not (raw is Array) or raw.size() != Setup.DOLL_ORDER.size(): return null
	var out := []
	for i in raw.size():
		var p = raw[i]
		if not (p is Dictionary) or p.get("doll") != Setup.DOLL_ORDER[i]: return null
		for k in ["hp", "max_hp", "gold", "next_block", "look"]:
			if not (p.get(k) is int) or p[k] < 0: return null
		if p["max_hp"] < 1 or p["hp"] > p["max_hp"]: return null
		var deck = p.get("deck")
		if not (deck is Array) or deck.size() > MAX_LIST: return null
		for c in deck:
			if not Data.has_card(c): return null
		out.append({"doll": p["doll"], "hp": p["hp"], "max_hp": p["max_hp"], "gold": p["gold"], "next_block": p["next_block"],
			"deck": deck.duplicate(), "look": p["look"]})   # 見た目の数の上限はサーバーが見る(room_server.gd の _look)
	return out

# もらった物の知らせ(画面に出すだけ):字と数だけ残す
static func _got(raw) -> Dictionary:
	var out := {}
	if not (raw is Dictionary): return out
	for k in raw:
		if k is String and k.length() <= 20 and (raw[k] is int or (raw[k] is String and str(raw[k]).length() <= 40)): out[k] = raw[k]
	return out

# ごほうびの札(名前)・店の札({card, price, sold})。ほかの場面は空
static func _offers(raw, phase: String):
	if not (raw is Array) or raw.size() > 10: return null
	if phase == "reward":
		for c in raw:
			if not Data.has_card(c): return null
		return raw.duplicate()
	if phase == "shop":
		var out := []
		for o in raw:
			if not (o is Dictionary) or not Data.has_card(o.get("card")) or not (o.get("price") is int) or o["price"] < 0 or not (o.get("sold") is bool): return null
			out.append({"card": o["card"], "price": o["price"], "sold": o["sold"]})
		return out
	return []

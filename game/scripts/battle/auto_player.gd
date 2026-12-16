extends RefCounted
## 自動の手(--auto のとき・画面の試し・釣り合いの試し tools/balance_sim.gd)。人がタップするのと同じ順で使えるよう、出すカードの列を返す。
## 予告のマスにいれば外へ歩く(歩けなければ照らす・灯台)→ しっぽが見えていれば しっぽのマスへ → 攻撃(ほつれの敵 か HP のいちばん少ない敵。
## 2 人が同じ敵をねらうので連携になる)→ まだ危なければ守り。札は種類(kind)で見る(強くした札・新しい札も使う)。
## lose = true(--lose・負けの画面の試し):わざと負ける。予告のマスへ歩いて入り、守りも攻めもしない。
## 見えない物があってよい(席ごとにふるい分けた状態):予告のマスが無いツムギは「ねらわれている(aim)」なら上か下へ歩く。
## 戦いの外(地図・ごほうび・休む・店・ふしぎ)の選びは pick_step。

const Data := preload("res://rules/data/battle_data.gd")
const EnemyAI := preload("res://rules/enemy_ai.gd")
const DIRS := [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]

static func _occupied(s: Dictionary, t: Vector2i) -> bool:
	for e in s["enemies"]:
		if e["hp"] > 0 and EnemyAI.occupies(e, t): return true
	return false

static func _danger(s: Dictionary) -> Dictionary:
	var d := {}
	for e in s["enemies"]:
		if e["hp"] > 0 and e.get("wait", 0) <= 0:
			for t in e.get("intent", []): d[t] = true
	return d

static func plan(s: Dictionary, seat: int, lose := false) -> Array:
	var p: Dictionary = s["players"][seat]
	if p["hp"] <= 0: return []
	if lose: return _plan_lose(s, p)
	var hand: Array = p["hand"].duplicate()
	var energy: int = p["energy"]
	var out := []
	var danger := _danger(s)
	var pos: Vector2i = p["pos"]
	var mate: Vector2i = s["players"][1 - seat]["pos"] if s["players"].size() == 2 else Vector2i(-9, -9)
	var free := func(t: Vector2i) -> bool: return EnemyAI.inside(t) and not _occupied(s, t) and t != mate
	var use := func(c: String, extra: Dictionary) -> void:
		var pl := {"card": c}
		pl.merge(extra)
		out.append(pl); hand.erase(c); energy -= int(Data.card(c)["cost"])
	var aimed := false
	for e in s["enemies"]:
		if e["hp"] > 0 and not e.has("intent") and e.get("aim", -1) == seat and e.get("wait", 0) <= 0: aimed = true
	# 1. 動く:しっぽ(見えていれば)> 危ないマスから出る > ねらわれている(マスが見えない)
	var goal := pos
	var tails: Array = s.get("tails", []) if s.get("tied", false) else []
	var want := []
	for t in tails:
		if t != null and not danger.has(t): want.append(t)
	if danger.has(pos) or aimed or not want.is_empty():
		var best := []   # [札, 向き, 行き先, 点]
		for c in hand:
			var cd := Data.card(c)
			if cd["kind"] != "move" or cd["cost"] > energy: continue
			for d in DIRS:
				var cur := pos
				for k in cd["steps"]:
					if free.call(cur + d): cur += d
				if cur == pos: continue
				var score := 0
				if want.has(cur) and _has_attack(hand, energy - cd["cost"]): score += 5
				if not danger.has(cur): score += 3
				if aimed and d in [Vector2i.UP, Vector2i.DOWN]: score += 1
				score -= cd["cost"]
				if best.is_empty() or score > best[3]: best = [c, d, cur, score]
		if not best.is_empty() and best[3] > 0:
			use.call(best[0], {"dir": best[1]}); goal = best[2]
	# 2. まだ危なければ:灯台(まわりの予告を消す)か 照らす(自分のマスから外す)
	if danger.has(goal):
		for c in hand.duplicate():
			var cd := Data.card(c)
			if cd["cost"] > energy: continue
			if cd["kind"] == "clear":
				use.call(c, {}); danger = {}; break
			if cd["kind"] == "shift":
				var k := _enemy_hitting(s, goal)
				if k >= 0:
					for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
						if not s["enemies"][k]["intent"].has(goal - d * int(cd["tiles"])):
							use.call(c, {"target": k, "dir": d}); danger.erase(goal); break
					break
	# 3. 攻撃(しっぽのマスなら しっぽも切れる)
	var target := -1
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if e["hp"] > 0 and (target < 0 or e["hp"] < s["enemies"][target]["hp"]): target = k
	var f: int = s.get("fray", -1)
	if f >= 0 and f < s["enemies"].size() and s["enemies"][f]["hp"] > 0: target = f
	var attacks := hand.filter(func(c): return Data.card(c)["kind"] == "attack")
	attacks.sort_custom(func(a, b): return _atk_value(a) > _atk_value(b))
	for c in attacks:
		if target < 0: break
		if Data.card(c)["cost"] <= energy: use.call(c, {"target": target})
	# 4. 守り・ひと休み
	var hurt: bool = p["hp"] * 2 < p.get("max_hp", 30)
	for c in hand.duplicate():
		var cd := Data.card(c)
		if cd["cost"] > energy: continue
		if cd["kind"] in ["guard", "guard_all"] and (danger.has(goal) or not s["enemies"][0].has("intent")): use.call(c, {})
		elif cd["kind"] == "heal" and hurt: use.call(c, {})
	return out

static func _has_attack(hand: Array, energy: int) -> bool:
	for c in hand:
		var cd := Data.card(c)
		if cd["kind"] == "attack" and cd["cost"] <= energy: return true
	return false

static func _atk_value(c: String) -> float:
	var cd := Data.card(c)
	return float(cd["damage"] * cd.get("hits", 1)) / maxf(1.0, cd["cost"])

static func _enemy_hitting(s: Dictionary, t: Vector2i) -> int:
	for k in s["enemies"].size():
		var e: Dictionary = s["enemies"][k]
		if e["hp"] > 0 and e.get("intent", []).has(t): return k
	return -1

static func _plan_lose(s: Dictionary, p: Dictionary) -> Array:
	var danger := _danger(s)
	var pos: Vector2i = p["pos"]
	if danger.has(pos): return []
	for c in p["hand"]:
		var cd := Data.card(c)
		if cd["kind"] != "move" or cd["cost"] > p["energy"]: continue
		for d in DIRS:
			var n: Vector2i = pos + d
			if EnemyAI.inside(n) and not _occupied(s, n) and danger.has(n):
				return [{"card": c, "dir": d}]
	return []

## 自動の相棒(と試しの自動の手)の選び。mine = 相棒の選び(地図・ふしぎは合わせる)
static func pick_step(v: Dictionary, me: int, mine := "") -> String:
	if v["picks"][me] != null and not (v["phase"] == "map"): return ""
	match v["phase"]:
		"map":
			if mine != "" and mine.is_valid_int(): return mine
			return str(v["choices"][0]) if not v["choices"].is_empty() else ""
		"reward": return "card:0" if v["offers"][me] is Array and not v["offers"][me].is_empty() else "skip"
		"treasure", "chapter_clear": return "ok"
		"rest":
			var p: Dictionary = v["players"][me]
			if p["hp"] * 2 < p["max_hp"] or not p.has("deck"): return "heal"
			for c in p["deck"]:
				if Data.has_card(c + Data.UP_MARK) and not c.ends_with(Data.UP_MARK): return "up:" + c
			return "heal"
		"shop": return "done"
		"event":
			if v.get("event", {}).get("done", false): return "ok"
			return mine if mine in ["a", "b"] else "a"
	return ""

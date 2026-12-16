extends RefCounted
## このターンに自分が選んでいる札(戦いの画面の「選ぶ」の決まりだけ。絵・音・通信は持たない)。
## 札を押す → 向き・ねらいが要る札は pending で待つ → マスを押すと plays に入る。決定で plays を送る。
## 画面(battle_screen.gd)は押されたら pick_card・pick_tile・undo を呼び、返る値で音と描き直しを決める。
## state = いま見せている戦いの状態(席ごとの形)。seat = 自分の席。

const Data := preload("res://rules/data/battle_data.gd")
const EnemyAI := preload("res://rules/enemy_ai.gd")

const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var state := {}
var seat := 0
var plays := []            # 選んだ札 [{card, dir?, target?, idx}](idx = 手札の何枚目)
var pending := {}          # 向き・ねらいを待っている札 {card, idx, need: "dir"/"target"/"shift_dir", target?}

## 新しいターン(状態が届いた・ターンが終わった)
func clear() -> void:
	plays.clear(); pending.clear()

## 相棒に「選んでいる」と送る枚数
func count() -> int:
	return plays.size() + (0 if pending.is_empty() else 1)

func energy_left() -> int:
	var e: int = state["players"][seat]["energy"]
	for p in plays: e -= Data.card(p["card"])["cost"]
	if not pending.is_empty(): e -= Data.card(pending["card"])["cost"]
	return e

func used(i: int) -> bool:
	if not pending.is_empty() and pending["idx"] == i: return true
	for p in plays: if p["idx"] == i: return true
	return false

## 手札の何枚目 → 選んだ順(1 から)
func order() -> Dictionary:
	var out := {}
	for n in plays.size(): out[plays[n]["idx"]] = n + 1
	if not pending.is_empty(): out[pending["idx"]] = plays.size() + 1
	return out

## 手札の i 枚目を押した。返す値 = 鳴らす音("" = 何も変わらない)
func pick_card(i: int) -> String:
	var hand: Array = state["players"][seat]["hand"]
	if i >= hand.size(): return ""
	if not pending.is_empty() and pending["idx"] == i:
		pending.clear()                     # もう一度で外す
		return "card_unselect"
	if used(i):
		for k in plays.size():
			if plays[k]["idx"] == i: plays.remove_at(k); break
		return "card_unselect"
	pending.clear()                         # ほかの札の向き待ちはやめる
	var card: String = hand[i]
	if energy_left() < Data.card(card)["cost"]: return ""
	var kind: String = Data.card(card)["kind"]
	var p := {"card": card, "idx": i}
	match kind:
		"move": pending = {"card": card, "idx": i, "need": "dir"}
		"attack", "shift":
			var alive := alive_enemies()
			if alive.size() == 1:
				p["target"] = alive[0]
				if kind == "shift": pending = {"card": card, "idx": i, "need": "shift_dir", "target": alive[0]}
			elif alive.size() > 1:
				pending = {"card": card, "idx": i, "need": "target"}
			else: return ""
	if pending.is_empty(): plays.append(p)
	return "card_select"

## マス t を押した(向き・ねらいを待っているとき)。返す値 = 変わったか
func pick_tile(t: Vector2i) -> bool:
	if pending.is_empty(): return false
	if not choices().has(t):
		# ずらすの向きを待つあいだに ほかの敵を押したら、その敵に選び直す(作者 2026-12-15「戻すを押すまで選び直せない」)
		var other := enemy_at(t)
		if pending["need"] == "shift_dir" and other >= 0 and other != int(pending["target"]) and alive_enemies().has(other):
			pending["target"] = other
			return true
		return false
	match pending["need"]:
		"dir":
			plays.append({"card": pending["card"], "idx": pending["idx"], "dir": t - planned_pos(seat, plays)})
			pending.clear()
		"target":
			var k := enemy_at(t)
			if Data.card(pending["card"])["kind"] == "shift":
				pending["need"] = "shift_dir"; pending["target"] = k
			else:
				plays.append({"card": pending["card"], "idx": pending["idx"], "target": k})
				pending.clear()
		"shift_dir":
			var c := intent_center(pending["target"])
			plays.append({"card": pending["card"], "idx": pending["idx"], "target": pending["target"], "dir": t - c})
			pending.clear()
	return true

## ↶ 戻す:選びかけの札をやめる → なければ最後に選んだ札を 1 つ戻す。返す値 = 変わったか
func undo() -> bool:
	if not pending.is_empty(): pending.clear()
	elif not plays.is_empty(): plays.pop_back()
	else: return false
	return true

## サーバーに送る形(idx は送らない)
func wire() -> Array:
	var out := []
	for p in plays:
		var w := {"card": p["card"]}
		if p.has("dir"): w["dir"] = p["dir"]
		if p.has("target"): w["target"] = p["target"]
		out.append(w)
	return out

## いま選べるマス
func choices() -> Array:
	var out := []
	if pending.is_empty(): return out
	match pending["need"]:
		"dir":
			var pos := planned_pos(seat, plays)
			for d in DIRS:
				var n: Vector2i = pos + d
				if EnemyAI.inside(n) and enemy_at(n) < 0: out.append(n)
		"target":
			for k in alive_enemies(): out.append(state["enemies"][k]["pos"])
		"shift_dir":
			var c := intent_center(pending["target"])
			for d in DIRS:
				if EnemyAI.inside(c + d): out.append(c + d)
	return out

func alive_enemies() -> Array:
	var out := []
	for k in state["enemies"].size():
		if state["enemies"][k]["hp"] > 0: out.append(k)
	return out

func enemy_at(t: Vector2i) -> int:
	return EnemyAI.enemy_at(state, t) if not state.is_empty() else -1

## 敵 k の予告のまん中のマス(ずらす札の向きの もと)
func intent_center(k: int) -> Vector2i:
	var tiles: Array = state["enemies"][k]["intent"]
	if tiles.is_empty(): return state["enemies"][k]["pos"]
	var s := Vector2.ZERO
	for t in tiles: s += Vector2(t)
	s /= tiles.size()
	return Vector2i(roundi(s.x), roundi(s.y))

## 歩く札を順に当てたあとの場所(盤の外と敵のマスには入れない)
func planned_pos(who: int, ps: Array) -> Vector2i:
	var pos: Vector2i = state["players"][who]["pos"]
	for p in ps:
		if Data.card(p["card"])["kind"] != "move" or not p.has("dir"): continue
		for k in Data.card(p["card"])["steps"]:
			var n: Vector2i = pos + p["dir"]
			if EnemyAI.inside(n) and enemy_at(n) < 0: pos = n
	return pos

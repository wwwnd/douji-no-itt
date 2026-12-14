# 1 ターンを解決する。サーバーも画面もこの関数を呼ぶ。
# 入力:今の状態 + 各プレイヤーのカード選択の配列(決めていない人は null か空)
# 出力:{"state": 新しい状態, "events": 起きたことの列(画面の動き用)}
# 選択の形:[{"card": "aruku", "dir": Vector2i.UP}, {"card": "nuu", "target": 0}, ...]
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")
const Deck = preload("res://rules/deck.gd")
const Phases = preload("res://rules/battle_phases.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")
const Setup = preload("res://rules/battle_setup.gd")

const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

static func resolve_turn(state: Dictionary, selections: Array) -> Dictionary:
	var s: Dictionary = state.duplicate(true)  # 元の状態は書きかえない
	var events := []
	if s["result"] != "":
		return {"state": s, "events": events}
	var rng := RandomNumberGenerator.new()
	rng.seed = s["seed"]
	rng.state = s["rng_state"]
	var plays := accept_plays(s, selections, events)
	Phases.move(s, plays, events)      # 1. 移動
	Phases.guard(s, plays, events)     # 2. 守り
	Phases.attack(s, plays, events)    # 3. 攻撃
	if s["result"] == "":
		Phases.enemies_act(s, rng, events)  # 4. 敵の行動
	if s["result"] == "":
		_end_turn(s, rng, events)
	s["rng_state"] = rng.state
	return {"state": s, "events": events}

# 出せるカードだけ残す(手札にある・力が足りる・形が正しい)
static func accept_plays(s: Dictionary, selections: Array, events: Array) -> Array:
	var out := []
	for i in s["players"].size():
		var p: Dictionary = s["players"][i]
		var sel = selections[i] if i < selections.size() else null
		var ok := []
		if p["hp"] > 0 and sel is Array:
			for play in sel:
				var why := _why_not(s, p, play)
				if why == "":
					var card := Data.card(play["card"])
					p["hand"].erase(play["card"])
					if card.get("exhaust", false):   # この戦いで 1 回だけ:捨て札に入れない
						if not p.has("gone"): p["gone"] = []
						p["gone"].append(play["card"])
					else:
						p["discard"].append(play["card"])
					p["energy"] -= card["cost"]
					ok.append(play)
				else:
					events.append({"type": "skip", "who": i, "play": play, "why": why})
		if ok.is_empty():
			events.append({"type": "pass", "who": i})
		out.append(ok)
	return out

static func _why_not(s: Dictionary, p: Dictionary, play) -> String:
	if not (play is Dictionary) or not Data.has_card(play.get("card")):
		return "bad_card"
	if not p["hand"].has(play["card"]):
		return "not_in_hand"
	var card: Dictionary = Data.card(play["card"])
	if p["energy"] < card["cost"]:
		return "no_energy"
	if card["kind"] in ["move", "shift"] and not DIRS.has(play.get("dir")):
		return "bad_dir"
	if card["kind"] in ["attack", "shift"]:
		var t = play.get("target")
		if not (t is int) or t < 0 or t >= s["enemies"].size() or s["enemies"][t]["hp"] <= 0:
			return "bad_target"
	return ""

# ターンの終わり:守りを消し、手札を捨てて 5 枚引き(筋書きの戦いは決めた札)、力を戻す。ほつれ・しっぽ・話してみよう を次のターンへ
static func _end_turn(s: Dictionary, rng: RandomNumberGenerator, events: Array) -> void:
	var next: int = s["turn"] + 1
	var sc: Array = s.get("script", [])
	var fixed: Array = sc[next - 1].get("hand", []) if next <= sc.size() else []
	for i in s["players"].size():
		var p: Dictionary = s["players"][i]
		p["block"] = 0
		Deck.discard_hand(p)
		if i < fixed.size():
			Deck.draw_fixed(p, fixed[i], Data.HAND_SIZE, rng, events, i)
		else:
			Deck.draw(p, Data.HAND_SIZE, rng, events, i)
		p["energy"] = Data.ENERGY
	s["turn"] = next
	s["fray"] = EnemyAI.choose_fray(s)
	EnemyAI.choose_tails(s)
	Setup.set_talk(s)
	events.append({"type": "turn_start", "turn": s["turn"]})

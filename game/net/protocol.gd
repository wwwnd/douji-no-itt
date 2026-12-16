# メッセージの形(サーバーと画面の両方が使う)。中身は JSON の文字。
# どのメッセージも {"v": 版, "t": 種類, ...}。Vector2i は {"x": 1, "y": 2} にして送る。
# くわしくは docs/設計図/通信.md
extends RefCounted

const NetData = preload("res://net/net_data.gd")
const SeatView = preload("res://rules/seat_view.gd")
const Run = preload("res://rules/run.gd")
const Setup = preload("res://rules/battle_setup.gd")

# Godot の値 → JSON にできる値(Vector2i を {"x","y"} に)
static func to_wire(v):
	if v is Vector2i:
		return {"x": v.x, "y": v.y}
	if v is Array:
		return v.map(func(x): return to_wire(x))
	if v is Dictionary:
		var out := {}
		for k in v:
			out[str(k)] = to_wire(v[k])
		return out
	return v

# JSON の値 → Godot の値({"x","y"} を Vector2i に、整数の float を int に)
static func from_wire(v):
	if v is float:
		return int(v) if v == floor(v) and absf(v) < 1e15 else v
	if v is Array:
		return v.map(func(x): return from_wire(x))
	if v is Dictionary:
		if v.size() == 2 and v.has("x") and v.has("y") and v["x"] is float and v["y"] is float:
			return Vector2i(int(v["x"]), int(v["y"]))
		var out := {}
		for k in v:
			out[k] = from_wire(v[k])
		return out
	return v

static func encode(t: String, body: Dictionary = {}) -> String:
	var msg: Dictionary = to_wire(body)
	msg["v"] = NetData.VERSION
	msg["t"] = t
	return JSON.stringify(msg)

# こわれていたら {} を返す。版がちがうときは {"t": "_version"}。
static func decode(text: String) -> Dictionary:
	if text.length() > NetData.MAX_MSG_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	var raw: Dictionary = json.data
	if not (raw.get("t") is String) or not (raw.get("v") is float):
		return {}
	if int(raw["v"]) != NetData.VERSION:
		return {"t": "_version"}
	return from_wire(raw)

# 選んだカードの形を点検する。おかしければ null。中身(手札にあるか等)はルールが見る。
static func check_plays(raw):
	if not (raw is Array) or raw.size() > NetData.MAX_PLAYS:
		return null
	var out := []
	for p in raw:
		if not (p is Dictionary) or not (p.get("card") is String):
			return null
		var play := {"card": p["card"]}
		if p.has("dir"):
			if not (p["dir"] is Vector2i):
				return null
			play["dir"] = p["dir"]
		if p.has("target"):
			if not (p["target"] is int):
				return null
			play["target"] = p["target"]
		out.append(play)
	return out

# 席 seat の客に送る状態:public_view のうえで、その席に見えない物を外す(rules/seat_view.gd)
static func seat_view(state: Dictionary, seat: int) -> Dictionary:
	return SeatView.state_for(public_view(state), seat)

# 乱数の種・山札の並びを隠した状態(山札は枚数だけ)。2 人とも見える形(手もとの試しの自動の手が使う)
static func public_view(state: Dictionary) -> Dictionary:
	var v: Dictionary = state.duplicate(true)
	v.erase("seed")
	v.erase("rng_state")
	v.erase("script")      # 筋書き(この先の予告・引く札)は送らない
	v.erase("talk_base")
	for p in v["players"]:
		p["draw_count"] = p["draw"].size()
		p.erase("draw")
	return v

# ---- 席ごとに送る中身(サーバーも通信なしの試しも、ここで作る。m = rules/match.gd)----

# "start"・"state"・"turn" の中身。時間なしのステージは turn_seconds = 0・seconds_left = 0
static func state_body(m, seat: int, seconds_left: float, turn_seconds: int) -> Dictionary:
	var timed := Setup.timed(m.state)
	return {"state": seat_view(m.state, seat), "turn": m.state["turn"],
		"seconds_left": maxf(0.0, seconds_left) if timed else 0.0, "turn_seconds": turn_seconds if timed else 0,
		"decided": m.picks.map(func(x): return x != null)}

# "turn" の中身:解決したターンと、その席に見える出来事
static func turn_body(m, seat: int, seconds_left: float, turn_seconds: int, resolved: int, events: Array) -> Dictionary:
	var body := state_body(m, seat, seconds_left, turn_seconds)
	body["resolved"] = resolved
	body["events"] = SeatView.events_for(events, seat)
	return body

# "run" の中身(地図・ごほうびなど)
static func run_body(m, seat: int) -> Dictionary:
	return {"run": Run.view_for(m.run, seat)}

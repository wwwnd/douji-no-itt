# 見える情報を 2 人で分ける:サーバーが席ごとに送る物をここでふるい分ける(ずるができないよう、見えない物は送らない)。
#  席 0 ともし守り:マスが見える(敵の予告 intent・王さまのしっぽ tails・歯車 gears)。数は見えない(次のダメージ dmg・ねらう人 aim・ほつれ fray・ためる wait・ねじ wind_in)。
#  席 1 針子:数が見える(dmg・aim・fray・wait・wind_in・しっぽの本数・歯車の数)。マスは見えない。
#  2 人とも:相棒の手札は枚数(hand_count)だけ。起きた結果(当たり・ダメージ・動き)は同じ。
# 手もとの試し(--local・auto_player・balance_sim)は全部見える状態で動いてよい。
extends RefCounted

const TOMOSHI := 0
const HARIKO := 1

static func state_for(state: Dictionary, seat: int) -> Dictionary:
	var v: Dictionary = state.duplicate(true)
	for i in v["players"].size():
		if i != seat:
			var p: Dictionary = v["players"][i]
			p["hand_count"] = p["hand"].size()
			p.erase("hand")
	for e in v["enemies"]:
		_hide_enemy(e, seat)
	if seat != HARIKO:
		v.erase("fray")
	else:
		if v.has("tails"):
			v["tail_count"] = v["tails"].filter(func(x): return x != null).size()
			v.erase("tails")
		if v.has("gears"):
			v["gear_count"] = v["gears"].size()
			v.erase("gears")
	return v

const NUMBERS := ["dmg", "aim", "wait", "wind_in", "winding"]

static func _hide_enemy(e: Dictionary, seat: int) -> void:
	if seat == HARIKO:
		e.erase("intent")
	else:
		for k in NUMBERS: e.erase(k)

# できごとの列を席ごとに。予告のマス・次のダメージ・ねらう人・相棒の引いた札・相棒の出せなかった札を外す
static func events_for(events: Array, seat: int) -> Array:
	var out := []
	for src in events:
		var e: Dictionary = src.duplicate(true)
		match e["type"]:
			"intent":
				if seat == HARIKO:
					e.erase("tiles")
				else:
					for k in NUMBERS: e.erase(k)
			"shift":
				if seat == HARIKO:
					e.erase("intent")
			"clear", "gears", "tail_cut":
				if seat == HARIKO:
					e.erase("tiles"); e.erase("tile")
			"charge":
				if seat != HARIKO:
					e.erase("wait")
			"draw":
				if e["who"] != seat:
					e["count"] = e["cards"].size()
					e.erase("cards")
			"skip":
				if e["who"] != seat:
					e.erase("play")
		out.append(e)
	return out

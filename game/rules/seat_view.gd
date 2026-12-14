# 見える情報を 2 人で分ける:サーバーが席ごとに送る物をここでふるい分ける(ずるができないよう、見えない物は送らない)。
#  席 0 ともし守り:敵の予告のマス(intent)が見える。次のダメージ(dmg)・ねらう人(aim)・ほつれ(fray)は見えない。
#  席 1 針子:dmg・aim・fray が見える。予告のマスは見えない。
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
	return v

static func _hide_enemy(e: Dictionary, seat: int) -> void:
	if seat == HARIKO:
		e.erase("intent")
	else:
		e.erase("dmg")
		e.erase("aim")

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
					e.erase("dmg")
					e.erase("aim")
			"shift":
				if seat == HARIKO:
					e.erase("intent")
			"draw":
				if e["who"] != seat:
					e["count"] = e["cards"].size()
					e.erase("cards")
			"skip":
				if e["who"] != seat:
					e.erase("play")
		out.append(e)
	return out

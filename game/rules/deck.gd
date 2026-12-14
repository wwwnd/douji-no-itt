# 山札・手札・捨て札のあつかい。乱数は外から渡す(種 1 つから)。
extends RefCounted

# 乱数で並べかえる(Array.shuffle は種が使えないので自分で)
static func shuffle(cards: Array, rng: RandomNumberGenerator) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp

# n 枚引く。山札が切れたら捨て札を混ぜ直す
static func draw(p: Dictionary, n: int, rng: RandomNumberGenerator, events: Array, who: int) -> void:
	var got := []
	for k in n:
		if p["draw"].is_empty():
			if p["discard"].is_empty():
				break
			p["draw"] = p["discard"]
			p["discard"] = []
			shuffle(p["draw"], rng)
			events.append({"type": "reshuffle", "who": who})
		var card = p["draw"].pop_front()
		p["hand"].append(card)
		got.append(card)
	events.append({"type": "draw", "who": who, "cards": got})

# ターンの終わり:残った手札を捨て札へ
static func discard_hand(p: Dictionary) -> void:
	p["discard"].append_array(p["hand"])
	p["hand"] = []

# 決めた札を引く(筋書きの戦い)。山札 → 捨て札の順に探す。無い札は ふつうに引く。足りなければ n 枚までふつうに引く
static func draw_fixed(p: Dictionary, cards: Array, n: int, rng: RandomNumberGenerator, events: Array, who: int) -> void:
	var got := []
	for c in cards:
		if p["draw"].has(c):
			p["draw"].erase(c)
		elif p["discard"].has(c):
			p["discard"].erase(c)
		else:
			continue
		p["hand"].append(c)
		got.append(c)
	var rest := []
	draw(p, n - got.size(), rng, rest, who)
	for e in rest:
		if e["type"] == "draw": got.append_array(e["cards"])
		else: events.append(e)
	events.append({"type": "draw", "who": who, "cards": got})

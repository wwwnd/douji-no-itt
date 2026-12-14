# 見える情報を 2 人で分けるテスト(席ごとのふるい分け・ほつれ・次のダメージとねらう人)
extends RefCounted

const H = preload("res://tests/helpers.gd")
const Data = preload("res://rules/data/battle_data.gd")
const Setup = preload("res://rules/battle_setup.gd")
const SeatView = preload("res://rules/seat_view.gd")

# ---- ほつれ:毎ターン敵 1 体が、その回だけ「縫う」を FRAY_RATE 倍で受ける ----

func test_fray_is_one_alive_enemy(t) -> void:
	for seed_value in 30:
		var s := Setup.new_battle(seed_value)
		var f = s.get("fray")
		t.check(f is int and f >= 0 and f < s["enemies"].size(), "ほつれは敵の番号(種 %d)" % seed_value)
	var a := Setup.new_battle(5)
	var b := Setup.new_battle(5)
	t.same(a["fray"], b["fray"], "同じ種なら同じほつれ")

func test_fray_doubles_sew(t) -> void:
	var s := Setup.new_battle(1)
	s["fray"] = 1
	s["enemies"][0]["intent"] = [] as Array
	s["enemies"][1]["intent"] = [] as Array
	H.give(s, 0, ["nuu"])
	H.give(s, 1, ["nuu"])
	var hp0: int = s["enemies"][0]["hp"]
	var hp1: int = s["enemies"][1]["hp"]
	var r := H.run(s, [[{"card": "nuu", "target": 0}], [{"card": "nuu", "target": 1}]])
	t.same(r["state"]["enemies"][0]["hp"], hp0 - 6, "ほつれでない敵は 6")
	t.same(r["state"]["enemies"][1]["hp"], hp1 - 6 * Data.FRAY_RATE, "ほつれの敵は 6 × %d" % Data.FRAY_RATE)
	var ev: Array = r["events"].filter(func(e): return e["type"] == "attack" and e["enemy"] == 1)
	t.check(ev.size() == 1 and ev[0].get("fray") == true, "できごとにほつれの印")

func test_fray_with_combo(t) -> void:
	var s := H.simple()
	s["enemies"][0]["hp"] = 60
	s["fray"] = 0
	H.give(s, 0, ["nuu"])
	H.give(s, 1, ["nuu"])
	var r := H.run(s, [[{"card": "nuu", "target": 0}], [{"card": "nuu", "target": 0}]])
	t.same(r["state"]["enemies"][0]["hp"], 60 - 6 * Data.FRAY_RATE * 2, "ほつれは連携と重ねない(6 × 2 を 2 回)")

func test_fray_moves_each_turn_to_alive(t) -> void:
	var s := Setup.new_battle(3)
	s["enemies"][0]["hp"] = 0
	for k in 6:
		s = H.run(s, [[], []])["state"]
		if s["result"] != "": break
		t.same(s["fray"], 1, "倒れた敵はほつれにならない(%d)" % k)
	var seen := {}
	for seed_value in 20:
		var s2 := Setup.new_battle(seed_value)
		s2["enemies"][0]["intent"] = [] as Array
		s2["enemies"][1]["intent"] = [] as Array
		seen[H.run(s2, [[], []])["state"]["fray"]] = true
	t.check(seen.size() == 2, "ターンごとに種で変わる(2 体とも出る)")

# ---- 次のダメージ(dmg)とねらう人(aim) ----

func test_next_damage_and_aim(t) -> void:
	var kinds := {}
	for seed_value in 40:
		var s := Setup.new_battle(seed_value)
		for k in s["enemies"].size():
			var e: Dictionary = s["enemies"][k]
			var base: int = Data.ENEMIES[e["kind"]]["damage"]
			t.check(e["dmg"] in Data.DAMAGE_ROLL.map(func(d): return base + d), "次のダメージは data の幅の中")
			kinds[e["dmg"] - base] = true
			t.check(e["aim"] in [-1, 0, 1], "ねらう人は -1(どこか)か席の番号")
			if e["aim"] >= 0:
				t.check(e["intent"].has(s["players"][e["aim"]]["pos"]), "ねらう人のマスが予告に入る")
	t.same(kinds.size(), Data.DAMAGE_ROLL.size(), "ダメージの幅が全部出る")

func test_enemy_hits_with_dmg(t) -> void:
	var s := H.simple()
	s["enemies"][0]["dmg"] = 10
	H.aim(s, 0, [Vector2i(1, 3)])
	var r := H.run(s, [[], []])
	t.same(r["state"]["players"][0]["hp"], 20, "当たりは state の dmg")

# ---- 席ごとのふるい分け(サーバーが送る物) ----

func _deep_has(v, key: String) -> bool:
	if v is Dictionary:
		for k in v:
			if str(k) == key or _deep_has(v[k], key): return true
	elif v is Array:
		for x in v:
			if _deep_has(x, key): return true
	return false

func test_seat0_sees_tiles_only(t) -> void:
	var s := Setup.new_battle(2)
	var v := SeatView.state_for(s, 0)
	t.check(not _deep_has(v, "dmg"), "ともし守りに次のダメージを送らない")
	t.check(not _deep_has(v, "aim"), "ともし守りにねらう人を送らない")
	t.check(not _deep_has(v, "fray"), "ともし守りにほつれを送らない")
	t.check(v["enemies"].all(func(e): return e["intent"].size() > 0), "ともし守りに予告のマスを送る")
	t.check(not v["players"][1].has("hand") and v["players"][1]["hand_count"] == 5, "相棒の手札は枚数だけ")
	t.same(v["players"][0]["hand"], s["players"][0]["hand"], "自分の手札は見える")
	t.check(s["enemies"][0].has("dmg") and s["players"][1].has("hand"), "元の状態は書きかえない")

func test_seat1_sees_numbers_only(t) -> void:
	var s := Setup.new_battle(2)
	var v := SeatView.state_for(s, 1)
	t.check(not _deep_has(v, "intent"), "針子に予告のマスを送らない")
	t.check(v["enemies"].all(func(e): return e.has("dmg") and e.has("aim")), "針子に次のダメージとねらう人")
	t.same(v.get("fray"), s["fray"], "針子にほつれ")
	t.check(not v["players"][0].has("hand") and v["players"][0]["hand_count"] == 5, "相棒の手札は枚数だけ")
	t.same(v["players"][1]["hand"], s["players"][1]["hand"], "自分の手札は見える")

func test_events_for_seat(t) -> void:
	var s := Setup.new_battle(4)
	H.give(s, 0, ["terasu"])
	var r := H.run(s, [[{"card": "terasu", "target": 0, "dir": Vector2i.LEFT}], []])
	var e1 := SeatView.events_for(r["events"], 1)
	t.check(not _deep_has(e1, "intent") and e1.filter(func(e): return e["type"] == "intent").all(func(e): return not e.has("tiles")), "針子のできごとに予告のマスが無い")
	t.check(e1.any(func(e): return e["type"] == "shift"), "照らした事は針子にも届く")
	var e0 := SeatView.events_for(r["events"], 0)
	t.check(e0.filter(func(e): return e["type"] == "intent").all(func(e): return e.has("tiles")), "ともし守りには新しい予告")
	for who in 2:
		var mine := SeatView.events_for(r["events"], who)
		for e in mine:
			if e["type"] == "draw" and e["who"] != who:
				t.check(not e.has("cards") and e.has("count"), "相棒の引いた札は枚数だけ")

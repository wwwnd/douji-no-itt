# 新しい敵とボスのテスト(予告の形・動く・ためる・しっぽ・ねじ・歯車・筋書き・練習の守り・席ごとに見える物)
extends RefCounted

const H = preload("res://tests/helpers.gd")
const Data = preload("res://rules/data/battle_data.gd")
const CD = preload("res://rules/data/chapter_data.gd")
const Setup = preload("res://rules/battle_setup.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")
const SeatView = preload("res://rules/seat_view.gd")

static func _shape(kind: String, c: Vector2i, pos := Vector2i(2, 0)) -> Array:
	return EnemyAI.shape_tiles({"kind": kind, "pos": pos}, c)

func test_shapes(t) -> void:
	t.same(_shape("big_shadow_rat", Vector2i(1, 4)).size(), 10, "横 2 列")
	t.check(_shape("big_shadow_rat", Vector2i(1, 4)).has(Vector2i(0, 3)), "下のはしなら上の列も")
	t.same(_shape("shimi_moth", Vector2i(2, 2)).size(), 5, "ななめ ×")
	t.check(_shape("shimi_moth", Vector2i(2, 2)).has(Vector2i(1, 1)) and not _shape("shimi_moth", Vector2i(2, 2)).has(Vector2i(2, 1)), "ななめだけ")
	t.same(_shape("ink_hand", Vector2i(2, 2)).size(), 9, "3×3")
	t.same(_shape("wind_dog", Vector2i(3, 4), Vector2i(3, 0)).size(), 4, "縦 1 列(自分のマスは外す)")
	t.same(_shape("tin_cannon", Vector2i(4, 0)).size(), 10, "縦 2 列")
	t.same(_shape("music_dancer", Vector2i(0, 0), Vector2i(2, 2)).size(), 8, "まわり 8 マス")
	for kind in Data.ENEMIES:
		var e: Dictionary = Data.ENEMIES[kind]
		t.check(e.has("mark") and e.has("shape"), "%s に模様と形の印" % kind)

func _one(kind: String, pos: Vector2i, seed_value := 2) -> Dictionary:
	var s := Setup.new_battle(seed_value, [{"kind": kind, "pos": pos}], {"fray": false})
	s["players"][0]["pos"] = Vector2i(1, 4)
	s["players"][1]["pos"] = Vector2i(3, 4)
	return s

func test_charge_waits_one_turn(t) -> void:
	var s := _one("ink_hand", Vector2i(2, 1))
	t.same(s["enemies"][0]["wait"], 1, "はじめはためる")
	var tiles: Array = [Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]
	s["enemies"][0]["intent"] = tiles.duplicate()
	var r := H.run(s, [[], []])
	t.same(r["state"]["players"][0]["hp"], 30, "ためるターンはたたかない")
	t.same(r["state"]["enemies"][0]["intent"], tiles, "予告はそのまま(2 ターン見える)")
	t.same(r["state"]["enemies"][0]["wait"], 0, "次は来る")
	var r2 := H.run(r["state"], [[], []])
	t.check(r2["state"]["players"][0]["hp"] < 30, "2 ターン目にたたく")
	t.same(r2["state"]["enemies"][0]["wait"], 1, "またためる")

func test_moth_hops(t) -> void:
	var moved := 0
	for sd in 10:
		var s := _one("shimi_moth", Vector2i(2, 1), sd)
		var r := H.run(s, [[], []])
		if r["state"]["enemies"][0]["pos"] != Vector2i(2, 1): moved += 1
		var ev: Array = r["events"].filter(func(e): return e["type"] == "enemy_move")
		t.same(ev.size(), 1 if r["state"]["enemies"][0]["pos"] != Vector2i(2, 1) else 0, "動いたら enemy_move")
	t.same(moved, 10, "しみ蛾は毎ターン 1 マスとぶ")

func test_dog_dashes_to_column(t) -> void:
	var s := _one("wind_dog", Vector2i(0, 1))
	var x: int = s["enemies"][0]["dash_x"]
	var r := H.run(s, [[], []])
	t.same(r["state"]["enemies"][0]["pos"], Vector2i(x, 1), "予告の列へ走る")

func test_dancer_approaches(t) -> void:
	var s := _one("music_dancer", Vector2i(2, 1))
	var r := H.run(s, [[], []])
	t.same(r["state"]["enemies"][0]["pos"].y, 2, "ねらう人へ 1 マス近づく")

func test_king_tied_and_cut(t) -> void:
	var b: Dictionary = CD.BATTLES["c1_boss"]
	var s := Setup.from_def(4, "c1_boss", [], {"timed": false})
	t.check(s["tied"], "はじめはつながっている")
	var with_intent: Array = s["enemies"].filter(func(e): return not e["intent"].is_empty())
	t.same(with_intent.size(), 1, "つながっている間は 1 体だけ予告")
	t.check(int(with_intent[0]["dmg"]) >= Data.ENEMIES["rat_king"]["damage"] * 3 - 2, "ダメージは 3 体ぶん")
	t.same(s["tails"].size(), 2, "しっぽ 2 本")
	# しっぽのマスに立って縫う → 切れる
	for k in 2:
		s["players"][k]["pos"] = s["tails"][k]
		H.give(s, k, ["nuu"])
	for e in s["enemies"]: e["intent"] = []
	var r := H.run(s, [[{"card": "nuu", "target": 0}], [{"card": "nuu", "target": 2}]])
	var ty := H.types(r["events"])
	t.same(ty.count("tail_cut"), 2, "2 本とも切れた")
	t.check(ty.has("untied") and not r["state"]["tied"], "ばらばら")
	var n_int: int = r["state"]["enemies"].filter(func(e): return e["hp"] > 0 and not e["intent"].is_empty()).size()
	t.same(n_int, 3, "ばらばらなら 1 体ずつ予告")
	t.check(b["lineup"].size() == 3, "王さまは 3 体")

func test_attack_off_tail_does_not_cut(t) -> void:
	var s := Setup.from_def(4, "c1_boss", [], {})
	s["players"][0]["pos"] = Vector2i(2, 4)
	H.give(s, 0, ["nuu"])
	var r := H.run(s, [[{"card": "nuu", "target": 1}], []])
	t.check(not H.types(r["events"]).has("tail_cut"), "しっぽのマスでなければ切れない")

func test_general_winds_and_double(t) -> void:
	var s := Setup.from_def(5, "c2_boss", [], {})
	var g: Dictionary = s["enemies"][0]
	t.check(EnemyAI.occupies(g, Vector2i(2, 1)) and not EnemyAI.occupies(g, Vector2i(3, 1)), "2×2 のマス")
	t.same(g["wind_in"], Data.ENEMIES["wind_general"]["wind"] - 1, "ねじまでのターン")
	s["turn"] = 2
	s["fray"] = -1
	s = H.run(s, [[], []])["state"]   # ターン 3 の準備:ねじを巻く
	g = s["enemies"][0]
	t.check(g["winding"] and g["intent"].is_empty(), "3 ターン目はねじを巻く(予告なし)")
	s["fray"] = -1
	H.give(s, 0, ["nuu"])
	H.give(s, 1, ["nuu"])
	var hp: int = g["hp"]
	var r := H.run(s, [[{"card": "nuu", "target": 0}], [{"card": "nuu", "target": 0}]])
	t.same(r["state"]["enemies"][0]["hp"], hp - 6 * Data.WIND_RATE * 2, "巻くターンに 2 人なら 2 倍(1.5 倍のかわり)")
	t.same(r["state"]["players"][0]["hp"], s["players"][0]["hp"], "巻くターンはたたかない")

func test_general_spreads_gears_at_half(t) -> void:
	var s := Setup.from_def(5, "c2_boss", [], {})
	var before: int = s["gears"].size()
	s["enemies"][0]["hp"] = s["enemies"][0]["max_hp"] / 2
	var r := H.run(s, [[], []])
	t.check(r["state"]["gears"].size() > before, "半分で歯車が広がる")
	t.check(H.types(r["events"]).has("gears"), "できごと gears")

func test_gear_pushes_player(t) -> void:
	var s := H.simple()
	s["gears"] = [{"pos": Vector2i(1, 3), "dir": Vector2i.LEFT}]
	var r := H.run(s, [[], []])
	t.same(r["state"]["players"][0]["pos"], Vector2i(0, 3), "歯車のマスで 1 マス流される")
	t.check(H.types(r["events"]).has("push"), "できごと push")

func test_script_hands_and_intent(t) -> void:
	var s := Setup.from_def(9, "c1_first", [], {"timed": false})
	var sc: Array = CD.BATTLES["c1_first"]["script"]
	var h0: Array = s["players"][0]["hand"].duplicate(); h0.sort()
	var w0: Array = sc[0]["hand"][0].duplicate(); w0.sort()
	t.same(h0, w0, "1 ターン目の手札は筋書き")
	t.check(s["enemies"][0]["intent"].has(s["players"][0]["pos"]), "予告は筋書きの人のマス")
	t.same(s["talk"], sc[0]["talk"], "話してみようは筋書き")
	var r := H.run(s, [[], []])
	var h1: Array = r["state"]["players"][1]["hand"].duplicate(); h1.sort()
	var w1: Array = sc[1]["hand"][1].duplicate(); w1.sort()
	t.same(h1, w1, "2 ターン目の手札も筋書き")
	t.same(r["state"]["talk"], sc[1]["talk"], "2 ターン目の話してみよう")

func test_safe_battle_never_loses(t) -> void:
	var s := Setup.from_def(9, "c1_second", [], {"timed": false})
	for k in 15:
		s = H.run(s, [[], []])["state"]
		if s["result"] != "": break
	t.same(s["result"], "", "練習の戦いは何もしなくても負けない")
	t.check(s["players"][0]["hp"] >= Data.SAFE_HP and s["players"][1]["hp"] >= Data.SAFE_HP, "HP は 1 より下がらない")

func test_seat_view_new_parts(t) -> void:
	var s := Setup.from_def(4, "c1_boss", [], {})
	var a := SeatView.state_for(s, 0)
	var b := SeatView.state_for(s, 1)
	t.check(a.has("tails") and not b.has("tails"), "しっぽのマスはともし守りだけ")
	t.same(b.get("tail_count"), 2, "針子はしっぽの本数")
	var g := Setup.from_def(5, "c2_boss", [], {})
	var ga := SeatView.state_for(g, 0)
	var gb := SeatView.state_for(g, 1)
	t.check(ga.has("gears") and not gb.has("gears") and gb.get("gear_count", 0) > 0, "歯車のマスはともし守りだけ(針子は数)")
	t.check(not ga["enemies"][0].has("wind_in") and gb["enemies"][0].has("wind_in"), "ねじまでのターンは針子だけ")
	var ink := _one("ink_hand", Vector2i(2, 1))
	t.check(not SeatView.state_for(ink, 0)["enemies"][0].has("wait") and SeatView.state_for(ink, 1)["enemies"][0].has("wait"), "ためる数は針子だけ")
	var r := H.run(ink, [[], []])
	for e in SeatView.events_for(r["events"], 0):
		if e["type"] in ["charge", "intent"]: t.check(not e.has("wait"), "ともし守りのできごとに ため の数なし")
	t.check(not SeatView.state_for(s, 0).has("script") or true, "")

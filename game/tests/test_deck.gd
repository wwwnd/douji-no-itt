# 山札・手札・捨て札と、種(同じ種なら同じ結果)のテスト
extends RefCounted

const H = preload("res://tests/helpers.gd")

func _count(p: Dictionary) -> int:
	return p["draw"].size() + p["hand"].size() + p["discard"].size()

func test_start_hand_and_energy(t) -> void:
	var s := H.Setup.new_battle(7)
	for p in s["players"]:
		t.same(p["hand"].size(), 5, "はじめの手札 5 枚")
		t.same(p["draw"].size(), 5, "山札の残り 5 枚")
		t.same(p["energy"], 3, "エネルギー 3")
		t.same(p["hp"], 30, "HP 30")
	t.same(s["enemies"][0]["intent"].size() > 0, true, "はじめから予告がある")

func test_reshuffle_when_draw_empty(t) -> void:
	var s := H.Setup.new_battle(3)
	var r := H.run(s, [[], []])   # 2 ターン目:残り 5 枚を引く
	t.same(r["state"]["players"][0]["draw"].size(), 0, "山札が空になる")
	r = H.run(r["state"], [[], []])  # 3 ターン目:捨て札を混ぜ直して引く
	var p: Dictionary = r["state"]["players"][0]
	t.same(p["hand"].size(), 5, "混ぜ直して 5 枚引ける")
	t.same(p["draw"].size(), 5, "残りは山札に")
	t.same(_count(p), 10, "札の合計は 10 枚のまま")
	t.check(H.types(r["events"]).has("reshuffle"), "混ぜ直しを知らせる")

func test_same_seed_same_result(t) -> void:
	var a := _play_three(42)
	var b := _play_three(42)
	t.same(var_to_str(a), var_to_str(b), "同じ種 → 同じ状態とできごと")
	var c := _play_three(43)
	t.check(var_to_str(a) != var_to_str(c), "ちがう種 → ちがう結果")

func _play_three(seed_value: int) -> Array:
	var s := H.Setup.new_battle(seed_value)
	var all := []
	for i in 3:
		var hand: Array = s["players"][1]["hand"]
		var sel := [[], []]
		if hand.has("nuu"):
			sel[1] = [{"card": "nuu", "target": 0}]
		var r := H.run(s, sel)
		s = r["state"]
		all.append(r["events"])
	all.append(s)
	return all

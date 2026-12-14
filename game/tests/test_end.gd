# 勝ち負けのテスト
extends RefCounted

const H = preload("res://tests/helpers.gd")
const Data = preload("res://rules/data/battle_data.gd")

func test_win_when_all_enemies_down(t) -> void:
	var s := H.simple()
	s["enemies"][0]["hp"] = 6
	H.aim(s, 0, [Vector2i(1, 3)])
	H.give(s, 0, ["nuu"])
	var r := H.run(s, [[{"card": "nuu", "target": 0}], []])
	t.same(r["state"]["result"], "win", "敵が全滅で勝ち")
	t.same(r["state"]["players"][0]["hp"], 30, "倒れた敵は攻撃しない")
	t.check(H.types(r["events"]).has("win"), "勝ちを知らせる")

func test_lose_when_both_down(t) -> void:
	var s := H.simple()
	s["players"][0]["hp"] = 3
	s["players"][1]["hp"] = 3
	H.aim(s, 0, [Vector2i(1, 3), Vector2i(3, 3)])
	var r := H.run(s, [[], []])
	t.same(r["state"]["result"], "lose", "2 人とも 0 で負け")
	t.same(r["state"]["players"][0]["hp"], 0, "HP は 0 より下がらない")

func test_one_down_not_lose(t) -> void:
	var s := H.simple()
	s["players"][0]["hp"] = 3
	H.aim(s, 0, [Vector2i(1, 3)])
	var r := H.run(s, [[], []])
	t.same(r["state"]["result"], "", "1 人だけ倒れても続く")
	var s2: Dictionary = r["state"]
	H.give(s2, 0, ["nuu"])
	var r2 := H.run(s2, [[{"card": "nuu", "target": 0}], []])
	t.same(r2["state"]["enemies"][0]["hp"], Data.ENEMIES["kage_nezumi"]["hp"], "倒れた人は何も出せない")

func test_no_change_after_end(t) -> void:
	var s := H.simple()
	s["result"] = "win"
	var r := H.run(s, [[], []])
	t.same(r["state"]["turn"], s["turn"], "終わった戦いは進まない")
	t.same(r["events"].size(), 0, "できごともない")

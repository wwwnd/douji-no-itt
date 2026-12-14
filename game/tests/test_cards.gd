# 札のテスト(強くした札・新しい札の効きめ・この戦いで 1 回だけ・遺物)
extends RefCounted

const H = preload("res://tests/helpers.gd")
const Data = preload("res://rules/data/battle_data.gd")

func test_card_lookup_and_upgrade(t) -> void:
	t.same(Data.card("nuu")["damage"], 6, "縫うは 6")
	t.same(Data.card("nuu+")["damage"], Data.CARDS["nuu"]["up"]["damage"], "強くした縫う")
	t.same(Data.card("nuu+")["name"], "縫う+", "名前に +")
	t.check(Data.card("nope").is_empty() and Data.card("nuu++").is_empty() and Data.card(3).is_empty(), "知らない札は空")
	for id in Data.CARDS:
		var c: Dictionary = Data.CARDS[id]
		t.check(c["doll"] in ["any", "tomoshi", "hariko"], "%s の人形" % id)
		t.check(c["rare"] in ["start", "common", "rare"], "%s の稀さ" % id)
		t.check(Data.has_card(id + "+"), "%s は強くできる" % id)
	t.check(Data.CARDS.size() >= 15 and Data.CARDS.size() <= 20, "札は 15〜20 枚(%d)" % Data.CARDS.size())

func test_upgraded_card_plays(t) -> void:
	var s := H.simple()
	H.give(s, 1, ["nuu+"])
	var r := H.run(s, [[], [{"card": "nuu+", "target": 0}]])
	t.same(r["state"]["enemies"][0]["hp"], Data.ENEMIES["kage_nezumi"]["hp"] - Data.card("nuu+")["damage"], "強くした札で出せる")

func test_kakeashi_two_steps(t) -> void:
	var s := H.simple()
	H.give(s, 0, ["kakeashi"])
	var r := H.run(s, [[{"card": "kakeashi", "dir": Vector2i.UP}], []])
	t.same(r["state"]["players"][0]["pos"], Vector2i(1, 1), "2 マス動く")

func test_swap(t) -> void:
	var s := H.simple()
	H.give(s, 0, ["irekawari"])
	var r := H.run(s, [[{"card": "irekawari"}], []])
	t.same(r["state"]["players"][0]["pos"], Vector2i(3, 3), "入れかわる(0)")
	t.same(r["state"]["players"][1]["pos"], Vector2i(1, 3), "入れかわる(1)")

func test_itoakari_shares_when_near(t) -> void:
	var s := H.simple()
	s["players"][1]["pos"] = Vector2i(2, 3)
	H.aim(s, 0, [Vector2i(1, 3), Vector2i(2, 3)])
	H.give(s, 0, ["itoakari"])
	var r := H.run(s, [[{"card": "itoakari"}], []])
	var dmg: int = Data.ENEMIES["kage_nezumi"]["damage"]
	t.same(r["state"]["players"][0]["hp"], 30 - (dmg - 3), "自分に守り 3")
	t.same(r["state"]["players"][1]["hp"], 30 - (dmg - 3), "となりの相棒にも 3")
	var far := H.simple()
	H.give(far, 0, ["itoakari"])
	var r2 := H.run(far, [[{"card": "itoakari"}], []])
	t.check(r2["events"].filter(func(e): return e["type"] == "guard").size() == 1, "はなれていれば自分だけ")

func test_yoake_both_and_exhaust(t) -> void:
	var s := H.simple()
	H.give(s, 0, ["yoake"])
	s["players"][0]["energy"] = 3
	var r := H.run(s, [[{"card": "yoake"}], []])
	var g: Array = r["events"].filter(func(e): return e["type"] == "guard")
	t.same(g.size(), 2, "2 人とも守り")
	var p: Dictionary = r["state"]["players"][0]
	t.check(not p["discard"].has("yoake") and not p["draw"].has("yoake") and not p["hand"].has("yoake"), "この戦いではもう出ない")
	t.check(p["gone"].has("yoake"), "使った札は gone に")

func test_todai_clears_near(t) -> void:
	var s := H.simple()
	H.aim(s, 0, [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3)])
	H.give(s, 0, ["todai"])
	var r := H.run(s, [[{"card": "todai"}], []])
	t.same(r["state"]["players"][0]["hp"], 30, "まわり 1 マスの予告が消えて当たらない")
	t.check(r["state"]["players"][1]["hp"] < 30, "遠い所の予告は残る")

func test_nuitome_stops_attack(t) -> void:
	var s := H.simple()
	H.aim(s, 0, [Vector2i(1, 3)])
	H.give(s, 1, ["nuitome"])
	var r := H.run(s, [[], [{"card": "nuitome", "target": 0}]])
	t.same(r["state"]["players"][0]["hp"], 30, "縫いとめた敵はこのターンたたかない")
	t.same(r["state"]["enemies"][0]["hp"], Data.ENEMIES["kage_nezumi"]["hp"] - 3, "3 ダメージ")
	t.check(not r["state"]["enemies"][0].has("stopped"), "次のターンはもどる")

func test_matsuri_two_hits(t) -> void:
	var s := H.simple()
	H.give(s, 1, ["matsuri"])
	var r := H.run(s, [[], [{"card": "matsuri", "target": 0}]])
	t.same(r["events"].filter(func(e): return e["type"] == "attack").size(), 2, "2 回たたく")

func test_tachikiri_row(t) -> void:
	var s := H.Setup.new_battle(3, [{"kind": "kage_nezumi", "pos": Vector2i(0, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(4, 0)},
		{"kind": "kage_nezumi", "pos": Vector2i(2, 2)}])
	s["fray"] = -1
	H.give(s, 1, ["tachikiri"])
	var r := H.run(s, [[], [{"card": "tachikiri", "target": 0}]])
	var hp := Data.ENEMIES["kage_nezumi"]["hp"] as int
	var d: int = Data.card("tachikiri")["damage"]
	t.same(r["state"]["enemies"].map(func(e): return e["hp"]), [hp - d, hp - d, hp], "同じ横の列の敵みんな")

func test_hitoyasumi(t) -> void:
	var s := H.simple()
	s["players"][0]["hp"] = 10
	H.give(s, 0, ["hitoyasumi"])
	var r := H.run(s, [[{"card": "hitoyasumi"}], []])
	t.same(r["state"]["players"][0]["hp"], 10 + Data.card("hitoyasumi")["heal"], "HP がもどる")

func test_relic_attack_plus(t) -> void:
	var s := H.simple()
	s["relics"] = ["yubinuki"]
	H.give(s, 1, ["nuu"])
	var r := H.run(s, [[], [{"card": "nuu", "target": 0}]])
	t.same(r["state"]["enemies"][0]["hp"], Data.ENEMIES["kage_nezumi"]["hp"] - 7, "銀の指ぬきで +1")

func test_relic_start_block_and_energy(t) -> void:
	var s := H.Setup.new_battle(1, Data.FIRST_BATTLE, {"relics": ["rousoku", "haribako"]})
	t.same(s["players"][0]["block"], Data.RELICS["rousoku"]["fx"]["start_block"], "予備のろうそく:はじめの守り")
	t.same(s["players"][1]["energy"], Data.ENERGY + 1, "針箱:はじめの力 +1")

# 歯車に押されて 倒れた相棒と同じマスになっても、次のターンの移動で止まらない(はじめから同じマスは そのまま)
func test_same_tile_with_fallen_partner(t) -> void:
	var s := H.simple()
	s["players"][1]["hp"] = 0
	s["players"][1]["pos"] = s["players"][0]["pos"]
	var r := H.run(s, [[], []])
	t.same(r["state"]["players"][0]["pos"], s["players"][0]["pos"], "同じマスのまま止まらずに終わる")
	H.give(s, 0, ["aruku"])
	var r2 := H.run(s, [[{"card": "aruku", "dir": Vector2i.UP}], []])
	t.same(r2["state"]["players"][0]["pos"], s["players"][0]["pos"] + Vector2i.UP, "そこから歩ける")

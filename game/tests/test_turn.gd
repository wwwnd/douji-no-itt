# 1 ターンの解決のテスト(順番・よけ・連携・守り・同じマス・エネルギー)
extends RefCounted

const H = preload("res://tests/helpers.gd")
const Data = preload("res://rules/data/battle_data.gd")
const DMG: int = Data.ENEMIES["kage_nezumi"]["damage"]  # 影ねずみの攻撃
const RAT_HP: int = Data.ENEMIES["kage_nezumi"]["hp"]
const SOLDIER_HP: int = Data.ENEMIES["sabi_heitai"]["hp"]

func test_order_move_guard_attack_enemy(t) -> void:
	var s := H.simple()
	H.give(s, 0, ["nuu", "tomosu", "aruku"])
	var r := H.run(s, [[{"card": "nuu", "target": 0}, {"card": "tomosu"},
		{"card": "aruku", "dir": Vector2i.LEFT}], []])
	var ty := H.types(r["events"])
	t.check(ty.find("move") < ty.find("guard"), "移動 → 守り")
	t.check(ty.find("guard") < ty.find("attack"), "守り → 攻撃")
	t.check(ty.find("attack") < ty.find("enemy_attack"), "攻撃 → 敵の行動")

func test_dodge_by_leaving_tile(t) -> void:
	var s := H.simple()
	H.aim(s, 0, [Vector2i(1, 3), Vector2i(3, 3)])
	H.give(s, 0, ["aruku"])
	var r := H.run(s, [[{"card": "aruku", "dir": Vector2i.UP}], []])
	var p: Array = r["state"]["players"]
	t.same(p[0]["hp"], 30, "動いた人はよけた")
	t.same(p[1]["hp"], 30 - DMG, "動かない人は当たった")

func test_combo_one_and_half(t) -> void:
	var s := H.simple()
	s["enemies"][0]["hp"] = 30
	H.give(s, 0, ["nuu"])
	H.give(s, 1, ["nuu"])
	var r := H.run(s, [[{"card": "nuu", "target": 0}], [{"card": "nuu", "target": 0}]])
	t.same(r["state"]["enemies"][0]["hp"], 30 - 9 - 9, "6 × 1.5 = 9 を 2 回")
	var solo := H.simple()
	H.give(solo, 0, ["nuu"])
	var r2 := H.run(solo, [[{"card": "nuu", "target": 0}], []])
	t.same(r2["state"]["enemies"][0]["hp"], RAT_HP - 6, "1 人だけなら 6")

func test_combo_needs_same_enemy(t) -> void:
	var s := H.Setup.new_battle(1)
	s["fray"] = -1
	H.give(s, 0, ["nuu"])
	H.give(s, 1, ["nuu"])
	var r := H.run(s, [[{"card": "nuu", "target": 0}], [{"card": "nuu", "target": 1}]])
	t.same(r["state"]["enemies"][0]["hp"], RAT_HP - 6, "ちがう敵なら倍にならない(0)")
	t.same(r["state"]["enemies"][1]["hp"], SOLDIER_HP - 6, "ちがう敵なら倍にならない(1)")

func test_guard_only_this_turn(t) -> void:
	var s := H.simple()
	H.aim(s, 0, [Vector2i(1, 3)])
	H.give(s, 0, ["tomosu"])
	var r := H.run(s, [[{"card": "tomosu"}], []])
	t.same(r["state"]["players"][0]["hp"], 30 - (DMG - 5), "守り 5 の残りだけ受ける")
	t.same(r["state"]["players"][0]["block"], 0, "ターンの終わりに守りは消える")
	var s2: Dictionary = r["state"]
	H.aim(s2, 0, [Vector2i(1, 3)])
	s2["enemies"][0]["dmg"] = DMG
	var r2 := H.run(s2, [[], []])
	t.same(r2["state"]["players"][0]["hp"], 30 - (DMG - 5) - DMG, "次のターンはまるごと受ける")

func test_same_tile_both_stay(t) -> void:
	var s := H.simple()
	s["players"][1]["pos"] = Vector2i(3, 3)
	H.give(s, 0, ["aruku"])
	H.give(s, 1, ["aruku"])
	s["players"][0]["pos"] = Vector2i(1, 3)
	var r := H.run(s, [[{"card": "aruku", "dir": Vector2i(1, 0)}],
		[{"card": "aruku", "dir": Vector2i(-1, 0)}]])
	t.same(r["state"]["players"][0]["pos"], Vector2i(1, 3), "同じマス → その場(0)")
	t.same(r["state"]["players"][1]["pos"], Vector2i(3, 3), "同じマス → その場(1)")
	t.check(H.types(r["events"]).has("bump"), "ぶつかったことを知らせる")

func test_energy_limit(t) -> void:
	var s := H.simple()
	s["enemies"][0]["hp"] = 14
	H.give(s, 1, ["nuu", "nuu", "nuu", "nuu"])
	var plays := []
	for i in 4:
		plays.append({"card": "nuu", "target": 0})
	var r := H.run(s, [[], plays])
	t.same(r["state"]["enemies"][0]["hp"], 0, "3 枚まで(14 - 18 → 0)")
	t.same(r["state"]["players"][1]["discard"].count("nuu") >= 3, true, "使った札は捨て札へ")

func test_card_not_in_hand_ignored(t) -> void:
	var s := H.simple()
	H.give(s, 0, ["tomosu"])
	var r := H.run(s, [[{"card": "nuu", "target": 0}], []])
	t.same(r["state"]["enemies"][0]["hp"], RAT_HP, "手札にない札は出せない")

func test_undecided_player_does_nothing(t) -> void:
	var s := H.simple()
	H.give(s, 0, ["nuu"])
	var r := H.run(s, [[{"card": "nuu", "target": 0}]])
	t.same(r["state"]["players"][1]["pos"], Vector2i(3, 3), "決めていない人は動かない")
	t.check(H.types(r["events"]).has("pass"), "決めていない人は「何もしない」")
	var r2 := H.run(s, [null, null])
	t.same(r2["state"]["enemies"][0]["hp"], RAT_HP, "null も何もしない")

func test_shift_intent(t) -> void:
	var s := H.simple()
	H.aim(s, 0, [Vector2i(1, 3)])
	H.give(s, 0, ["terasu"])
	var r := H.run(s, [[{"card": "terasu", "target": 0, "dir": Vector2i.UP}], []])
	t.same(r["state"]["players"][0]["hp"], 30, "照らすで予告がずれて当たらない")

func test_input_not_changed(t) -> void:
	var s := H.simple()
	H.give(s, 0, ["nuu"])
	var before := var_to_str(s)
	H.run(s, [[{"card": "nuu", "target": 0}], []])
	t.same(var_to_str(s), before, "元の状態は書きかえない")

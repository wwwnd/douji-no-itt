# ステージ(1 → 2 → … → 5)のテスト
extends RefCounted

const H = preload("res://tests/helpers.gd")
const Data = preload("res://rules/data/battle_data.gd")
const Setup = preload("res://rules/battle_setup.gd")

func _total_hp(st: Dictionary) -> int:
	var n := 0
	for e in st["lineup"]: n += Setup.enemy_hp(e["kind"], st)
	return n

func test_stage_table(t) -> void:
	t.same(Data.STAGES.size(), 5, "はじめは 5 ステージ")
	t.same(Data.STAGES[0]["lineup"].map(func(e): return e["kind"]), ["kage_nezumi"], "1 は影ねずみ 1 体")
	t.same(Data.STAGES[1]["lineup"].map(func(e): return e["kind"]), ["kage_nezumi", "sabi_heitai"], "2 は影ねずみ + 錆びた兵隊")
	t.check(not Data.STAGES[0]["timed"] and not Data.STAGES[1]["timed"], "1・2 は時間なし(練習)")
	for i in range(2, 5):
		t.check(Data.STAGES[i]["timed"], "%d は秒あり" % (i + 1))
		t.check(Data.STAGES[i]["lineup"].size() >= Data.STAGES[i - 1]["lineup"].size(), "%d は敵の数が減らない" % (i + 1))
		t.check(_total_hp(Data.STAGES[i]) > _total_hp(Data.STAGES[i - 1]), "%d は HP の合計が上がる" % (i + 1))
	for i in 2:
		t.same(Data.STAGES[i]["talk"].size(), 2, "%d は席ごとの「話してみよう」" % (i + 1))

func test_new_stage(t) -> void:
	var s := Setup.new_stage(9, 1)
	t.same(s["stage"], 1, "ステージ 1")
	t.same(s["stages"], 5, "全部で 5")
	t.same(s["enemies"].size(), 1, "敵 1 体")
	t.same(s["fray"], -1, "1 はほつれなし")
	t.same(H.run(s, [[], []])["state"]["fray"], -1, "1 は次のターンもほつれなし")
	t.check(Setup.new_stage(9, 2)["fray"] >= 0, "2 からほつれ")
	var s3 := Setup.new_stage(9, 3)
	t.same(s3["enemies"].size(), Data.STAGES[2]["lineup"].size(), "3 の敵の数")
	t.same(s3["enemies"][0]["hp"], Setup.enemy_hp(Data.STAGES[2]["lineup"][0]["kind"], Data.STAGES[2]), "3 の HP は倍率つき")

func test_next_stage_keeps_deck_and_heals(t) -> void:
	var s := Setup.new_stage(4, 1)
	s["players"][0]["hp"] = 10
	s["players"][1]["hp"] = 29
	s["players"][0]["discard"].append("nuu")   # 山札は持ちこす(ふえた札も)
	s["result"] = "win"
	s["turn"] = 4
	var n := Setup.next_stage(s, 77)
	t.same(n["stage"], 2, "次のステージ")
	t.same(n["turn"], 1, "ターン 1 から")
	t.same(n["result"], "", "勝ち負けなし")
	t.same(n["players"][0]["hp"], 10 + Data.STAGE_HEAL, "HP は少しもどる")
	t.same(n["players"][1]["hp"], Data.DOLLS["hariko"]["hp"], "最大より上にはならない")
	var cards := func(p): var c: Array = p["draw"] + p["hand"] + p["discard"]; c.sort(); return c
	var want: Array = Data.DOLLS["tomoshi"]["deck"] + ["nuu"]
	want.sort()
	t.same(cards.call(n["players"][0]), want, "山札はそのまま(数も中身も)")
	t.same(n["players"][0]["hand"].size(), Data.HAND_SIZE, "5 枚引く")
	t.same(n["players"][0]["pos"], Data.DOLLS["tomoshi"]["start"], "はじめの場所へ")
	t.same(n["enemies"].size(), Data.STAGES[1]["lineup"].size(), "2 の敵")

func test_down_player_comes_back(t) -> void:
	var s := Setup.new_stage(4, 2)
	s["players"][1]["hp"] = 0
	s["result"] = "win"
	t.same(Setup.next_stage(s, 1)["players"][1]["hp"], Data.STAGE_HEAL, "倒れていた人も起きる(もどす分だけ)")

func test_last_stage(t) -> void:
	t.check(not Setup.has_next(Setup.new_stage(1, 5)), "5 のあとは無い")
	t.check(Setup.has_next(Setup.new_stage(1, 4)), "4 のあとは 5")

func test_turn_seconds_choices(t) -> void:
	t.same(Data.TURN_SECONDS_CHOICES, [20, 30, 45], "選べる秒")
	t.same(Data.TURN_SECONDS, 20, "ふつうは 20")

# 1 回(ラン)の流れのテスト:章の地図・2 人の選び・ごほうび・休む・宝・店・ふしぎ・章をこえる・負けたら章のはじめ・席ごとに送る形
extends RefCounted

const Run = preload("res://rules/run.gd")
const Data = preload("res://rules/data/battle_data.gd")
const CD = preload("res://rules/data/chapter_data.gd")
const Protocol = preload("res://net/protocol.gd")

static func _both(run: Dictionary, pick: String) -> void:
	Run.choose(run, 0, pick); Run.choose(run, 1, pick)

static func _win(run: Dictionary) -> void:
	run["battle"]["result"] = "win"
	Run.finish_battle(run)

func test_chapter1_map_is_one_road(t) -> void:
	var run := Run.new_run(3)
	var kinds: Array = run["map"]["nodes"].map(func(n): return n["kind"])
	t.same(kinds, ["battle", "battle", "treasure", "battle", "elite", "rest", "boss"], "1 章は 1 本道(教える順)")
	t.same(Run.choices(run), [0], "はじめは 1 つ目")
	t.check(not run["players"][0]["deck"].has("terasu"), "はじめは照らすが無い(歩く・灯す・縫う)")
	var kinds_in_deck := {}
	for p in run["players"]:
		for c in p["deck"]: kinds_in_deck[c] = true
	t.same(kinds_in_deck.keys().size(), 3, "はじめの札は 3 種")

func test_chapter2_map_one_fork(t) -> void:
	for sd in 20:
		var m := Run.build_map(sd, 2)
		var forks: Array = m["nodes"].filter(func(n): return n["next"].size() == 2)
		t.same(forks.size(), 1, "分かれ道は 1 回(種 %d)" % sd)
		var last: Dictionary = m["nodes"][-1]
		t.same(last["kind"], "boss", "最後はボス")
		t.same(m["nodes"][-2]["kind"], "rest", "ボスの前は休む")
		var bs: Array = m["nodes"].filter(func(n): return n["kind"] == "battle").map(func(n): return n["battle"])
		var uniq := {}
		for b in bs: uniq[b] = true
		t.same(uniq.size(), bs.size(), "同じ戦いは出ない")
		t.same(m["cols"], 6, "5 マス + ボス")
	t.same(var_to_str(Run.build_map(4, 2)), var_to_str(Run.build_map(4, 2)), "同じ種なら同じ地図")

func test_map_needs_same_pick(t) -> void:
	var run := Run.new_run(5, 2)
	var m: Dictionary = run["map"]
	_both(run, "0")
	_win(run)
	_both(run, "skip")
	var ch: Array = Run.choices(run)
	t.same(ch.size(), 2, "分かれ道で 2 つ")
	t.same(Run.choose(run, 0, str(ch[0])), "", "0 が選ぶ")
	t.same(Run.choose(run, 1, str(ch[1])), "", "1 はちがうマス")
	t.same(run["phase"], "map", "ちがうときは進まない")
	t.same(Run.view_for(run, 1)["picks"][0], ch[0], "相棒の選びが見える")
	Run.choose(run, 1, str(ch[0]))
	t.same(run["at"], ch[0], "同じマスで進む")
	t.check(Run.choose(run, 0, "99") != "" or run["phase"] != "map", "選べないマスは受けない")
	t.same(m["nodes"].size(), run["map"]["nodes"].size(), "地図は変わらない")

func test_enter_battle_and_timed(t) -> void:
	var run := Run.new_run(5)
	_both(run, "0")
	t.same(run["phase"], "battle", "戦いへ")
	t.same(run["battle"]["key"], "c1_first", "はじめの一歩")
	t.check(not run["battle"]["timed"], "1 章は時間なし")
	t.same(run["battle"]["chapter"], 1, "章の番号")
	var r2 := Run.new_run(5, 2)
	_both(r2, "0")
	t.check(r2["battle"]["timed"], "2 章は時間あり")

func test_reward_only_unlocked(t) -> void:
	var run := Run.new_run(8)
	_both(run, "0")
	_win(run)
	t.same(run["phase"], "reward", "ごほうびへ")
	for i in 2:
		var offers: Array = run["offers"][i]
		t.same(offers.size(), CD.REWARD_CARDS, "3 枚")
		for c in offers:
			var ok: bool = CD.BATTLES["c1_first"]["unlock"].has(c) or Data.CARDS[c]["rare"] == "start"
			t.check(ok, "1 章は解放された札だけ(%s)" % c)
			t.check(Data.CARDS[c]["doll"] in ["any", run["players"][i]["doll"]], "自分の人形の札(%s)" % c)
	var n0: int = run["players"][0]["deck"].size()
	t.same(Run.choose(run, 0, "card:1"), "", "1 枚えらぶ")
	t.same(run["players"][0]["deck"].size(), n0 + 1, "山札にふえる")
	t.same(Run.choose(run, 0, "card:0"), "already", "2 回は選べない")
	t.same(run["phase"], "reward", "相棒を待つ")
	t.same(Run.choose(run, 1, "skip"), "", "飛ばせる")
	t.same(run["phase"], "map", "2 人そろって地図へ")
	t.same(run["players"][0]["gold"], CD.GOLD["battle"], "糸巻き")

func test_gift_terasu_in_second(t) -> void:
	var run := Run.new_run(8)
	_both(run, "0"); _win(run); _both(run, "skip")
	_both(run, "1")
	t.check(run["players"][0]["deck"].has("terasu"), "2 戦目で照らすが入る")
	t.check(not run["players"][1]["deck"].has("terasu"), "ツムギには入らない")

func test_treasure_rest(t) -> void:
	var run := Run.new_run(8)
	for id in [0, 1]:
		_both(run, str(id)); _win(run); _both(run, "skip")
	_both(run, "2")
	t.same(run["phase"], "treasure", "宝")
	t.same(run["relics"].size(), 1, "遺物 1 つ")
	_both(run, "ok")
	t.same(run["phase"], "map", "地図へ")
	run["at"] = 4
	run["players"][0]["hp"] = 10
	_both(run, "5")
	t.same(run["phase"], "rest", "休む")
	Run.choose(run, 0, "heal")
	t.same(run["players"][0]["hp"], 10 + CD.REST_HEAL, "HP をもどす")
	t.same(Run.choose(run, 1, "up:zzz"), "bad_pick", "無い札は強くできない")
	t.same(Run.choose(run, 1, "up:nuu"), "", "札を強く")
	t.check(run["players"][1]["deck"].has("nuu+"), "nuu+ になった")
	t.same(run["phase"], "map", "地図へ")

func test_boss_to_next_chapter(t) -> void:
	var run := Run.new_run(8)
	run["at"] = 5
	_both(run, "6")
	t.same(run["battle"]["key"], "c1_boss", "ボス")
	run["battle"]["players"][0]["hp"] = 3
	_win(run)
	_both(run, "skip")
	t.same(run["phase"], "chapter_clear", "章の終わり")
	_both(run, "ok")
	t.same(run["chapter"], 2, "2 章へ")
	t.same(run["phase"], "map", "2 章の地図")
	t.same(run["players"][0]["hp"], run["players"][0]["max_hp"], "章をこえると HP がもどる")
	var r2 := Run.new_run(8, 2)
	var last: Dictionary = r2["map"]["nodes"][-1]
	r2["at"] = r2["map"]["nodes"][-2]["id"]
	_both(r2, str(last["id"]))
	_win(r2); _both(r2, "skip")
	t.same(r2["phase"], "clear", "2 章のボスのあとは全部クリア")

func test_lose_back_to_chapter_start(t) -> void:
	var run := Run.new_run(8)
	_both(run, "0"); _win(run); Run.choose(run, 0, "card:0"); Run.choose(run, 1, "card:0")
	var deck_after: int = run["players"][0]["deck"].size()
	_both(run, "1")
	run["battle"]["result"] = "lose"
	Run.finish_battle(run)
	t.same(run["phase"], "map", "負けたら地図")
	t.same(run["at"], -1, "章のはじめから")
	t.same(run["players"][0]["deck"].size(), deck_after - 1, "山札も章のはじめの形")
	t.same(run["retries"], 1, "やり直しの数")

func test_shop(t) -> void:
	var run := Run.new_run(8, 2)
	run["players"][0]["gold"] = 100
	for n in run["map"]["nodes"]:
		if n["kind"] == "battle": n["kind"] = "shop"; break
	var shop_id := -1
	for n in run["map"]["nodes"]:
		if n["kind"] == "shop": shop_id = n["id"]; break
	Run._enter(run, shop_id)
	t.same(run["phase"], "shop", "店")
	t.same(run["offers"][0].size(), CD.SHOP_CARDS, "札 3 枚")
	var price: int = run["offers"][0][0]["price"]
	t.same(Run.choose(run, 0, "card:0"), "", "買う")
	t.same(run["players"][0]["gold"], 100 - price, "糸巻きがへる")
	t.same(Run.choose(run, 0, "card:0"), "bad_pick", "売れた札は買えない")
	t.same(Run.choose(run, 1, "card:0"), "no_gold", "糸巻きが足りない")
	t.same(Run.choose(run, 0, "remove:aruku"), "", "札をけす")
	t.same(Run.choose(run, 0, "remove:aruku"), "bad_pick", "けすのは 1 回")
	_both(run, "done")
	t.same(run["phase"], "map", "出る")

func _event_run(key: String) -> Dictionary:
	var run := Run.new_run(8, 2)
	run["event"] = {"key": key, "done": false}
	run["phase"] = "event"
	return run

func test_event_same_bonus(t) -> void:
	var run := _event_run("tea")
	for p in run["players"]: p["hp"] = 10
	_both(run, "a")
	t.check(run["event"]["done"] and run["event"]["same"], "おそろい")
	t.same(run["players"][0]["hp"], 18, "飲む:HP +8")
	t.same(run["players"][0]["gold"], 12, "おそろい:糸巻きも")
	_both(run, "ok")
	t.same(run["phase"], "map", "地図へ")
	var r2 := _event_run("tea")
	for p in r2["players"]: p["hp"] = 10
	Run.choose(r2, 0, "a"); Run.choose(r2, 1, "b")
	t.check(not r2["event"]["same"], "ちがう")
	t.same([r2["players"][0]["hp"], r2["players"][0]["gold"]], [18, 0], "0 は飲むだけ")
	t.same([r2["players"][1]["hp"], r2["players"][1]["gold"]], [10, 12], "1 はつつむだけ")

func test_event_gold_need_and_one_relic(t) -> void:
	var run := _event_run("tin_shop")
	t.same(Run.choose(run, 0, "b"), "no_gold", "糸巻きが足りないと買えない")
	for p in run["players"]: p["gold"] = 40
	_both(run, "b")
	t.same(run["relics"].size(), 1, "遺物は 2 人で 1 つ")
	t.same(run["players"][0]["gold"], 40 - 30 + 15, "おそろいで値引き")

func test_view_for_hides_partner(t) -> void:
	var run := Run.new_run(8)
	_both(run, "0"); _win(run)
	var v := Run.view_for(run, 0)
	t.check(v["players"][0].has("deck") and not v["players"][1].has("deck"), "相棒の山札は数だけ")
	t.check(v["offers"][0] is Array and v["offers"][1] is int, "相棒のごほうびの札は見えない")
	t.check(not v.has("seed") and not v.has("checkpoint") and not v.has("battle"), "種・やり直しの形・戦いは送らない")
	var w = Protocol.from_wire(JSON.parse_string(JSON.stringify(Protocol.to_wire(v))))
	t.same(w["phase"], "reward", "JSON を通しても読める")

func test_same_seed_same_run(t) -> void:
	var a := Run.new_run(12); var b := Run.new_run(12)
	_both(a, "0"); _both(b, "0")
	_win(a); _win(b)
	t.same(var_to_str(a["offers"]), var_to_str(b["offers"]), "同じ種なら同じごほうび")

# 人形の見た目(部屋で選ぶ 0〜3)は 1 回の 2 人に入り、戦いの盤・負けて章のはじめから も同じ見た目
func test_looks_carry_to_battle(t) -> void:
	var run := Run.new_run(3, 1, [2, 3])
	t.check(run["players"].map(func(p): return p["look"]) == [2, 3], "1 回の 2 人に見た目が入る")
	Run.jump_to(run, "c1_second")
	t.check(run["battle"]["players"].map(func(p): return p.get("look")) == [2, 3], "戦いの盤の players に見た目が入る")
	Run.retry_chapter(run)
	t.check(run["players"].map(func(p): return p["look"]) == [2, 3], "章のはじめからでも同じ見た目")
	t.check(Run.new_run(3, 1)["players"].map(func(p): return p["look"]) == [0, 0], "選ばないときは 0")

## 思い出の品:強い敵・ボスに勝つと 2 人とも同じ品(got の keepsake)。ふつうの戦いでは出ない。表の名前は keepsake_data にある
func test_keepsake_on_elite_and_boss(t) -> void:
	const KD = preload("res://rules/data/keepsake_data.gd")
	var run := Run.new_run(8)
	_both(run, "0"); _win(run)
	t.check(not run["got"][0].has("keepsake"), "ふつうの戦いでは品は出ない")
	var r2 := Run.new_run(8)
	r2["at"] = 3
	_both(r2, "4")
	t.same(r2["battle"]["key"], "c1_big", "強い敵")
	_win(r2)
	t.same(r2["got"][0].get("keepsake", ""), "yarn", "強い敵で毛糸玉(席 0)")
	t.same(r2["got"][1].get("keepsake", ""), "yarn", "強い敵で毛糸玉(席 1)")
	var r3 := Run.new_run(8)
	r3["at"] = 5
	_both(r3, "6"); _win(r3)
	t.same(r3["got"][0].get("keepsake", ""), "crown", "1 章のボスで紙の王冠")
	for key in CD.BATTLES:
		var ks := str(CD.BATTLES[key].get("keepsake", ""))
		if ks != "": t.check(KD.ITEMS.has(ks), "戦い %s の品 %s が keepsake_data に無い" % [key, ks])

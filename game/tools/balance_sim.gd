# 釣り合いの試し:章の通しを 自動の 2 人(scripts/battle/auto_player.gd・全部見える = 2 人で話して全部知っている形)で RUNS 回ずつ遊ばせ、
# 1 章(筋書きどおり)・2 章のボスまでの通し の クリアの割合・戦いごとの平均ターン・HP の減り・1 回の合計ターンを出す。
# 動かし方:~/.tools/godot/godot --headless --path game -s res://tools/balance_sim.gd(-- --runs=300)
# 道の選び:2 章の分かれ道は 種で半々。ごほうびは 1 枚目・休むは HP が半分より下なら HP(ほかは札を強く)・店は買える 1 枚目・ふしぎは a。
extends SceneTree

const Run = preload("res://rules/run.gd")
const Rules = preload("res://rules/battle_rules.gd")
const AutoPlayer = preload("res://scripts/battle/auto_player.gd")
const LocalNet = preload("res://scripts/battle/local_net.gd")
const MAX_TURNS := 40
## 聞きもらし:1 人が 1 ターン、相棒の声を聞きもらして「予告のマスを知らない」まま決める割合(章ごと。1 章は案内つき・時間なし、2 章は秒あり)。
## 自動の 2 人は全部見えるので、そのままだと 人より ずっと強い(試しの道具の数。ルールの数ではない)
const SLIP := {1: 0.1, 2: 0.3}
var _rng := RandomNumberGenerator.new()

var runs := 300
var per := {}      # 戦いの名前 → [回数, ターン, HP の減り, 勝ち]

func _battle(run: Dictionary) -> String:
	var s: Dictionary = run["battle"]
	var key: String = s["key"]
	if OS.has_environment("SIM_DEBUG"): print("BATTLE ", key, " seed ", s["seed"])
	var hp0: int = s["players"][0]["hp"] + s["players"][1]["hp"]
	while s["result"] == "" and s["turn"] <= MAX_TURNS:
		var plans := []
		for i in 2:
			var seen := s
			if _rng.randf() < float(SLIP.get(int(s.get("chapter", 1)), 0.0)):
				seen = s.duplicate(true)
				for e in seen["enemies"]: e["intent"] = []
			plans.append(AutoPlayer.plan(seen, i))
		s = Rules.resolve_turn(s, plans)["state"]
	if s["result"] == "": s["result"] = "lose"
	var a: Array = per.get(key, [0, 0, 0, 0])
	per[key] = [a[0] + 1, a[1] + s["turn"], a[2] + hp0 - s["players"][0]["hp"] - s["players"][1]["hp"], a[3] + (1 if s["result"] == "win" else 0)]
	run["battle"] = s
	return s["result"]

## 1 回を chapter のはじめから、その章のボスまで(負けたら止める)。返す値 [勝ったか, 合計ターン]
func play_chapter(seed_value: int, chapter: int, run: Dictionary = {}) -> Array:
	if run.is_empty(): run = Run.new_run(seed_value, chapter)
	var rng := RandomNumberGenerator.new(); rng.seed = seed_value
	var turns := 0
	var guard := 0
	while guard < 200:
		guard += 1
		match run["phase"]:
			"battle":
				var r := _battle(run)
				turns += int(run["battle"]["turn"])
				if r != "win": return [false, turns, run]
				Run.finish_battle(run)
			"map":
				var ch: Array = Run.choices(run)
				var pick := str(ch[rng.randi_range(0, ch.size() - 1)])
				Run.choose(run, 0, pick); Run.choose(run, 1, pick)
			"chapter_clear", "clear":
				return [true, turns, run]
			"shop":
				for i in 2:
					var v := Run.view_for(run, i)
					var offers: Array = v["offers"][i]
					for k in offers.size():
						if not offers[k]["sold"] and v["players"][i]["gold"] >= offers[k]["price"]:
							Run.choose(run, i, "card:%d" % k); break
					Run.choose(run, i, "done")
			_:
				for i in 2:
					var p := LocalNet.auto_pick(Run.view_for(run, i), i, "a" if run["phase"] == "event" else "")
					if p != "": Run.choose(run, i, p)
	return [false, turns, run]

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="): runs = int(a.substr(7))
	_rng.seed = 12345
	var c1 := [0, 0]
	var c2 := [0, 0]
	var both := [0, 0]
	for k in runs:
		var r1 := play_chapter(k + 1, 1)
		c1[0] += 1 if r1[0] else 0; c1[1] += r1[1]
		var r2 := play_chapter(k + 1001, 2)
		c2[0] += 1 if r2[0] else 0; c2[1] += r2[1]
		if r1[0]:   # 1 章 → 2 章 の通し(1 章の終わりの山札・遺物のまま)
			Run.choose(r1[2], 0, "ok"); Run.choose(r1[2], 1, "ok")
			var r3 := play_chapter(k + 1, 2, r1[2])
			both[0] += 1 if r3[0] else 0; both[1] += r1[1] + r3[1]
	var keys := per.keys(); keys.sort()
	for key in keys:
		var a: Array = per[key]
		print("戦い %s:平均 %.1f ターン・2 人の HP の減り 平均 %.1f・勝ち %d/%d" % [key, float(a[1]) / a[0], float(a[2]) / a[0], a[3], a[0]])
	print("1 章(筋書き)クリア:%d/%d(%.0f %%)・平均 %.1f ターン" % [c1[0], runs, 100.0 * c1[0] / runs, float(c1[1]) / runs])
	print("2 章だけ(2 章のはじめの山札)クリア:%d/%d(%.0f %%)・平均 %.1f ターン" % [c2[0], runs, 100.0 * c2[0] / runs, float(c2[1]) / runs])
	print("1 章 → 2 章のボスまで 通しのクリア:%d/%d(%.0f %%)・平均 %.1f ターン" % [both[0], runs, 100.0 * both[0] / runs, float(both[1]) / runs])
	quit()

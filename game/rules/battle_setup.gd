# 戦いのはじめの状態を作る。状態はただの Dictionary(通信でそのまま送れる)。
# ステージ:new_stage(種, n) で n 番目(1 から)、勝ったら next_stage(終わった状態, 新しい種) で次へ(HP を少しもどし、山札はそのまま)。
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")
const Deck = preload("res://rules/deck.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")

const DOLL_ORDER := ["tomoshi", "hariko"]  # プレイヤー 0 = ともし守り、1 = 針子

# lineup だけの戦い(テスト・釣り合いの試し)。stage_info は STAGES の 1 つ(HP の倍率)
static func new_battle(seed_value: int, lineup: Array = Data.FIRST_BATTLE, stage_info: Dictionary = {},
		carry: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s := {"seed": seed_value, "turn": 1, "result": "", "players": [], "enemies": [], "stage": 0, "stages": Data.STAGES.size()}
	var ignore := []  # はじめの引きはできごとにしない
	for i in DOLL_ORDER.size():
		var d: Dictionary = Data.DOLLS[DOLL_ORDER[i]]
		var deck: Array = d["deck"].duplicate()
		var hp: int = d["hp"]
		if i < carry.size():   # 前のステージから:山札(全部の札)と HP を持ちこす
			var c: Dictionary = carry[i]
			deck = c["draw"] + c["hand"] + c["discard"]
			hp = mini(d["hp"], c["hp"] + Data.STAGE_HEAL)
		var p := {"doll": DOLL_ORDER[i], "hp": hp, "block": 0, "pos": d["start"],
			"energy": Data.ENERGY, "draw": deck, "hand": [], "discard": []}
		Deck.shuffle(p["draw"], rng)
		Deck.draw(p, Data.HAND_SIZE, rng, ignore, i)
		s["players"].append(p)
	for e in lineup:
		var enemy := {"kind": e["kind"], "hp": enemy_hp(e["kind"], stage_info), "pos": e["pos"], "intent": []}
		EnemyAI.prepare(enemy, rng, s["players"], s["enemies"].size(), seed_value, 1)
		s["enemies"].append(enemy)
	s["fray_on"] = bool(stage_info.get("fray", true))
	s["fray"] = EnemyAI.choose_fray(s)
	s["rng_state"] = rng.state
	return s

static func enemy_hp(kind: String, stage_info: Dictionary = {}) -> int:
	return int(round(Data.ENEMIES[kind]["hp"] * float(stage_info.get("hp_rate", 1.0))))

# n 番目(1 から)のステージ。carry = 前のステージの players(無ければはじめから)
static func new_stage(seed_value: int, n: int, carry: Array = []) -> Dictionary:
	var info: Dictionary = Data.STAGES[clampi(n, 1, Data.STAGES.size()) - 1]
	var s := new_battle(seed_value, info["lineup"], info, carry)
	s["stage"] = n
	return s

static func next_stage(done: Dictionary, seed_value: int) -> Dictionary:
	return new_stage(seed_value, int(done["stage"]) + 1, done["players"])

static func has_next(s: Dictionary) -> bool:
	return int(s.get("stage", 0)) >= 1 and int(s["stage"]) < Data.STAGES.size()

# このステージは時間を数えるか(練習のステージは数えない。ステージの外の戦いは数える)
static func timed(s: Dictionary) -> bool:
	var n := int(s.get("stage", 0))
	return n < 1 or n > Data.STAGES.size() or Data.STAGES[n - 1]["timed"]

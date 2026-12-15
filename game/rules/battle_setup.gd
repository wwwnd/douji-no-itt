# 戦いのはじめの状態を作る。状態はただの Dictionary(通信でそのまま送れる)。
# 章の中の戦い:from_def(種, 戦いの名前, 1 回(ラン)の 2 人, 置き場の情報)。1 回の流れは rules/run.gd。
# lineup だけの戦い:new_battle(種, 並び)(テスト・釣り合いの試し)。
extends RefCounted

const Data = preload("res://rules/data/battle_data.gd")
const CD = preload("res://rules/data/chapter_data.gd")
const Deck = preload("res://rules/deck.gd")
const EnemyAI = preload("res://rules/enemy_ai.gd")
const Phases = preload("res://rules/battle_phases.gd")

const DOLL_ORDER := ["tomoshi", "hariko"]  # プレイヤー 0 = ランタ、1 = ツムギ

# info:hp_rate(敵の HP の倍率)・fray(ほつれ)・safe・talk・script・gears・timed・relics・chapter・stage・stages・name・boss
# carry:1 回の 2 人 [{doll, hp, max_hp, deck, next_block?, look?}](無ければはじめの山札・HP 最大)
static func new_battle(seed_value: int, lineup: Array = Data.FIRST_BATTLE, info: Dictionary = {},
		carry: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s := {"seed": seed_value, "turn": 1, "result": "", "players": [], "enemies": [], "stage": int(info.get("stage", 0)),
		"stages": int(info.get("stages", 0)), "chapter": int(info.get("chapter", 0)), "name": str(info.get("name", "")),
		"timed": bool(info.get("timed", true)), "safe": bool(info.get("safe", false)), "relics": info.get("relics", []).duplicate(),
		"script": info.get("script", []).duplicate(true), "talk_base": info.get("talk", []).duplicate(), "kind": str(info.get("kind", "battle"))}
	var ignore := []  # はじめの引きはできごとにしない
	var sc: Array = s["script"]
	var first_hand: Array = sc[0].get("hand", []) if not sc.is_empty() else []
	for i in DOLL_ORDER.size():
		var d: Dictionary = Data.DOLLS[DOLL_ORDER[i]]
		var deck: Array = d["deck"].duplicate()
		var hp: int = d["hp"]
		var mx: int = d["hp"]
		var p := {"doll": DOLL_ORDER[i], "block": 0, "pos": d["start"], "energy": Data.ENERGY, "hand": [], "discard": []}
		if i < carry.size():   # 1 回(ラン)から:山札・HP・最大 HP
			var c: Dictionary = carry[i]
			deck = c["deck"].duplicate()
			hp = c["hp"]
			mx = c.get("max_hp", mx)
			p["block"] = int(c.get("next_block", 0))
			p["look"] = int(c.get("look", 0))     # 人形の見た目(盤の形だけ)
		p["hp"] = hp
		p["max_hp"] = mx
		p["draw"] = deck
		p["energy"] += Phases.relic_fx(s, "first_energy")
		p["block"] += Phases.relic_fx(s, "start_block")
		Deck.shuffle(p["draw"], rng)
		if i < first_hand.size():
			Deck.draw_fixed(p, first_hand[i], Data.HAND_SIZE, rng, ignore, i)
		else:
			Deck.draw(p, Data.HAND_SIZE, rng, ignore, i)
		s["players"].append(p)
	for e in lineup:
		var hp_e: int = e["hp"] if e.has("hp") else enemy_hp(e["kind"], info)
		var enemy := {"kind": e["kind"], "hp": hp_e, "max_hp": hp_e, "pos": e["pos"], "intent": []}
		s["enemies"].append(enemy)
	if info.get("boss", "") == "king":
		s["tied"] = true
		s["tails"] = [Vector2i.ZERO, Vector2i.ZERO]
		EnemyAI.choose_tails(s)
	if int(info.get("gears", 0)) > 0:
		s["gears"] = []
		Phases.add_gears(s, int(info["gears"]), rng)
	for k in s["enemies"].size():
		EnemyAI.prepare(s["enemies"][k], rng, s["players"], k, seed_value, 1, s)
	EnemyAI.king_fix(s)
	s["fray_on"] = bool(info.get("fray", true))
	s["fray"] = EnemyAI.choose_fray(s)
	s["rng_state"] = rng.state
	set_talk(s)
	return s

static func enemy_hp(kind: String, info: Dictionary = {}) -> int:
	return int(round(Data.ENEMIES[kind]["hp"] * float(info.get("hp_rate", 1.0))))

# 章の中の戦い:key = chapter_data の BATTLES の名前。ctx = {chapter, stage, stages, timed, relics, kind}
static func from_def(seed_value: int, key: String, carry: Array, ctx: Dictionary) -> Dictionary:
	var b: Dictionary = CD.BATTLES[key]
	var info := b.duplicate(true)
	for k in ctx: info[k] = ctx[k]
	if not info.has("name"): info["name"] = b["name"]
	var s := new_battle(seed_value, b["lineup"], info, carry)
	s["key"] = key
	return s

# この戦いは時間を数えるか(練習 = 1 章は数えない)
static func timed(s: Dictionary) -> bool:
	return bool(s.get("timed", true))

# 上に出す「話してみよう」(席ごと 1 行):筋書きのそのターンの行 > 戦いの行
static func set_talk(s: Dictionary) -> void:
	var sc: Array = s.get("script", [])
	var t: int = s["turn"]
	if t >= 1 and t <= sc.size() and sc[t - 1].has("talk"):
		s["talk"] = sc[t - 1]["talk"]
	else:
		s["talk"] = s.get("talk_base", [])

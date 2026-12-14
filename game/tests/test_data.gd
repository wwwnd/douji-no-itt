# データの表(rules/data)の 1 行が、ほかの表とつながっているか:札・敵・遺物・できごと・章を 1 つ足したとき、足し忘れをここで見つける。
# 足し方は docs/設計図/足し方.md
extends RefCounted

const Data := preload("res://rules/data/battle_data.gd")
const CD := preload("res://rules/data/chapter_data.gd")
const BC := preload("res://scripts/battle/board_config.gd")
const BT := preload("res://scripts/ui/battle_theme.gd")

## 札の kind と、敵の intent・move・できごとの fx・遺物の fx は、ルールの関数が知っている名前だけ
const CARD_KINDS := ["move", "guard", "shift", "attack", "swap", "heal", "guard_all", "clear"]
const INTENTS := ["row", "rows2", "col", "cols2", "cross", "cross2", "x", "box", "ring"]
const MOVES := ["", "hop", "dash", "approach"]
const EVENT_FX := ["hp", "gold", "card", "upgrade", "remove", "next_block", "relic"]
const RELIC_FX := ["start_block", "attack_plus", "max_hp", "win_heal", "first_energy"]
const NODE_KINDS := ["battle", "elite", "treasure", "event", "shop", "rest", "boss"]

func _en(t, ja: String, what: String) -> void:
	t.check(I18n.EN.has(ja) or I18n.Run.EN.has(ja), "%s の英語がない(scripts/i18n_run.gd に 1 行): %s" % [what, ja])

func test_cards(t) -> void:
	for id in Data.CARDS:
		var c: Dictionary = Data.CARDS[id]
		t.check(c["kind"] in CARD_KINDS, "札 %s の kind が知らない名前: %s" % [id, c["kind"]])
		t.check(BT.KIND_ICON.has(c["kind"]) and BT.C_KIND.has(c["kind"]) and CardText.KIND_NAME.has(c["kind"]), "札の kind %s の印・色・呼び名(battle_theme・card_text)" % c["kind"])
		t.check(c["doll"] in ["any"] + Data.DOLLS.keys(), "札 %s の doll" % id)
		t.check(c["rare"] in ["start", "common", "rare"], "札 %s の rare" % id)
		for k in ["cost", "name"]: t.check(c.has(k), "札 %s に %s" % [id, k])
		_en(t, c["name"], "札 " + id)
	for doll in Data.DOLLS:
		for key in ["deck", "first_deck", "fill"]:
			for c in Data.DOLLS[doll][key]: t.check(Data.CARDS.has(c), "%s の %s に無い札: %s" % [doll, key, c])
	for c in CD.REMOVABLE: t.check(Data.CARDS.has(c), "REMOVABLE に無い札: " + c)

func test_enemies(t) -> void:
	for kind in Data.ENEMIES:
		var e: Dictionary = Data.ENEMIES[kind]
		t.check(e["intent"] in INTENTS, "敵 %s の intent が知らない形: %s" % [kind, e["intent"]])
		t.check(str(e.get("move", "")) in MOVES, "敵 %s の move" % kind)
		t.check(e.get("mark", 0) in [0, 1] and str(e.get("shape", "circle")) in ["circle", "square", "triangle", "diamond", "star", "hex"], "敵 %s の mark・shape" % kind)
		t.check(BC.ENEMY_KEYS.has(kind) or BC.ENEMY_STAND_IN.has(kind), "敵 %s の形(board_config の ENEMY_KEYS か ENEMY_STAND_IN)" % kind)
		_en(t, e["name"], "敵 " + kind)

func test_battles_and_chapters(t) -> void:
	for key in CD.BATTLES:
		for u in CD.BATTLES[key]["lineup"]:
			t.check(Data.ENEMIES.has(u["kind"]), "戦い %s の lineup に無い敵: %s" % [key, u["kind"]])
		for seat_gift in CD.BATTLES[key].get("gift", []):
			for c in seat_gift: t.check(Data.CARDS.has(c), "戦い %s の gift に無い札: %s" % [key, c])
		for c in CD.BATTLES[key].get("unlock", []): t.check(Data.CARDS.has(c), "戦い %s の unlock に無い札: %s" % [key, c])
	for ch in CD.CHAPTERS:
		_en(t, ch["name"], "章")
		for step in ch.get("fixed", []):
			t.check(step[0] in NODE_KINDS, "章 %s のマスの種類: %s" % [ch["name"], step[0]])
			if step[1] != "": t.check(CD.BATTLES.has(step[1]), "章 %s の戦い: %s" % [ch["name"], step[1]])
		for b in ch.get("battles", []) + [ch.get("elite", ""), ch.get("boss", "")]:
			if b != "": t.check(CD.BATTLES.has(b), "章 %s の戦い: %s" % [ch["name"], b])
		for path in ch.get("fork", []) + [ch.get("first", []), ch.get("last", [])]:
			for k in path: t.check(k in NODE_KINDS, "章 %s のマスの種類: %s" % [ch["name"], k])
		for ev in ch.get("events", []): t.check(CD.EVENTS.has(ev), "章 %s のできごと: %s" % [ch["name"], ev])

func test_events_and_relics(t) -> void:
	for id in CD.EVENTS:
		var ev: Dictionary = CD.EVENTS[id]
		_en(t, ev["name"], "できごと " + id)
		for side in ["a", "b"]:
			for k in ev[side]["fx"]: t.check(k in EVENT_FX, "できごと %s の fx: %s" % [id, k])
	for id in Data.RELICS:
		_en(t, Data.RELICS[id]["name"], "遺物 " + id)
		for k in Data.RELICS[id]["fx"]: t.check(k in RELIC_FX, "遺物 %s の fx: %s" % [id, k])

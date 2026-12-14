# 戦いの画面:サーバーのできごと(resolve_turn の events)を 1 つずつ見せる。新しいできごとは _play_event の match に 1 つ足す。bs = 戦いの画面(BattleScreen)
extends RefCounted

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")

# ---- サーバーのできごとを順に見せる(1 つ EV_MAX 秒以内) ----
static func _play_turn(bs: BattleScreen, msg: Dictionary) -> void:
	bs.busy = true
	if bs.timed() and bs.seconds_left <= 0.5 and not bs.decided[bs.seat] and bs._me()["hp"] > 0:     # 時間切れ:決めていない人は決めた札(なし)で動く
		bs.banner.modulate.a = 0.0
		bs.lbl_timer_note.text = bs.tr("時間切れ:決めた札で動く"); bs._timeout_note = T.TIMEOUT_NOTE_SEC
	bs.plays.clear(); bs.pending.clear(); bs.partner_n = 0
	bs._refresh()
	Sfx.play(bs, "cards_flip")
	for ev in msg["events"]:
		var d := _play_event(bs, ev)
		if d > 0.0: await bs.get_tree().create_timer(minf(d, T.EV_MAX)).timeout
		if not bs.is_inside_tree(): return
	bs.busy = false
	bs._apply_state_msg(msg)
	if bs.state["result"] == "": bs._show_banner(bs.tr("ターン %d") % bs.turn)

static func _play_event(bs: BattleScreen, ev: Dictionary) -> float:
	var ps: Array = bs.state["players"]
	var es: Array = bs.state["enemies"]
	match ev["type"]:
		"move":
			ps[ev["who"]]["pos"] = ev["to"]
			Sfx.play(bs, "step")
			bs._refresh()
			return bs.board.anim_move(ev["who"], ev["to"], T.EV_MOVE)
		"bump":
			for w in ev["who"]: bs.board.anim_bump(w, T.EV_SHORT)
			Sfx.play(bs, "bump")
			bs._log("ぶつかって、その場に")
			return T.EV_SHORT
		"guard":
			ps[ev["who"]]["block"] = ev["block"]
			Sfx.play(bs, "kindle")
			bs.board.fx_doll("light", ev["who"])
			bs._float(bs.board.dolls[ev["who"]].position, bs.tr("守り %d") % ev["block"], T.C_TEXT_GOOD)
			bs._refresh()
			return T.EV_SHORT
		"shift":
			es[ev["enemy"]]["intent"] = ev.get("intent", [])     # ツムギには新しいマスは来ない
			Sfx.play(bs, "shine")
			bs.board.fx_tiles("shine", es[ev["enemy"]]["intent"])
			bs._log(bs.tr("%s が予告をずらした") % bs.tr(bs._doll_name(ev["who"])))
			bs._refresh()
			return T.EV_SHORT
		"attack":
			var e: Dictionary = es[ev["enemy"]]
			e["hp"] = maxi(0, e["hp"] - ev["damage"])
			var s := "-%d" % ev["damage"]
			bs.board.anim_attack(ev["who"], ev["enemy"], T.EV_HIT, ev["combo"])
			Sfx.play(bs, "combo" if ev["combo"] or ev.get("fray", false) else "sew")
			bs._float(bs.board.enemies[ev["enemy"]].position, s, T.C_TEXT_WARM, bs.tr("ほつれ ×%d") % Data.FRAY_RATE if ev.get("fray", false) else (bs.tr("連携") if ev["combo"] else ""))
			bs._refresh()
			return T.EV_HIT
		"enemy_down":
			bs._log(bs.tr("%s をたおした") % bs.tr(Data.ENEMIES[es[ev["enemy"]]["kind"]]["name"]))
			Sfx.play(bs, "enemy_restore")
			return bs.board.anim_enemy_down(ev["enemy"], T.EV_HIT)
		"enemy_attack":
			bs.board.anim_enemy_strike(ev["enemy"], T.EV_HIT)
			bs.board.fx_tiles("enemy_hit", ev.get("tiles", es[ev["enemy"]]["intent"]))   # 当たったマスは結果なので 2 人とも見える
			Sfx.play(bs, "enemy_attack")
			var hurt_me := false; var blocked_me := false
			for h in ev["hits"]:
				if h["who"] == bs.seat: hurt_me = h["damage"] > 0; blocked_me = h["damage"] == 0 and h["blocked"] > 0
				var p: Dictionary = ps[h["who"]]
				p["hp"] = maxi(0, p["hp"] - h["damage"])
				p["block"] = maxi(0, p["block"] - h["blocked"])
				bs.board.anim_player_hit(h["who"], false, T.EV_HIT)
				bs._float(bs.board.dolls[h["who"]].position, "-%d" % h["damage"], T.C_TEXT_BAD, (bs.tr("守り %d") % h["blocked"]) if h["blocked"] > 0 else "")
				if h["who"] == bs.seat and h["damage"] > 0: bs._hit_edge()
			if hurt_me: Sfx.play(bs, "hurt")
			elif blocked_me: Sfx.play(bs, "block")
			bs._refresh()
			return T.EV_HIT
		"player_down":
			bs._log(bs.tr("%s が倒れた") % bs.tr(bs._doll_name(ev["who"])))
			Sfx.play(bs, "down")
			return bs.board.anim_player_hit(ev["who"], true, T.EV_HIT)
		"intent":
			es[ev["enemy"]]["intent"] = ev.get("tiles", [])
			for k in ["dmg", "aim", "wait", "wind_in"]: if ev.has(k): es[ev["enemy"]][k] = ev[k]
			if ev.has("wind_in"): es[ev["enemy"]]["winding"] = int(ev.get("dmg", 1)) == 0 and Data.ENEMIES[es[ev["enemy"]]["kind"]].has("wind")
			Sfx.play(bs, "enemy_warn")
			bs._refresh()
			return T.EV_SHORT * 0.5
		"skip":
			bs._log(bs.tr("%s:出せないカード(%s)") % [bs.tr(bs._doll_name(ev["who"])), ev["why"]])
		"enemy_move":
			es[ev["enemy"]]["pos"] = ev["to"]
			Sfx.play(bs, "step")
			bs._refresh()
			return bs.board.anim_enemy_move(ev["enemy"], es[ev["enemy"]], T.EV_MOVE)
		"push":     # 歯車のマスで流れた(結果なので 2 人とも見える)
			ps[ev["who"]]["pos"] = ev["to"]
			bs._float(bs.board.dolls[ev["who"]].position, bs.tr("歯車"), T.C_TEXT_SUB)
			bs._log(bs.tr("%s が歯車で流れた") % bs.tr(bs._doll_name(ev["who"])))
			bs._refresh()
			return bs.board.anim_move(ev["who"], ev["to"], T.EV_MOVE)
		"swap":
			bs._log("入れかわった")
		"heal":
			var gain: int = int(ev["hp"]) - int(ps[ev["who"]]["hp"])
			ps[ev["who"]]["hp"] = ev["hp"]
			bs._float(bs.board.dolls[ev["who"]].position, "+%d" % gain, T.C_TEXT_GOOD)
			bs._refresh()
			return T.EV_SHORT
		"clear":
			for e in es:
				e["intent"] = e["intent"].filter(func(t): return not ev.get("tiles", []).has(t))
			Sfx.play(bs, "shine")
			bs.board.fx_doll("light", ev["who"])
			bs._log(bs.tr("%s が まわりの予告を消した") % bs.tr(bs._doll_name(ev["who"])))
			bs._refresh()
			return T.EV_SHORT
		"stop":
			bs._float(bs.board.enemies[ev["enemy"]].position, bs.tr("縫いとめ"), T.C_TEXT_WARM)
			return T.EV_SHORT * 0.5
		"stopped":
			bs._float(bs.board.enemies[ev["enemy"]].position, bs.tr("動けない"), T.C_TEXT_SUB)
			return T.EV_SHORT * 0.5
		"charge":
			if ev.has("wait"): es[ev["enemy"]]["wait"] = ev["wait"]
			bs._float(bs.board.enemies[ev["enemy"]].position, bs.tr("ためている"), T.C_TEXT_SUB)
			return T.EV_SHORT * 0.5
		"winding":
			bs._float(bs.board.enemies[ev["enemy"]].position, bs.tr("ねじを巻いている"), T.C_TEXT_WARM)
			return T.EV_SHORT
		"tail_cut":
			if bs.state.has("tails"):
				for i in bs.state["tails"].size():
					if bs.state["tails"][i] == ev.get("tile"): bs.state["tails"][i] = null
			if bs.state.has("tail_count"): bs.state["tail_count"] = maxi(0, int(bs.state["tail_count"]) - 1)
			bs._float(bs.board.dolls[ev["who"]].position, bs.tr("しっぽを縫った"), T.C_TEXT_WARM)
			Sfx.play(bs, "combo")
			bs._log(bs.tr("%s が しっぽを縫った") % bs.tr(bs._doll_name(ev["who"])))
			bs._refresh()
			return T.EV_HIT
		"untied":
			bs.state["tied"] = false
			bs._show_banner(bs.tr("王さまが ばらばらに"))
			return T.EV_SHORT
		"gears":
			bs._show_banner(bs.tr("歯車が広がった"))
			return T.EV_SHORT
		"saved":
			bs._float(bs.board.dolls[ev["who"]].position, bs.tr("しおりが守った"), T.C_TEXT_GOOD)
			return T.EV_SHORT
	return 0.0

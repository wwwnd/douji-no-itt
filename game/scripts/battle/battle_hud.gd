# 戦いの画面:いまの状態を見せる(上の帯・扇の札・残り秒・見える物の字・いまやること・知らせ・浮かぶ字)。bs = 戦いの画面(BattleScreen)
extends RefCounted

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const EnemyAI := preload("res://rules/enemy_ai.gd")
const DIR_NAME := {Vector2i.UP: "上", Vector2i.DOWN: "下", Vector2i.LEFT: "左", Vector2i.RIGHT: "右"}
const Widgets := preload("res://scripts/battle/battle_widgets.gd")
const CardTop := Widgets.CardTop
const CardArt := preload("res://scripts/ui/card_art.gd")

# ---- 見せる ----
static func _refresh(bs: BattleScreen) -> void:
	if bs.state.is_empty(): return
	var me: Dictionary = bs._me()
	var pa: Dictionary = bs.state["players"][1 - bs.seat]
	var my_max: int = Data.DOLLS[me["doll"]]["hp"]
	bs.lbl_me.text = bs.tr("%s(あなた)") % bs.tr(_doll_name(bs, bs.seat))
	bs.me_hp.k = float(me["hp"]) / my_max; bs.me_hp.queue_redraw()
	bs.lbl_me_hp.text = "%d/%d" % [me["hp"], my_max]
	var el := bs._energy_left()
	bs.lanterns.lit = maxi(el, 0); bs.lanterns.total = Data.ENERGY; bs.lanterns.queue_redraw()
	bs.lbl_energy.text = "%s %d/%d" % [bs.tr(T.WORD_POWER), maxi(el, 0), Data.ENERGY]
	bs.lbl_block.text = (bs.tr("守り %d") % me["block"]) if me["block"] > 0 else ""
	bs.lbl_partner.text = bs.tr(_doll_name(bs, 1 - bs.seat))
	bs.mate_hp.k = float(pa["hp"]) / Data.DOLLS[pa["doll"]]["hp"]; bs.mate_hp.queue_redraw()
	bs.lbl_mate_hp.text = str(pa["hp"])
	bs.mate_face.check = bs.decided[1 - bs.seat]; bs.mate_face.queue_redraw()
	bs.me_face.check = bs.decided[bs.seat]; bs.me_face.queue_redraw()
	bs.lbl_mate_state.text = "" if bs.state["result"] != "" else (bs.tr("✓ 決めた") if bs.decided[1 - bs.seat] else (bs.tr("選んでいる…") if bs.partner_n > 0 else ""))
	bs.lbl_stage.text = _stage_text(bs)
	_refresh_info(bs)
	_refresh_timer(bs)
	var h := _hint(bs)
	bs.lbl_steps.text = h[0]; bs.lbl_hint.text = h[1]
	if not bs._choices().has(bs.cursor): bs.cursor = Vector2i(-1, -1)
	bs.lbl_keys.text = bs._key_hint()
	bs._place_keys()
	_place_hint(bs)
	# 手札
	var hand: Array = me["hand"]
	var order := bs._order()
	var picking := not bs.pending.is_empty() and bs.can_choose()
	for i in bs.cards.size():
		var b := bs.cards[i]
		b.visible = i < hand.size()
		if not b.visible: continue
		var card: Dictionary = Data.card(hand[i])
		var top: CardTop = b.get_meta("top")
		top.kind = card["kind"]; top.cost = card["cost"]; top.order = order.get(i, 0); top.queue_redraw()
		top.top_mid = true
		top.lift = T.px(3); b.clip_contents = not top.top_mid    # はみ出す丸を切らない(絵は TextureRect の中で切れる)
		var sel := order.has(i)
		var art: TextureRect = b.get_meta("art")
		var name_l: Label = b.get_meta("name")
		var desc: Label = b.get_meta("desc")
		art.texture = CardArt.of(card)
		art.visible = art.texture != null
		name_l.visible = not art.visible     # 絵の無い札だけ名前の字(名前はツールチップと説明の窓に残る)
		name_l.text = _card_name(bs, card)
		_fit_desc(desc, _card_name(bs, card))     # 下の帯は札の名前(効きめはマークと数字で:作者 2026-12-15)
		var badge: Widgets.EffectBadge = b.get_meta("badge")
		badge.kind = card["kind"]; badge.num = CardText.badge_num(card); badge.queue_redraw()
		T.set_selected(b, sel)
		var tint: Color = Color.WHITE.lerp(T.C_BADGE.get(T.CARD_GROUP.get(card["kind"], ""), Color.WHITE), T.CARD_TINT_K)   # 組の色でうすく染める
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb := b.get_theme_stylebox(st)
			if sb is StyleBoxTexture and (sb as StyleBoxTexture).modulate_color != tint:
				var d: StyleBoxTexture = sb.duplicate(); d.modulate_color = tint; b.add_theme_stylebox_override(st, d)
		b.disabled = not bs.can_choose() or (not sel and el < card["cost"])
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE if picking else Control.MOUSE_FILTER_STOP   # 決めたあとも長押しで説明を見られる
		top.off = b.disabled; badge.off = b.disabled
		art.modulate = T.C_CARD_ART_OFF if b.disabled else Color.WHITE
		for l in [name_l, desc]:
			l.add_theme_color_override("font_color", T.C_TEXT_OFF if b.disabled else (T.C_TEXT_HI if sel else T.C_TEXT))
		b.modulate.a = _card_alpha(bs)
		b.tooltip_text = "%s(%s)%s" % [_card_name(bs, card), CardText.kind_name(card), _card_desc(bs, card)]
	bs._layout_fan()
	var waiting: bool = bs.decided[bs.seat] and bs.state["result"] == "" and not bs.busy
	bs.btn_decide.disabled = not (bs.can_choose() or (waiting and bs.net != null and bs.net.has_method("send_unselect")))
	bs.btn_decide.text = bs.tr("取り消す") if waiting else bs.tr("決定")
	bs.btn_decide.add_theme_font_size_override("font_size", T.fs(T.FS_CONTROL_PT if waiting else T.FS_HEAD_PT))
	bs.btn_undo.disabled = not bs.can_choose() or (bs.plays.is_empty() and bs.pending.is_empty())
	bs.btn_deck.text = "%d\n%s" % [me.get("draw_count", 0), bs.tr("山札")]
	if bs.deck_card.visible:
		var counts := {}
		for c in me["discard"]: counts[c] = counts.get(c, 0) + 1
		var dl := []
		for c in counts: dl.append("%s×%d" % [bs.tr(Data.card(c)["name"]), counts[c]])
		bs.deck_card.body.text = bs.tr("山札 %d 枚\n捨て札 %d 枚\n%s") % [me.get("draw_count", 0), me["discard"].size(), " ".join(dl)]
	_refresh_marks(bs)

static func _card_alpha(bs: BattleScreen) -> float:
	if bs.decided[bs.seat] and bs.state.get("result", "") == "": return T.FAN_WAIT_ALPHA
	return lerpf(1.0, T.FAN_PICK_ALPHA, bs._fan_k)

## 残り秒:数+ろうそくの棒。10 秒・5 秒で字の知らせと小さな動き(色だけにしない・点滅させない)
static func _refresh_timer(bs: BattleScreen) -> void:
	bs.timer_bar.visible = bs.timed()
	if not bs.timed():     # 練習のステージ:数と棒を出さない
		bs.lbl_timer.text = bs.tr("練習:時間なし")
		bs.lbl_timer.add_theme_font_size_override("font_size", T.fs(T.FS_BODY_PT)); bs.lbl_timer.set_meta("fs_pt", T.FS_BODY_PT)
		bs.lbl_timer.add_theme_color_override("font_color", T.C_TEXT)
		bs.lbl_timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	bs.lbl_timer.add_theme_font_size_override("font_size", T.fs(T.FS_BIG_PT)); bs.lbl_timer.set_meta("fs_pt", T.FS_BIG_PT)
	var s := ceili(bs.seconds_left)
	bs.lbl_timer.text = str(s)
	bs.timer_bar.k = clampf(bs.seconds_left / maxf(bs.turn_seconds, 1.0), 0.0, 1.0)
	var low: bool = s <= T.TIMER_WARN[0] and not bs.busy and bs.state.get("result", "") == ""
	bs.timer_bar.c = T.C_TIMER_LOW if low else T.C_TIMER
	bs.timer_bar.queue_redraw()
	bs.lbl_timer.add_theme_color_override("font_color", T.C_TIMER_LOW if low else T.C_TEXT)
	if bs.busy or bs.state.get("result", "") != "" or s <= 0: return
	if s <= T.TIMER_WARN[-1] and s != bs._ticked:     # 残り 5 秒から 1 秒ごとに小さな時計の音(字と棒の色はそのまま)
		bs._ticked = s
		Sfx.play(bs, "tick")
	for w in T.TIMER_WARN:
		if s <= w and (bs._warned < 0 or bs._warned > w):
			bs._warned = w
			bs.banner.modulate.a = 0.0
			bs.lbl_timer_note.text = bs.tr("あと %d 秒") % w
			bs._timeout_note = 0.0
			if not bs.reduce_motion():
				var tw := bs.lbl_timer.create_tween()
				tw.tween_property(bs.lbl_timer, "scale", Vector2.ONE * T.TIMER_WARN_SCALE, 0.15)
				tw.tween_property(bs.lbl_timer, "scale", Vector2.ONE * (T.TIMER_WARN_SCALE if w == T.TIMER_WARN[-1] else 1.0), 0.25)
	if s > T.TIMER_WARN[0] and bs._timeout_note <= 0.0 and bs.lbl_timer_note.text != "":
		bs.lbl_timer_note.text = ""; bs.lbl_timer.scale = Vector2.ONE

static func _refresh_marks(bs: BattleScreen) -> void:
	var marks := {}
	var put := func(t: Vector2i, key: String, v) -> void:
		if not marks.has(t): marks[t] = {"intent": [false, false]}
		marks[t][key] = v
	for k in bs.state["enemies"].size():
		var e: Dictionary = bs.state["enemies"][k]
		if e["hp"] <= 0: continue
		for t in EnemyAI.tiles_of(e): put.call(t, "enemy", bs.mark_of(e))
		for t in e["intent"]:
			if not marks.has(t): marks[t] = {"intent": [false, false]}
			marks[t]["intent"][bs.mark_of(e)] = true
	if bs.state["players"][bs.seat]["hp"] > 0: put.call(bs.state["players"][bs.seat]["pos"], "me", true)
	if not bs.busy:
		var goal := bs._planned_pos(bs.seat, bs.plays)
		if goal != bs.state["players"][bs.seat]["pos"]: put.call(goal, "plan", true)
		for t in bs._choices(): put.call(t, "pick", true)
	bs.board.set_marks(marks)

## 上の「1 章 3/7」(章の n 番目のマス/ボスまでの数)
static func _stage_text(bs: BattleScreen) -> String:
	return bs.tr("%d 章 %d/%d") % [int(bs.state.get("chapter", 1)), int(bs.state.get("stage", 1)), int(bs.state.get("stages", 1))]

## 札の名前(強くした札は「+」)
static func _card_name(bs: BattleScreen, card: Dictionary) -> String:
	var n := bs.tr(str(Data.CARDS.get(card.get("base", ""), card)["name"]))
	return n + Data.UP_MARK if str(card.get("id", "")).ends_with(Data.UP_MARK) else n

## 見える物・相棒に聞く物(色だけにしない:「?」と字)。1 章(練習)は「話してみよう」も 1 行(筋書きのターンごと)
static func _refresh_info(bs: BattleScreen) -> void:
	var talk: Array = bs.state.get("talk", [])
	bs.lbl_talk.text = (bs.tr("話してみよう:%s") % bs.tr(talk[bs.seat])) if bs.seat < talk.size() and bs.state.get("result", "") == "" else ""
	bs.lbl_talk.visible = bs.lbl_talk.text != ""
	var fray: bool = bs.state.get("fray_on", true)
	var charge := false
	var wind := false
	for e in bs.state["enemies"]:
		if Data.ENEMIES[e["kind"]].has("every"): charge = true
		if Data.ENEMIES[e["kind"]].has("wind"): wind = true
	var nums := [bs.tr("ダメージ"), bs.tr("ねらう人")]
	if fray: nums.append(bs.tr("ほつれ"))
	if charge: nums.append(bs.tr("ため"))
	if wind: nums.append(bs.tr("ねじ"))
	var tiles := [bs.tr("攻撃が来るマス")]
	var tail: bool = bs.state.has("tails") or bs.state.has("tail_count")
	var gear: bool = bs.state.has("gears") or bs.state.has("gear_count")
	if tail: tiles.append(bs.tr("しっぽのマス"))
	if gear: tiles.append(bs.tr("歯車のマス"))
	if bs.seat == 0:
		bs.lbl_see.text = bs.tr("見える:%s") % "・".join(tiles)
		bs.lbl_unknown.text = "? " + "・".join(nums)
	else:
		var extra := []
		if tail: extra.append(bs.tr("しっぽ %d 本") % int(bs.state.get("tail_count", 0)))
		if gear: extra.append(bs.tr("歯車 %d 枚") % int(bs.state.get("gear_count", 0)))
		bs.lbl_see.text = bs.tr("見える:%s") % "・".join(nums) + ("\n" + "・".join(extra) if not extra.is_empty() else "")
		bs.lbl_unknown.text = "? " + "・".join(tiles)
	bs.lbl_ask.text = bs.tr("相棒に聞こう")
	_place_info(bs)

static func _place_info(bs: BattleScreen) -> void:
	if bs.info_box == null or bs.info_plate == null: return
	var h := 0.0     # 折り返した字の高さ(VBox の最小の大きさは折り返しの前の幅で出るので、行の数から数える)
	var n := 0
	for l in bs.info_box.get_children():
		if l.visible and l.text != "":
			l.size.x = bs.info_box.size.x
			h += l.get_line_height() * maxi(l.get_line_count(), 1); n += 1
	bs.info_box.size.y = h + bs.info_box.get_theme_constant("separation") * maxi(n - 1, 0)
	var pad := T.px(T.TOP_PLATE_PAD_PT)
	bs.info_plate.position = bs.info_box.position - Vector2(pad, pad * 0.5)
	bs.info_plate.size = bs.info_box.size + Vector2(pad * 2.0, pad)
	bs.info_plate.visible = not bs.state.is_empty()

static func _place_hint(bs: BattleScreen) -> void:
	if not bs.hint_box.has_meta("bottom"): return
	bs.hint_box.size.y = 0
	var h := bs.hint_box.get_combined_minimum_size().y
	bs.hint_box.size.y = h
	bs.hint_box.position = Vector2(T.side_px(), float(bs.hint_box.get_meta("bottom")) - h)

## いまやること:[手順の行, 1 行]。手順は 1 えらぶ → 2 マス → 3 決定(いまの手順に ▶。色だけにしない)
static func _hint(bs: BattleScreen) -> Array:
	if bs.state["result"] != "": return ["", ""]
	if bs.busy: return ["", bs.tr("みんなが動いている…")]
	if bs._me()["hp"] <= 0: return ["", bs.tr("倒れている。相棒を見守る")]
	if bs.decided[bs.seat]: return ["", bs.tr("札を出した・%s を待っている") % bs.tr(_doll_name(bs, 1 - bs.seat))]
	var step := 1
	var pc := Device.pc()
	var line := bs.tr("札をクリック(右クリックで外す)") if pc else bs.tr("札をタップ(もう一度で外す)")
	if not bs.pending.is_empty():
		step = 2
		match bs.pending["need"]:
			"dir": line = bs.tr("動く先:点滅するマスをクリック") if pc else bs.tr("動く先:点滅するマスをタップ")
			"target": line = bs.tr("ねらう敵:点滅するマスをクリック") if pc else bs.tr("ねらう敵:点滅するマスをタップ")
			"shift_dir": line = bs.tr("予告をずらす向き:点滅するマスをクリック") if pc else bs.tr("予告をずらす向き:点滅するマスをタップ")
	elif not bs.plays.is_empty():
		step = 3; line = bs.tr("よければ右下の「決定」")
	if bs.pending.is_empty():
		var warn := _danger_text(bs)
		if warn != "": line = warn + "\n" + line
	var names := [bs.tr("えらぶ"), bs.tr("マス"), bs.tr("決定")]
	var parts := []
	for i in 3:
		parts.append(("▶%d%s" if i + 1 == step else "%d%s") % [i + 1, names[i]])
	return [" ".join(parts), line]

## 自分が ねらわれているときの一言(作者 2026-12-15「自分のいるマスが攻撃されるマスだと最初わからなかった」)
## ランタ:動いたあとの自分のマスが予告(攻撃が来るマス)に入っている/ツムギ:ねらう人が自分の敵がいる
static func _danger_text(bs: BattleScreen) -> String:
	var pos := bs._planned_pos(bs.seat, bs.plays)
	for e in bs.state["enemies"]:
		if e["hp"] <= 0: continue
		if (e.get("intent", []) as Array).has(pos): return bs.tr("!あなたは攻撃が来るマスにいる。動くか守ろう")
		if e.has("aim") and int(e["aim"]) == bs.seat and int(e.get("wait", 0)) <= 0 and not e.get("winding", false):
			return bs.tr("!敵があなたをねらっている。ランタに安全なマスを聞こう")
	return ""

## 札の下の字を縫い目の内の幅に収める:まず間の空白を外し、まだ広ければ字を小さく(FS_CARD_DESC_MIN_PT まで)
static func _fit_desc(l: Label, t: String) -> void:
	var f: Font = l.get_theme_font("font")
	var w := l.size.x if l.size.x > 0.0 else T.px(T.CARD_PT.x - T.CARD_STITCH_SIDE_PT * 2)
	var sz := T.fs_cap(T.FS_CARD_DESC_PT, T.FS_CARD_DESC_PT)
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w: t = t.replace(" ", "")
	var lo := int(T.px(T.FS_CARD_DESC_MIN_PT))
	while sz > lo and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w: sz -= 1
	l.text = t
	l.add_theme_font_size_override("font_size", sz)

static func _card_desc(bs: BattleScreen, card: Dictionary) -> String:
	return CardText.short(card)

static func _play_text(bs: BattleScreen, p: Dictionary) -> String:
	var s := bs.tr(Data.card(p["card"])["name"])
	if p.has("target") and p["target"] is int and p["target"] < bs.state["enemies"].size():
		s += "→" + bs.tr(Data.ENEMIES[bs.state["enemies"][p["target"]]["kind"]]["name"])
	if p.has("dir") and DIR_NAME.has(p["dir"]): s += "→" + bs.tr(DIR_NAME[p["dir"]])
	return s

static func _doll_name(bs: BattleScreen, i: int) -> String:
	return Data.DOLLS[bs.state["players"][i]["doll"]]["name"] if not bs.state.is_empty() else ""

static func _log(bs: BattleScreen, s: String) -> void:
	bs.log_lines.append(bs.tr(s) if not s.contains("%") else s)
	if bs.log_lines.size() > 30: bs.log_lines.pop_front()
	print("[battle %d] %s" % [bs.seat, s])

## 上の字の下地(帯の色)。parent の後ろに描く
static func _plate(bs: BattleScreen, parent: Control) -> Panel:
	var p := Panel.new(); p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", T.band_box())
	if parent == bs.hud:
		bs.hud.add_child(p)
	else:
		p.show_behind_parent = true
		parent.add_child(p)
	return p

## 右ぞろえの字の幅だけに下地を合わせる(字が無いときは出さない)
static func _hug_plate(bs: BattleScreen, l: Label, p: Panel) -> void:
	p.set_meta("t", l.text)
	p.visible = l.text != ""
	if not p.visible: return
	var pad := T.px(T.TOP_PLATE_PAD_PT)
	var f := l.get_theme_font("font"); var fsz := l.get_theme_font_size("font_size")
	var w := 0.0
	for line in l.text.split("\n"):
		w = maxf(w, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x)
	w = minf(w, l.size.x)
	var h := l.get_line_height() * maxi(l.get_line_count(), 1)
	p.size = Vector2(w + pad * 2.0, h + pad)
	p.position = Vector2(l.size.x - w - pad, -pad * 0.5)

## ターンの知らせ:上の残り秒の下に 0.8 秒(盤の上に字を置かない)
static func _show_banner(bs: BattleScreen, s: String) -> void:
	bs.banner.text = s
	bs.lbl_timer_note.text = ""; bs._timeout_note = 0.0
	_hug_plate(bs, bs.banner, bs.banner_plate); _hug_plate(bs, bs.lbl_timer_note, bs.note_plate)
	if bs._banner_tw: bs._banner_tw.kill()
	var tw := bs.create_tween()
	bs._banner_tw = tw
	bs.banner.modulate.a = 1.0
	tw.tween_interval(T.BANNER_SEC)
	tw.tween_property(bs.banner, "modulate:a", 0.0, 0.3)

## 頭の上の数(22 pt・黒い縁)。sub = 横にそえる小さな字(守りで消えた分)
static func _float(bs: BattleScreen, world_pos: Vector3, s: String, c: Color, sub := "") -> void:
	var box := HBoxContainer.new(); box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", int(T.px(4)))
	var l := T.label(s, T.FS_FLOAT_PT, c, false)
	l.add_theme_color_override("font_outline_color", T.C_SHADOW); l.add_theme_constant_override("outline_size", int(T.px(2)) * 2)
	box.add_child(l)
	if sub != "":
		var l2 := T.label(sub, T.FS_CONTROL_PT, T.C_TEXT_SUB, false)
		l2.add_theme_color_override("font_outline_color", T.C_SHADOW); l2.add_theme_constant_override("outline_size", int(T.px(2)) * 2)
		box.add_child(l2)
	bs.floats.add_child(box)
	box.size = Vector2(T.px(200), T.fs(T.FS_FLOAT_PT) * 1.4)
	var p := bs.board.to_screen(world_pos + Vector3(0, 1.1, 0), bs.size) - Vector2(box.size.x * 0.5, box.size.y)
	box.position = p
	var tw := box.create_tween().set_parallel()
	if not bs.reduce_motion(): tw.tween_property(box, "position:y", p.y - T.px(T.FLOAT_RISE_PT), T.FLOAT_SEC)
	tw.tween_property(box, "modulate:a", 0.0, T.FLOAT_SEC).set_delay(T.FLOAT_SEC * 0.5)
	tw.chain().tween_callback(box.queue_free)

## 自分が受けたときだけ:画面のふちを C_HIT_EDGE で(強さ 0.25・0.3 秒・1 秒 2 回まで・動きを減らす設定では出さない)
static func _hit_edge(bs: BattleScreen) -> void:
	if bs.reduce_motion(): return
	var now := Time.get_ticks_msec() / 1000.0
	bs._hit_times = bs._hit_times.filter(func(t): return now - t < 1.0)
	if bs._hit_times.size() >= T.HIT_EDGE_MAX_PER_SEC: return
	bs._hit_times.append(now)
	var tw := bs.hit_edge.create_tween()
	tw.tween_method(func(v): bs.hit_edge.a = v; bs.hit_edge.queue_redraw(), T.HIT_EDGE_A, 0.0, T.HIT_EDGE_SEC)

# 1 回の通しの画面:場面ごとに中身を作る(地図・ごほうび・宝・休む・店・ふしぎ・章をこえた・クリア)。新しい場面は _rebuild の match に 1 つと、ここに _build_<場面> を足す。bs = RunScreen
extends RefCounted

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const CD := preload("res://rules/data/chapter_data.gd")
const Run := preload("res://rules/run.gd")
const RunWidgets := preload("res://scripts/run_widgets.gd")
const MapNode := RunWidgets.MapNode
const OfferCard := RunWidgets.OfferCard
const TarotCard := preload("res://scripts/battle/battle_widgets.gd").TarotCard

# ---- 地図:列ごとに札のマス。2 人が同じマスを押すと進む ----
static func _build_map(bs: RunScreen, area: Rect2) -> void:
	bs._bottom.clear()
	bs.lbl_phase.text = bs.tr("地図:2 人で同じマスを押すと進む") if bs.run["choices"].size() > 1 or int(bs.run["at"]) < 0 else bs.tr("地図:次のマスを押そう")
	var m: Dictionary = bs.run["map"]
	var cols: int = m["cols"]
	var nsz := Vector2(T.px(T.MAP_NODE_PT.x), T.px(T.MAP_NODE_PT.y))
	var tag_h := T.fs(T.FS_SMALL_PT) * 1.3
	var gap := minf((area.size.x - nsz.x * cols) / maxf(1.0, cols - 1), nsz.x * 1.6)
	var total := nsz.x * cols + gap * (cols - 1)
	var x0 := area.position.x + (area.size.x - total) * 0.5
	var lane_dy := minf(nsz.y * 0.5 + tag_h + T.px(T.TAP_GAP_PT) + nsz.y * 0.5, area.size.y * 0.5 - nsz.y * 0.5 - tag_h)
	var cy := area.position.y + area.size.y * 0.5 - tag_h * 0.5
	var choices: Array = bs.run["choices"]
	var rects := {}
	var port := T.is_portrait()
	if port:   # 縦持ち:下から上へ進む(列 = 段。いちばん上がボス)。道すじは 横にずらす
		var row_h := nsz.y + tag_h * 2.0
		gap = minf((area.size.y - row_h * cols) / maxf(1.0, cols - 1), nsz.y)
		var y0 := area.position.y + (area.size.y - (row_h * cols + gap * (cols - 1))) * 0.5
		var lane_dx := minf(nsz.x * 1.4, area.size.x * 0.5 - nsz.x * 0.5)
		x0 = y0
		lane_dy = lane_dx
	for n in m["nodes"]:
		var lane := float(n["lane"])
		var y := cy + (lane - 0.5) * 2.0 * lane_dy
		var r := Rect2(Vector2(x0 + n["col"] * (nsz.x + gap), y - nsz.y * 0.5), nsz)
		if port:
			var row_h := nsz.y + tag_h * 2.0
			var x := area.get_center().x + (lane - 0.5) * 2.0 * lane_dy
			r = Rect2(Vector2(x - nsz.x * 0.5, x0 + (cols - 1 - int(n["col"])) * (row_h + gap)), nsz)
		rects[n["id"]] = r
		var b := MapNode.make(bs, n, bs._node_name(n))
		b.position = r.position; b.size = r.size
		var here: bool = int(bs.run["at"]) == n["id"]
		var done: bool = bs.run["visited"].has(n["id"]) and not here
		b.done = done; b.here = here
		b.disabled = not choices.has(n["id"])
		b.tooltip_text = _node_tip(bs, n)
		var mine = bs.run["picks"][bs.seat]
		T.set_selected(b, mine != null and int(mine) == n["id"])
		if not b.disabled:
			b.pressed.connect(bs.send.bind(str(n["id"])))
			bs.buttons.append(b)
		bs.content.add_child(b)
		var tags := []
		if here: tags.append([bs.tr("いま"), T.C_TEXT])
		if mine != null and int(mine) == n["id"]: tags.append([bs.tr("あなた"), T.C_TAG_ME])
		var mp = bs.run["picks"][1 - bs.seat]
		if mp != null and int(mp) == n["id"]: tags.append([bs.tr("相棒"), T.C_TAG_MATE])
		var ty := r.end.y + T.px(2)
		for tg in tags:
			var l := T.label(tg[0], T.FS_SMALL_PT, T.C_INK, false)
			l.add_theme_stylebox_override("normal", T.box(tg[1], T.C_INK, 1, 1.0))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.position = Vector2(r.position.x, ty); l.size = Vector2(r.size.x, tag_h)
			bs.content.add_child(l)
			ty += tag_h
	var segs := []
	for n in m["nodes"]:
		for nx in n["next"]:
			var a: Rect2 = rects[n["id"]]; var b: Rect2 = rects[nx]
			var walked: bool = bs.run["visited"].has(n["id"]) and (bs.run["visited"].has(nx))
			if port: segs.append([Vector2(a.get_center().x, a.position.y), Vector2(b.get_center().x, b.end.y + tag_h * 2.0), walked])
			else: segs.append([Vector2(a.end.x, a.get_center().y), Vector2(b.position.x, b.get_center().y), walked])
	bs.lines.nodes = segs
	bs.lines.position = Vector2.ZERO; bs.lines.size = bs.size
	bs.lines.queue_redraw()

static func _node_tip(bs: RunScreen, n: Dictionary) -> String:
	if n["battle"] != "": return bs.tr(CD.BATTLES[n["battle"]]["name"])
	if n["event"] != "": return bs.tr("ふしぎ")
	return bs._node_name(n)

# ---- 札を並べる(ごほうび・店) ----
static func _offer_row(bs: RunScreen, area: Rect2, ids: Array, extra: Array = []) -> Array:
	var n := ids.size()
	var gap := T.px(T.OFFER_GAP_PT)
	var csz := Vector2(minf(T.px(T.OFFER_SLOT_PT.x), (area.size.x - gap * (n - 1)) / maxf(n, 1)),
		minf(T.px(T.OFFER_SLOT_PT.y), area.size.y - T.fs(T.FS_SMALL_PT) * 1.6))
	var x := area.position.x + area.size.x * 0.5 - (csz.x * n + gap * (n - 1)) * 0.5
	var th := 0.0     # 下の字は いちばん高い札に合わせて、札の顔の大きさを そろえる
	for i in n: th = maxf(th, OfferCard.text_height(ids[i], csz.x, CardText.long(Data.card(ids[i]), false), extra[i] if i < extra.size() else ""))
	var k := OfferCard.face_k(csz, th, T.OFFER_FACE_K)
	var out := []
	for i in n:
		var b := OfferCard.make(bs, ids[i], csz, k, CardText.long(Data.card(ids[i]), false), extra[i] if i < extra.size() else "")
		b.position = Vector2(x + i * (csz.x + gap), area.position.y)
		bs.content.add_child(b)
		out.append(b)
	return out

static func _build_reward(bs: RunScreen, area: Rect2) -> void:
	bs._bottom.clear()
	var offers = bs.run["offers"][bs.seat]
	bs.lbl_phase.text = bs.tr("ごほうび:札を 1 枚 山札へ(飛ばしてもよい)")
	if bs._mine_done():
		var pk: String = str(bs.run["picks"][bs.seat])
		bs.lbl_phase.text = bs.tr("ごほうび:選んだ") if pk != "skip" else bs.tr("ごほうび:飛ばした")
		return
	var ids: Array = offers if offers is Array else []
	var cards := _offer_row(bs, area, ids)
	for i in cards.size():
		cards[i].pressed.connect(bs.send.bind("card:%d" % i))
		bs.buttons.append(cards[i])
	bs._add_bottom("飛ばす", false, bs.send.bind("skip"))

static func _build_treasure(bs: RunScreen, area: Rect2) -> void:
	bs._bottom.clear()
	var r: String = str(bs.run["got"][bs.seat].get("relic", ""))
	bs.lbl_phase.text = bs.tr("宝:遺物を見つけた(2 人の物)")
	_big_card(bs, area, bs.tr("― 宝 ―"), bs.tr(Data.RELICS[r]["name"]) if r != "" else bs.tr("からっぽ"), CardText.relic(r) if r != "" else bs.tr("もう遺物は ない"))
	if not bs._mine_done():
		var b := bs._add_bottom("OK", true, bs.send.bind("ok"))
		bs.buttons.append(b)

static func _big_card(bs: RunScreen, area: Rect2, top: String, band: String, body: String) -> TarotCard:
	var c := TarotCard.make(bs, top, band)
	c.body.text = body
	var cw := minf(T.px(T.NEW_CARD_PT.x), area.size.x)
	var chh := minf(T.px(T.NEW_CARD_PT.y), area.size.y)
	c.size = Vector2(cw, chh); c.position = Vector2(area.get_center().x - cw * 0.5, area.position.y)
	bs.content.add_child(c)
	return c

static func _build_rest(bs: RunScreen, area: Rect2) -> void:
	bs._bottom.clear()
	var me := bs._me()
	if bs._mine_done():
		bs.lbl_phase.text = bs.tr("休む:ひと針 休んだ")
		return
	if bs.sub_mode == "up":
		bs.lbl_phase.text = bs.tr("休む:強くする札を選ぶ")
		_card_list(bs, area, Run.upgradable(me), "up:", true)
		bs._add_bottom("もどる", false, func(): bs.sub_mode = ""; bs._rebuild())
		return
	bs.lbl_phase.text = bs.tr("休む:どちらか 1 つ")
	var bsz := Vector2(T.px(T.OFFER_CARD_PT.x * 1.3), T.px(T.OFFER_CARD_PT.y * 0.6))
	var gap := T.px(T.OFFER_GAP_PT)
	var opts := [[bs.tr("HP をもどす") + "\n" + bs.tr("HP +%d") % CD.REST_HEAL, bs.send.bind("heal")],
		[bs.tr("札を強く") + "\n" + bs.tr("1 枚を「+」に"), func(): bs.sub_mode = "up"; bs._rebuild()]]
	var port := T.is_portrait()
	if port: bsz.x = minf(area.size.x, T.px(T.OFFER_CARD_PT.x * 2.0))
	for i in 2:
		var b := T.button(opts[i][0], Vector2(T.OFFER_CARD_PT.x * 1.3, T.OFFER_CARD_PT.y * 0.6), i == 0)
		b.size = bsz
		b.position = Vector2(area.get_center().x - bsz.x - gap * 0.5 + i * (bsz.x + gap), area.position.y + T.px(10))
		if port: b.position = Vector2(area.get_center().x - bsz.x * 0.5, area.position.y + T.px(10) + i * (bsz.y + gap))   # 縦持ち:上下に
		b.pressed.connect(opts[i][1])
		b.disabled = i == 1 and Run.upgradable(me).is_empty()
		bs.content.add_child(b)
		bs.buttons.append(b)

## 札を並べる(休むで強くする・店でけす):ごほうびと同じ札の顔+下に名前(強くするは「→ 強くした効きめ」も)。数が多いと 2〜3 段・小さく
static func _card_list(bs: RunScreen, area: Rect2, ids: Array, prefix: String, show_up: bool) -> void:
	var n := ids.size()
	if n == 0:
		var l := T.label(bs.tr("強くできる札が ない"), T.FS_BODY_PT, T.C_TEXT_SUB)
		l.position = area.position; bs.content.add_child(l)
		return
	var gap := T.px(T.TAP_GAP_PT)
	var unit := Vector2(T.px(T.CARD_PT.x), T.px(T.CARD_PT.y))
	var bodies := []
	for id in ids: bodies.append(("→ " + CardText.short(Data.card(id + Data.UP_MARK))) if show_up else "")
	var best := [-1.0, 1, Vector2.ZERO]    # [札の顔の倍, 段, 1 枚の場所]
	for rows: int in [1, 2, 3]:
		var per := ceili(float(n) / rows)
		var csz := Vector2(minf((area.size.x - gap * (per - 1)) / per, unit.x * T.LIST_FACE_K.y * 1.6), (area.size.y - gap * (rows - 1)) / rows)
		var th := 0.0
		for i in n: th = maxf(th, OfferCard.text_height(ids[i], csz.x, bodies[i], "", T.FS_BODY_PT))
		var k := minf(minf(csz.x / unit.x, (csz.y - th) / unit.y), T.LIST_FACE_K.y)
		if k > best[0]: best = [k, rows, csz]
	var per := ceili(float(n) / int(best[1]))
	var csz: Vector2 = best[2]
	var fk := maxf(float(best[0]), T.LIST_FACE_K.x)
	var x0 := area.get_center().x - (minf(n, per) * (csz.x + gap) - gap) * 0.5
	for i in n:
		var id: String = ids[i]
		var b := OfferCard.make(bs, id, csz, fk, bodies[i], "", T.FS_BODY_PT)
		b.position = Vector2(x0 + (i % per) * (csz.x + gap), area.position.y + (i / per) * (csz.y + gap))
		b.pressed.connect(bs.send.bind(prefix + id))
		bs.content.add_child(b)
		bs.buttons.append(b)

static func _build_shop(bs: RunScreen, area: Rect2) -> void:
	bs._bottom.clear()
	var me := bs._me()
	if bs._mine_done():
		bs.lbl_phase.text = bs.tr("店:出た")
		return
	if bs.sub_mode == "remove":
		bs.lbl_phase.text = bs.tr("店:けす札を選ぶ(糸巻き %d)") % CD.PRICE["remove"]
		var uniq := []
		for c in me["deck"]: if not uniq.has(c): uniq.append(c)
		_card_list(bs, area, uniq, "remove:", false)
		bs._add_bottom("もどる", false, func(): bs.sub_mode = ""; bs._rebuild())
		return
	bs.lbl_phase.text = bs.tr("店:糸巻きで買う(自分の分)")
	var offers: Array = bs.run["offers"][bs.seat] if bs.run["offers"][bs.seat] is Array else []
	var ids := []; var prices := []
	for o in offers:
		ids.append(o["card"])
		prices.append(bs.tr("売れた") if o["sold"] else bs.tr("糸巻き %d") % o["price"])
	var port := T.is_portrait()   # 縦持ち:札は横いっぱい・遺物と「札をけす」は その下に並べる
	var low_h := T.px(T.TAP_PT * 1.6) + T.px(T.TAP_GAP_PT * 2)
	var cards := _offer_row(bs, Rect2(area.position, Vector2(area.size.x, area.size.y - low_h)) if port else Rect2(area.position, Vector2(area.size.x * 0.7, area.size.y)), ids, prices)
	for i in cards.size():
		cards[i].set_off(offers[i]["sold"] or me["gold"] < offers[i]["price"])
		cards[i].pressed.connect(bs.send.bind("card:%d" % i))
		bs.buttons.append(cards[i])
	var shop: Dictionary = bs.run.get("shop", {})
	var rx := area.position.x + area.size.x * 0.72
	var rw := area.size.x * 0.28
	var rb := T.button("", Vector2(T.OFFER_CARD_PT.x, T.TAP_PT * 1.6))
	var r: String = str(shop.get("relic", ""))
	rb.text = (bs.tr("遺物「%s」\n糸巻き %d") % [bs.tr(Data.RELICS[r]["name"]), CD.PRICE["relic"]]) if r != "" and not shop.get("relic_sold", false) else bs.tr("遺物:売れた")
	rb.tooltip_text = CardText.relic(r) if r != "" else ""
	rb.disabled = r == "" or shop.get("relic_sold", false) or me["gold"] < CD.PRICE["relic"]
	var cy := area.position.y
	for cd in cards: cy = maxf(cy, (cd as Control).position.y + (cd as Control).size.y)
	if port: rw = (area.size.x - T.px(T.TAP_GAP_PT)) * 0.5; rx = area.position.x
	rb.size = Vector2(rw, T.px(T.TAP_PT * 1.6)).max(rb.get_combined_minimum_size()); rb.position = Vector2(rx, area.position.y)
	if port: rb.position.y = cy + T.px(T.TAP_GAP_PT * 2)
	rb.pressed.connect(bs.send.bind("relic"))
	bs.content.add_child(rb); bs.buttons.append(rb)
	var del := T.button(bs.tr("札をけす\n糸巻き %d") % CD.PRICE["remove"], Vector2(T.OFFER_CARD_PT.x, T.TAP_PT * 1.6))
	del.size = rb.size.max(del.get_combined_minimum_size()); del.position = Vector2(rx, rb.position.y + rb.size.y + T.px(T.TAP_GAP_PT))
	if port: del.position = Vector2(rx + rw + T.px(T.TAP_GAP_PT), rb.position.y)
	del.disabled = shop.get("removed", [false, false])[bs.seat] or me["gold"] < CD.PRICE["remove"]
	del.pressed.connect(func(): bs.sub_mode = "remove"; bs._rebuild())
	bs.content.add_child(del); bs.buttons.append(del)
	bs._add_bottom("出る", true, bs.send.bind("done"))

static func _build_event(bs: RunScreen, area: Rect2) -> void:
	bs._bottom.clear()
	var ev: Dictionary = bs.run["event"]
	var e: Dictionary = CD.EVENTS[ev["key"]]
	bs.lbl_phase.text = bs.tr("ふしぎ:2 人が同じ物を選ぶと おそろい のおまけ")
	var port := T.is_portrait()   # 縦持ち:札は上のまん中・選ぶボタンは その下に横いっぱい
	var cw := minf(T.px(T.NEW_CARD_PT.x), area.size.x * (1.0 if port else 0.45))
	var c := TarotCard.make(bs, bs.tr("― ふしぎ ―"), bs.tr(e["name"]))
	c.size = Vector2(cw, minf(T.px(T.NEW_CARD_PT.y), area.size.y)); c.position = area.position + Vector2(area.size.x * 0.05, 0)
	if port:
		c.size.y = minf(T.px(T.NEW_CARD_PT.y), area.size.y - (T.px(T.TAP_PT * 1.4) + T.px(T.TAP_GAP_PT * 2)) * 2.0)
		c.position = Vector2(area.get_center().x - cw * 0.5, area.position.y)
	bs.content.add_child(c)
	if ev.get("done", false):
		var mine: Dictionary = ev["result"][bs.seat]
		var txt := bs.tr(e["text"]) + "\n" + (bs.tr("おそろい!") if ev.get("same", false) else bs.tr("ちがう物を選んだ"))
		c.body.text = txt
		var got := []
		for k in mine:
			match k:
				"hp": got.append(bs.tr("HP %+d") % mine[k])
				"gold": got.append(bs.tr("糸巻き %+d") % mine[k])
				"card": got.append(bs.tr("「%s」を山札へ") % bs._card_name(mine[k]))
				"up": got.append(bs.tr("「%s」に強くした") % bs._card_name(mine[k]))
				"removed": got.append(bs.tr("「%s」をけした") % bs._card_name(mine[k]))
				"next_block": got.append(bs.tr("次の戦いのはじめ 守り %d") % mine[k])
				"relic": got.append(bs.tr("遺物「%s」") % bs.tr(Data.RELICS[mine[k]]["name"]))
		bs.lbl_got.text = "・".join(got) if not got.is_empty() else bs.tr("何も おきなかった")
		if bs.run["picks"][bs.seat] == null: bs.buttons.append(bs._add_bottom("OK", true, bs.send.bind("ok")))
		return
	c.body.text = bs.tr(e["text"])
	if bs._mine_done():
		bs.lbl_phase.text = bs.tr("ふしぎ:「%s」を選んだ") % bs.tr(e[bs.run["picks"][bs.seat]]["label"])
		return
	var bx := c.position.x + c.size.x + T.px(T.OFFER_GAP_PT * 2)
	var bw := area.end.x - bx
	var bh := T.px(T.TAP_PT * 1.4)
	var by := area.position.y
	if port: bx = area.position.x; bw = area.size.x; by = c.position.y + c.size.y + T.px(T.TAP_GAP_PT * 2)
	for i in 2:
		var key: String = ["a", "b"][i]
		var b := T.button("%d  %s\n%s" % [i + 1, bs.tr(e[key]["label"]), _fx_text(bs, e[key]["fx"])], Vector2(T.OFFER_CARD_PT.x * 1.5, T.TAP_PT * 1.4))
		b.size = Vector2(bw, bh).max(b.get_combined_minimum_size())
		b.position = Vector2(bx, by + i * (bh + T.px(T.TAP_GAP_PT * 2)))
		b.disabled = bs._me()["gold"] < int(e[key].get("gold_need", 0))
		b.pressed.connect(bs.send.bind(key))
		bs.content.add_child(b); bs.buttons.append(b)

static func _fx_text(bs: RunScreen, fx: Dictionary) -> String:
	var parts := []
	for k in fx:
		match k:
			"hp": parts.append(bs.tr("HP %+d") % fx[k])
			"gold": parts.append(bs.tr("糸巻き %+d") % fx[k])
			"card": parts.append(bs.tr("札 1 枚"))
			"upgrade": parts.append(bs.tr("札 1 枚を強く"))
			"remove": parts.append(bs.tr("はじめの札を 1 枚けす"))
			"next_block": parts.append(bs.tr("次の戦い 守り %d") % fx[k])
			"relic": parts.append(bs.tr("遺物"))
	return "・".join(parts)

static func _build_chapter_clear(bs: RunScreen, area: Rect2) -> void:
	bs._bottom.clear()
	bs.lbl_phase.text = bs.tr("章の終わり")
	var nxt: Dictionary = CD.CHAPTERS[mini(int(bs.run["chapter"]), CD.CHAPTERS.size() - 1)]
	_big_card(bs, area, bs.tr("― %d 章 ―") % int(bs.run["chapter"]), bs.tr("クリア"), bs.tr("思い出が ひとつ もどってきた。") + "\n" + bs.tr("次は「%s」。HP が もどる。") % bs.tr(nxt["name"]))
	if not bs._mine_done(): bs.buttons.append(bs._add_bottom("次の章へ", true, bs.send.bind("ok")))

static func _build_clear(bs: RunScreen, area: Rect2) -> void:
	bs._bottom.clear()
	bs.lbl_phase.text = bs.tr("おしまい")
	_big_card(bs, area, bs.tr("― ともしといと ―"), bs.tr("全部 クリア"), bs.tr("勝った戦い %d・ターン %d・やり直し %d") % [int(bs.run["battles_won"]), int(bs.run["turns"]), int(bs.run["retries"])])
	bs.buttons.append(bs._add_bottom("はじめから", true, bs.press_again))
	bs.btn_title = bs._add_bottom("タイトルへ", false, bs.press_title)

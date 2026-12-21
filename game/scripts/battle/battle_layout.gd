# 戦いの画面:置き方(画面の大きさが変わるたび)と部品を作る。bs = 戦いの画面(BattleScreen)。色・大きさは T(battle_theme.gd)の名前だけ
extends RefCounted

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const Widgets := preload("res://scripts/battle/battle_widgets.gd")
const Bar := Widgets.Bar
const TarotCard := Widgets.TarotCard

# ---- 置き方(画面の大きさが変わるたび) ----
static func _layout(bs: BattleScreen) -> void:
	var W := bs.get_viewport_rect().size.x
	var H := bs.get_viewport_rect().size.y
	bs.size = Vector2(W, H)
	if T.is_portrait():
		_layout_portrait(bs)
		return
	var side_px := T.side_px()
	var bottom := H - T.bottom_px()
	var gap := T.px(T.TAP_GAP_PT)
	var R := W - side_px
	bs.view.position = Vector2.ZERO; bs.view.size = Vector2(W, H)
	bs.board.fit(W / H, bs.get_window().size.y)
	bs.hud.position = Vector2.ZERO; bs.hud.size = Vector2(W, H)
	bs.world.position = Vector2.ZERO; bs.world.size = Vector2(W, H)
	# 上:左に自分・まん中に残り秒・右に相棒とメニュー
	var top := T.px(T.HUD_TOP_PT)
	bs.me_panel.place(Vector2(W, H), side_px, top)
	# 右上:メニュー(すみ)・その左に相棒
	var ms := Vector2(T.px(T.MENU_BTN_PT.x), T.px(T.MENU_BTN_PT.y)).max(bs.btn_menu.get_combined_minimum_size())
	bs.btn_menu.size = ms; bs.btn_menu.position = Vector2(R - ms.x, top)
	bs.mate_panel.place(Vector2(W, H), bs.btn_menu.position.x - gap, top)
	# まん中の上:残り秒(数+ろうそくの棒)・その下に知らせ
	var tw := T.px(T.TIMER_BAR_PT.x)
	bs.lbl_stage.size = Vector2(tw, T.fs(T.FS_SMALL_PT) * 1.3); bs.lbl_stage.position = Vector2(W * 0.5 - tw * 0.5, top - T.px(2))
	bs.lbl_timer.size = Vector2(tw, T.fs(T.FS_BIG_PT) * 1.15); bs.lbl_timer.position = Vector2(W * 0.5 - tw * 0.5, bs.lbl_stage.position.y + bs.lbl_stage.size.y - T.px(4))
	bs.lbl_timer.pivot_offset = bs.lbl_timer.size * 0.5
	bs.timer_bar.size = Vector2(tw, T.px(T.TIMER_BAR_PT.y)); bs.timer_bar.position = Vector2(W * 0.5 - tw * 0.5, bs.lbl_timer.position.y + bs.lbl_timer.size.y)
	# 残り秒の知らせ・「ターン n」は残り秒の左(盤の上に字を置かない。同じ所に 1 つずつ)
	var nl := bs.me_panel.lbl_name.position.x + T.px(150)
	bs.lbl_timer_note.size = Vector2(bs.lbl_timer.position.x - T.px(8) - nl, T.fs(T.FS_BODY_PT) * 2.6)
	bs.lbl_timer_note.position = Vector2(nl, top)
	bs.banner.size = bs.lbl_timer_note.size; bs.banner.position = bs.lbl_timer_note.position
	var pad := T.px(T.TOP_PLATE_PAD_PT)
	bs.timer_plate.position = bs.lbl_stage.position - Vector2(pad, 0)
	bs.timer_plate.size = Vector2(tw + pad * 2.0, bs.timer_bar.position.y + bs.timer_bar.size.y + pad - bs.lbl_stage.position.y)
	bs._hug_plate(bs.banner, bs.banner_plate); bs._hug_plate(bs.lbl_timer_note, bs.note_plate)
	# 右下のはし:決定
	var dsz := Vector2(T.px(T.DECIDE_PT.x), T.px(T.DECIDE_PT.y)).max(bs.btn_decide.get_combined_minimum_size())
	bs.btn_decide.size = dsz; bs.btn_decide.position = Vector2(R - dsz.x, bottom - dsz.y)
	# 左下:↶ 戻す・山札
	var s := T.px(T.SIDE_BTN_PT)
	var ss := Vector2(s, s).max(bs.btn_undo.get_combined_minimum_size()).max(bs.btn_deck.get_combined_minimum_size())
	bs.btn_undo.size = ss; bs.btn_undo.position = Vector2(side_px, bottom - ss.y)
	bs.btn_deck.size = ss; bs.btn_deck.position = Vector2(side_px + ss.x + gap, bottom - ss.y)
	# 下のまん中:扇
	_layout_fan(bs)
	# 盤:まん中・横いっぱい。手前のふちは「マスを選ぶあいだ(扇を下げた)」の扇の上より 8 pt 上
	var fan_top := _fan_bottom(bs) - T.px(T.CARD_PT.y) + T.px(T.FAN_PICK_DROP_PT)
	# 横は左下のボタン(↶・山札)と右下の決定の列をよける(16:9・16:10 のパソコンでは盤が横で決まり、手前のすみのマスが決定に重なるため)
	var col := maxf(bs.btn_deck.position.x + ss.x - side_px, dsz.x) + gap
	var board_area := Rect2(side_px + col, T.px(T.BOARD_TOP_PT), R - side_px - col * 2.0, fan_top - T.px(T.BOARD_FAN_GAP_PT) - T.px(T.BOARD_TOP_PT))
	# 奥の敵の頭:画面の上で見切れない・下地のない上の帯(自分・相棒)の真下なら その下へ(盤を小さく・見下ろしを上げる。マス 44 pt は守る)。
	# まん中の残り秒は字に下地があるので、頭が重なってもよい(下地ごしに見え、字も読める)
	var hg := T.px(T.BOARD_HEAD_GAP_PT)
	var blocks := [_ink_rect(bs.me_panel.parts()).grow(hg), _ink_rect([bs.btn_menu] + bs.mate_panel.parts()).grow(hg)]
	bs.board.frame(board_area, Vector2(W, H), -1.0, T.px(T.BOARD_HEAD_TOP_PT), blocks)
	bs.set_meta("board_area", board_area)
	# 左(自分の下・盤の左):見える物・相棒に聞く物・話してみよう(練習のステージ)
	var br := bs.board.board_rect(Vector2(W, H))
	var lan: Control = bs.me_panel.lanterns
	var lp := Vector2(T.px(T.LESSON_PAD_PT.x), T.px(T.LESSON_PAD_PT.y))   # 練習の欄の下地のゆとり(下地が 安全な場所・盤に はみ出さないよう 字を内へ)
	bs.info_box.position = Vector2(side_px + lp.x, lan.position.y + lan.size.y + T.px(8) + lp.y)
	bs.info_box.size = Vector2(maxf(col - gap, br.position.x - gap - side_px) - lp.x * 2.0, 0)
	bs._place_info()
	# 扇の左(左下のボタンの上):いまやること
	var hint_w := bs.cards[0].position.x - gap - side_px if bs.cards.size() > 0 else T.px(200)
	bs.hint_box.size = Vector2(hint_w, 0); bs.hint_box.set_meta("bottom", bs.btn_undo.position.y - gap)
	bs._place_hint()
	bs.floats.position = Vector2.ZERO; bs.floats.size = Vector2(W, H)
	bs.hit_edge.position = Vector2.ZERO; bs.hit_edge.size = Vector2(W, H)
	# 窓(大きな札)と、そのボタン(左下・右下)
	var rb := Vector2(T.px(T.WINDOW_BTN_PT.x), T.px(T.WINDOW_BTN_PT.y))
	var ch := minf(T.px(T.BIG_CARD_PT.y), bottom - rb.y - gap - T.px(16))
	var cw := minf(T.px(T.BIG_CARD_PT.x), W * 0.4)
	var card_rect := Rect2(Vector2(W * 0.5 - cw * 0.5, T.px(12)), Vector2(cw, ch))
	var back_rect := Rect2(Vector2(side_px, bottom - rb.y), rb)
	var go_rect := Rect2(Vector2(R - rb.x, bottom - rb.y), rb)
	for d in [bs.result_window, bs.wait_window]: d.place(Vector2(W, H), card_rect, back_rect, go_rect)
	bs.card_window.place(Vector2(W, H), card_rect, gap, go_rect)
	var c: Control = bs.deck_card
	c.size = card_rect.size; c.position = card_rect.position; c.pivot_offset = c.size * 0.5
	c.position.x = side_px
	c.size.y = minf(ch, bs.btn_deck.position.y - gap - T.px(12))
	# パソコン:キーの案内は右下(決定の上)に小さく
	# (盤は決定の列をよけているので、決定の上の列に 1 行 1 つずつ・下ぞろえ)
	var kh := T.fs(T.FS_SMALL_PT) * 1.35 * 6.0
	bs.lbl_keys.set_meta("right", R)
	bs.lbl_keys.size = Vector2(maxf(dsz.x, T.px(T.KEY_HINT_W_PT)), kh)
	bs.lbl_keys.position.y = bs.btn_decide.position.y - T.px(T.KEY_HINT_GAP_PT) - kh
	bs._place_keys()

## 縦持ち(見本):上から 自分・残り秒・相棒とメニュー/見える物(横いっぱい)/盤(横いっぱい)/扇(横いっぱい)/↶・山札・いまやること・決定
static func _layout_portrait(bs: BattleScreen) -> void:
	var W := bs.size.x
	var H := bs.size.y
	var side_px := T.side_px()
	var bottom := H - T.bottom_px()
	var gap := T.px(T.TAP_GAP_PT)
	var row := T.px(T.PORTRAIT_ROW_GAP_PT)
	var R := W - side_px
	bs.view.position = Vector2.ZERO; bs.view.size = Vector2(W, H)
	bs.board.fit(W / H, bs.get_window().size.y)
	for c in [bs.hud, bs.world, bs.floats, bs.hit_edge]: c.position = Vector2.ZERO; c.size = Vector2(W, H)
	# 1 段目:左に自分・右すみにメニュー・その間に残り秒
	var top := T.top_px()
	bs.me_panel.place(Vector2(W, H), side_px, top)
	var ms := Vector2(T.px(T.MENU_BTN_PT.x), T.px(T.MENU_BTN_PT.y)).max(bs.btn_menu.get_combined_minimum_size())
	bs.btn_menu.size = ms; bs.btn_menu.position = Vector2(R - ms.x, top)
	var tw := T.px(T.PORTRAIT_TIMER_W_PT)
	var cx := (bs.me_panel.lbl_hp.position.x + T.px(40) + bs.btn_menu.position.x) * 0.5
	bs.lbl_stage.size = Vector2(tw, T.fs(T.FS_SMALL_PT) * 1.3); bs.lbl_stage.position = Vector2(cx - tw * 0.5, top - T.px(2))
	bs.lbl_timer.size = Vector2(tw, T.fs(T.FS_BIG_PT) * 1.15); bs.lbl_timer.position = Vector2(cx - tw * 0.5, bs.lbl_stage.position.y + bs.lbl_stage.size.y - T.px(4))
	bs.lbl_timer.pivot_offset = bs.lbl_timer.size * 0.5
	bs.timer_bar.size = Vector2(tw, T.px(T.TIMER_BAR_PT.y)); bs.timer_bar.position = Vector2(cx - tw * 0.5, bs.lbl_timer.position.y + bs.lbl_timer.size.y)
	var pad := T.px(T.TOP_PLATE_PAD_PT)
	bs.timer_plate.position = bs.lbl_stage.position - Vector2(pad, 0)
	bs.timer_plate.size = Vector2(tw + pad * 2.0, bs.timer_bar.position.y + bs.timer_bar.size.y + pad - bs.lbl_stage.position.y)
	var row1_end := maxf(bs.timer_plate.position.y + bs.timer_plate.size.y, maxf(bs.btn_menu.position.y + ms.y, bs.me_panel.lanterns.position.y + bs.me_panel.lanterns.size.y))
	# 2 段目:右に相棒、左に見える物
	var top2 := row1_end + row
	bs.mate_panel.place(Vector2(W, H), R, top2)
	var mate_l := bs.mate_panel.lbl_hp.position.x
	bs.info_box.position = Vector2(side_px + pad, top2)
	bs.info_box.size = Vector2(mate_l - gap - side_px - pad * 2.0, 0)
	bs._place_info()
	var info_end := maxf(bs.info_box.position.y + bs.info_box.size.y + pad * 0.5, bs.mate_panel.lbl_state.position.y + bs.mate_panel.lbl_state.size.y)
	bs.lbl_timer_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bs.banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bs.lbl_timer_note.size = Vector2(W * 0.7, T.fs(T.FS_BODY_PT) * 2.6)
	bs.lbl_timer_note.position = Vector2(W * 0.5 - bs.lbl_timer_note.size.x * 0.5, info_end + row)
	bs.banner.size = bs.lbl_timer_note.size; bs.banner.position = bs.lbl_timer_note.position
	bs._hug_plate(bs.banner, bs.banner_plate); bs._hug_plate(bs.lbl_timer_note, bs.note_plate)
	# いちばん下の段:左に ↶ 戻す・山札、右に決定、間に いまやること
	var dsz := Vector2(T.px(T.DECIDE_PT.x), T.px(T.DECIDE_PT.y)).max(bs.btn_decide.get_combined_minimum_size())
	bs.btn_decide.size = dsz; bs.btn_decide.position = Vector2(R - dsz.x, bottom - dsz.y)
	var s := T.px(T.SIDE_BTN_PT)
	var ss := Vector2(s, s).max(bs.btn_undo.get_combined_minimum_size()).max(bs.btn_deck.get_combined_minimum_size())
	bs.btn_undo.size = ss; bs.btn_undo.position = Vector2(side_px, bottom - ss.y)
	bs.btn_deck.size = ss; bs.btn_deck.position = Vector2(side_px + ss.x + gap, bottom - ss.y)
	# 扇:ボタンの段の上に横いっぱい
	_layout_fan(bs)
	var fan_top := _fan_bottom(bs) - T.card_px().y - T.px(T.CARD_LIFT_PT)
	# いまやること:扇の上に横いっぱい(下ぞろえ。手順 1 行+2 行ぶん空けておく)
	bs.hint_box.size = Vector2(R - side_px * 2.0, 0); bs.hint_box.set_meta("bottom", fan_top - T.px(4))
	bs.hint_box.set_meta("left", side_px * 2.0)
	bs._place_hint()
	var hint_top := fan_top - T.px(4) - T.fs(T.FS_SMALL_PT) * 1.3 - T.fs(T.FS_CONTROL_PT) * 1.3 * 2.0
	# 盤:見える物の下から いまやることの上まで・横いっぱい
	var board_area := Rect2(side_px, info_end + row, R - side_px, hint_top - T.px(T.BOARD_FAN_GAP_PT) - (info_end + row))
	bs.board.frame(board_area, Vector2(W, H), -1.0, info_end + row, [])
	bs.set_meta("board_area", board_area)
	# 窓(大きな札)と、そのボタン(左下・右下)
	var rb := Vector2(T.px(T.WINDOW_BTN_PT.x), T.px(T.WINDOW_BTN_PT.y))
	var cw := minf(T.px(T.BIG_CARD_PT.x), W - side_px * 2.0)
	var ch := minf(T.px(T.BIG_CARD_PT.y), bottom - rb.y - gap - top)
	var card_rect := Rect2(Vector2(W * 0.5 - cw * 0.5, H * 0.5 - ch * 0.5 - rb.y * 0.5), Vector2(cw, ch))
	var back_rect := Rect2(Vector2(side_px, bottom - rb.y), rb)
	var go_rect := Rect2(Vector2(R - rb.x, bottom - rb.y), rb)
	for d in [bs.result_window, bs.wait_window]: d.place(Vector2(W, H), card_rect, back_rect, go_rect)
	bs.card_window.place(Vector2(W, H), card_rect.grow_side(SIDE_TOP, T.px(T.CARD_PT.y) * T.NEW_FACE_K + gap), gap, go_rect)   # 札の顔を上に足す
	var c: Control = bs.deck_card
	c.size = card_rect.size; c.position = card_rect.position; c.pivot_offset = c.size * 0.5
	bs.lbl_keys.visible = false

## 物が じっさいに描く所を合わせた四角(字は字の幅だけ。箱の広い字の札で盤を小さくしすぎない)
static func _ink_rect(list: Array) -> Rect2:
	var out := Rect2()
	var first := true
	for c in list:
		var r := (c as Control).get_rect()
		if c is Label:
			var l := c as Label
			var w := 0.0
			for line in l.text.split("\n"):
				w = maxf(w, l.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
			w = minf(w, r.size.x)
			if w <= 0.0: continue
			match l.horizontal_alignment:
				HORIZONTAL_ALIGNMENT_RIGHT: r = Rect2(r.end.x - w, r.position.y, w, r.size.y)
				HORIZONTAL_ALIGNMENT_CENTER: r = Rect2(r.position.x + (r.size.x - w) * 0.5, r.position.y, w, r.size.y)
				_: r.size.x = w
		if first: out = r; first = false
		else: out = out.merge(r)
	return out

## 扇のまん中の札の下のふち:いちばん外の札も(傾けた角まで)下の安全な場所の内に
static func _fan_bottom(bs: BattleScreen) -> float:
	var mid0 := float(Data.HAND_SIZE - 1) * 0.5
	if T.is_portrait():   # 縦持ち:扇の下にボタンの段(↶・山札・いまやること・決定)
		return bs.size.y - T.bottom_px() - T.px(T.DECIDE_PT.y) - T.px(T.PORTRAIT_ROW_GAP_PT) - T.px(T.CARD_ARC_PT) * mid0 - T.card_px().x * 0.5 * sin(deg_to_rad(T.CARD_TILT_DEG * mid0))
	return bs.size.y - T.bottom_px() - T.px(T.CARD_ARC_PT) * mid0 - T.px(T.CARD_PT.x) * 0.5 * sin(deg_to_rad(T.CARD_TILT_DEG * mid0))

## 扇:5 枚を下のまん中に。1 枚 CARD_TILT_DEG ずつ傾け、外ほど少し下げる。選んだ札は上げる。マスを選ぶあいだは全体を下げてうすく
static func _layout_fan(bs: BattleScreen) -> void:
	if bs.cards.is_empty(): return
	var W := bs.size.x
	var bottom := bs.size.y - T.bottom_px()
	var csz := T.card_px()
	var gap := T.px(T.CARD_GAP_PT)
	var drop := 0.0 if T.is_portrait() else T.px(T.FAN_PICK_DROP_PT)   # 縦持ちは盤と扇が離れているので下げない
	var n := 0
	for c in bs.cards: if c.visible: n += 1
	n = maxi(n, 1)
	var w := csz.x * n + gap * (n - 1)
	var x := W * 0.5 - w * 0.5
	bottom = _fan_bottom(bs)
	var order := bs.picks.order()
	var k := 0
	for i in bs.cards.size():
		var b := bs.cards[i]
		if not b.visible: continue
		var mid := float(n - 1) * 0.5
		var off := float(k) - mid
		b.size = csz
		b.pivot_offset = Vector2(csz.x * 0.5, csz.y)
		b.rotation = deg_to_rad(off * T.CARD_TILT_DEG)
		var lift := T.px(T.CARD_LIFT_PT) if order.has(i) and bs._fan_k < 0.5 else 0.0
		if lift == 0.0 and i == bs._hover_card and bs._fan_k < 0.5 and not b.disabled and b.mouse_filter == Control.MOUSE_FILTER_STOP:
			lift = T.px(T.HOVER_LIFT_PT)
		b.position = Vector2(x + k * (csz.x + gap), bottom - csz.y + T.px(T.CARD_ARC_PT) * absf(off) - lift + drop * bs._fan_k)
		k += 1

# ---- 部品を作る ----
static func _build_hud(bs: BattleScreen) -> void:
	bs.hud = Control.new(); bs.hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bs.add_child(bs.hud)
	bs.me_panel = BattleScreen.TopPanels.MePanel.new(); bs.hud.add_child(bs.me_panel)
	bs.mate_panel = BattleScreen.TopPanels.MatePanel.new(); bs.hud.add_child(bs.mate_panel)
	bs.timer_plate = bs._plate(bs.hud)
	bs.lbl_stage = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB); bs.lbl_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bs.hud.add_child(bs.lbl_stage)
	bs.lbl_timer = T.label("", T.FS_BIG_PT, T.C_TEXT); bs.lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bs.hud.add_child(bs.lbl_timer)
	bs.timer_bar = Bar.new(); bs.timer_bar.c = T.C_TIMER; bs.hud.add_child(bs.timer_bar)
	bs.lbl_timer_note = T.label("", T.FS_BODY_PT, T.C_TEXT_BAD); bs.lbl_timer_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; bs.hud.add_child(bs.lbl_timer_note)
	bs.lbl_timer_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bs.note_plate = bs._plate(bs.lbl_timer_note)
	bs.banner = T.label("", T.FS_HEAD_PT, T.C_TEXT_HI)
	bs.banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bs.banner.modulate.a = 0.0
	bs.hud.add_child(bs.banner)
	bs.banner_plate = bs._plate(bs.banner)
	bs.info_plate = bs._plate(bs.hud)
	bs.info_plate.add_theme_stylebox_override("panel", T.lesson_box())
	bs.info_box = VBoxContainer.new(); bs.info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bs.info_box.add_theme_constant_override("separation", int(T.px(2)))
	bs.hud.add_child(bs.info_box)
	bs.lbl_lesson = T.label("LESSON", T.LESSON_HEAD_PT, T.C_LESSON_HEAD, false)    # 練習の題(上のふちに載せる小さな英字・字間を広く。訳さない)
	var hf := FontVariation.new(); hf.base_font = UiTheme.font()
	hf.spacing_glyph = int(T.fs(T.LESSON_HEAD_PT) * T.LESSON_HEAD_SPACING)
	bs.lbl_lesson.add_theme_font_override("font", hf)
	bs.lbl_lesson.add_theme_stylebox_override("normal", T.lesson_head_box())
	bs.lbl_lesson.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	bs.hud.add_child(bs.lbl_lesson)
	for k in [["lbl_talk", T.FS_SMALL_PT, T.C_TEXT_WARM], ["lbl_see", T.FS_SMALL_PT, T.C_TEXT], ["lbl_unknown", T.FS_SMALL_PT, T.C_TEXT], ["lbl_ask", T.FS_SMALL_PT, T.C_TEXT_SUB]]:
		var l := T.label("", k[1], k[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bs.info_box.add_child(l)
		bs.set(k[0], l)
		if k[0] == "lbl_talk":    # 話してみようの下の 金の細い線
			bs.lesson_rule = HSeparator.new(); bs.lesson_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ln := StyleBoxLine.new(); ln.color = T.C_LESSON_LINE; ln.thickness = 1
			bs.lesson_rule.add_theme_stylebox_override("separator", ln)
			bs.lesson_rule.add_theme_constant_override("separation", int(T.px(T.LESSON_RULE_GAP_PT) * 2.0))
			bs.info_box.add_child(bs.lesson_rule)
	bs.hint_box = VBoxContainer.new(); bs.hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bs.hint_box.alignment = BoxContainer.ALIGNMENT_END
	bs.hint_box.add_theme_constant_override("separation", 0)
	bs.hud.add_child(bs.hint_box)
	bs.lbl_steps = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB)
	bs.lbl_steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bs.hint_box.add_child(bs.lbl_steps)
	bs.lbl_hint = T.label("", T.FS_CONTROL_PT, T.C_TEXT)
	bs.lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bs.hint_box.add_child(bs.lbl_hint)
	bs.lbl_keys = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB)
	bs.lbl_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; bs.lbl_keys.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bs.lbl_keys.visible = Device.pc()
	bs.hud.add_child(bs.lbl_keys)
	bs.btn_menu = T.button("メニュー", T.MENU_BTN_PT)
	bs.btn_menu.pressed.connect(func(): bs.menu_requested.emit())
	bs.add_child(bs.btn_menu)

static func _build_hand(bs: BattleScreen) -> void:
	for i in Data.HAND_SIZE:
		var b := Widgets.card_face()    # 札の顔(ごほうび・店と同じ形:scripts/battle/battle_widgets.gd)
		b.pressed.connect(bs.tap_card.bind(i))
		b.gui_input.connect(func(ev: InputEvent): _card_hold(bs, i, ev))   # 長押し(右クリック)で札の説明
		b.mouse_entered.connect(func(): bs._hover_card = i; _layout_fan(bs))      # パソコン:乗ると少し上がる
		b.mouse_exited.connect(func(): if bs._hover_card == i: bs._hover_card = -1; _layout_fan(bs))
		bs.add_child(b)
		bs.cards.append(b)
	bs.btn_decide = T.button("決定", T.DECIDE_PT, true)
	bs.btn_decide.add_theme_font_size_override("font_size", T.fs(T.FS_HEAD_PT)); bs.btn_decide.set_meta("fs_pt", T.FS_HEAD_PT)
	bs.btn_decide.pressed.connect(bs.press_decide)
	bs.add_child(bs.btn_decide)
	bs.btn_undo = T.button("←\n戻す", Vector2(T.SIDE_BTN_PT, T.SIDE_BTN_PT))   # ↶ はフォントに無く □ になっていた(作者 2026-12-15)
	bs.btn_undo.pressed.connect(bs.press_undo)
	bs.add_child(bs.btn_undo)
	bs.btn_deck = T.button("山札", Vector2(T.SIDE_BTN_PT, T.SIDE_BTN_PT))
	bs.btn_deck.toggle_mode = true
	UiSkin.apply_button(bs.btn_deck, "ui_plate", Vector2.ONE * T.px(6))   # 開いている間は「選ばれた」の絵
	bs.btn_deck.toggled.connect(func(on): bs.deck_card.visible = on; Sfx.play(bs, "page_turn" if on else "ui_back"); bs._refresh())
	bs.add_child(bs.btn_deck)
	for b in [bs.btn_undo, bs.btn_deck]:     # 48 pt の四角に 2 行(字を大きくしても入るよう、内のすき間を小さく)
		b.add_theme_font_size_override("font_size", T.fs(T.FS_SMALL_PT + 1)); b.set_meta("fs_pt", T.FS_SMALL_PT + 1)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
			sb.set_content_margin_all(T.px(1)); b.add_theme_stylebox_override(st, sb)
		b.add_theme_constant_override("line_spacing", -int(T.px(2)))

static func _build_deck(bs: BattleScreen) -> void:
	bs.deck_card = TarotCard.make(bs, "― 山札 ―", "山札")
	bs.deck_card.visible = false
	bs.add_child(bs.deck_card)

## 相棒の通信が切れた・自分の通信が切れた:大きな札「まって いる」(つなぎ直す・待つ秒)
static func _build_wait(bs: BattleScreen) -> void:
	bs.wait_window = BattleScreen.CardDialog.new("― 糸が きれた ―", "まって いる", "やめて戻る", "まつ")
	bs.wait_window.btn_back.pressed.connect(bs.press_title)
	bs.wait_window.btn_go.pressed.connect(func(): bs.wait_window.visible = false)
	bs.add_child(bs.wait_window)

static func _build_result(bs: BattleScreen) -> void:
	bs.result_window = BattleScreen.CardDialog.new("", "", "タイトルへ", "もう一度")
	bs.result_window.btn_go.pressed.connect(bs.press_again)
	bs.result_window.btn_back.pressed.connect(bs.press_title)
	bs.add_child(bs.result_window)

## 札の説明の窓(はじめての札・長押し。scripts/battle/card_window.gd)
static func _build_new(bs: BattleScreen) -> void:
	bs.card_window = BattleScreen.CardWindow.new()
	bs.card_window.changed.connect(bs._refresh)
	bs.card_window.new_card.connect(func(n: String): bs._log("あたらしい札:%s" % n))
	bs.add_child(bs.card_window)

## 手札の札を長押し(パソコンは右クリックも)→ 大きな札の窓で説明。いつでも見られる(はじめての札の窓と同じ窓)
static func _card_hold(bs: BattleScreen, i: int, ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed: show_card_detail(bs, i); return
		if ev.button_index != MOUSE_BUTTON_LEFT: return
		bs._hold_n += 1
		if not ev.pressed: return
		var n := bs._hold_n
		bs._hold_from = ev.position; bs._long_fired = false
		await bs.get_tree().create_timer(T.CARD_HOLD_SEC).timeout
		if is_instance_valid(bs) and n == bs._hold_n:
			bs._hold_n += 1; bs._long_fired = true
			show_card_detail(bs, i)
	elif ev is InputEventMouseMotion and bs._hold_from.distance_to(ev.position) > T.px(T.CARD_HOLD_SLIP_PT):
		bs._hold_n += 1

static func show_card_detail(bs: BattleScreen, i: int) -> void:
	if bs.state.is_empty(): return
	var hand: Array = bs._me()["hand"]
	if i < hand.size(): bs.card_window.show_detail(hand[i])

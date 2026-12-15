# 戦いの画面:置き方(画面の大きさが変わるたび)と部品を作る。bs = 戦いの画面(BattleScreen)。色・大きさは T(battle_theme.gd)の名前だけ
extends RefCounted

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const Widgets := preload("res://scripts/battle/battle_widgets.gd")
const Face := Widgets.Face
const Bar := Widgets.Bar
const Lanterns := Widgets.Lanterns
const CardTop := Widgets.CardTop
const TarotCard := Widgets.TarotCard

# ---- 置き方(画面の大きさが変わるたび) ----
static func _layout(bs: BattleScreen) -> void:
	var W := bs.get_viewport_rect().size.x
	var H := bs.get_viewport_rect().size.y
	bs.size = Vector2(W, H)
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
	var face := T.px(T.FACE_PT)
	bs.me_face.position = Vector2(side_px, top); bs.me_face.size = Vector2(face, face)
	var x0 := side_px + face + T.px(6)
	bs.lbl_me.position = Vector2(x0, top - T.px(3)); bs.lbl_me.size = Vector2(T.px(170), T.fs(T.FS_BODY_PT) * 1.3)
	var hb := Vector2(T.px(T.HP_BAR_PT.x), T.px(T.HP_BAR_PT.y))
	var hy := bs.lbl_me.position.y + bs.lbl_me.size.y
	bs.me_hp.position = Vector2(x0, hy + T.px(2)); bs.me_hp.size = hb
	bs.lbl_me_hp.size = Vector2(T.px(60), T.fs(T.FS_SMALL_PT) * 1.4)
	bs.lbl_me_hp.position = Vector2(x0 + hb.x + T.px(4), bs.me_hp.position.y + hb.y * 0.5 - bs.lbl_me_hp.size.y * 0.5 + T.px(4))
	var ly := bs.me_hp.position.y + hb.y + T.px(6)
	bs.lanterns.position = Vector2(x0, ly); bs.lanterns.size = Vector2(T.px(T.LANTERN_PT) * 3 + T.px(8), T.px(T.LANTERN_PT))
	bs.lbl_energy.position = Vector2(bs.lanterns.position.x + bs.lanterns.size.x + T.px(4), ly - T.fs(T.FS_SMALL_PT) * 0.3)
	bs.lbl_energy.size = Vector2(T.px(60), T.fs(T.FS_SMALL_PT) * 1.4)
	bs.lbl_block.position = Vector2(bs.lbl_energy.position.x + T.px(48), bs.lbl_energy.position.y); bs.lbl_block.size = Vector2(T.px(80), bs.lbl_energy.size.y)
	# 右上:メニュー(すみ)・その左に相棒
	var ms := Vector2(T.px(T.MENU_BTN_PT.x), T.px(T.MENU_BTN_PT.y)).max(bs.btn_menu.get_combined_minimum_size())
	bs.btn_menu.size = ms; bs.btn_menu.position = Vector2(R - ms.x, top)
	var mf := T.px(T.FACE_MATE_PT)
	bs.mate_face.size = Vector2(mf, mf); bs.mate_face.position = Vector2(bs.btn_menu.position.x - gap - mf, top)
	var mr := bs.mate_face.position.x - T.px(6)
	bs.lbl_partner.size = Vector2(T.px(96), T.fs(T.FS_BODY_PT) * 1.3); bs.lbl_partner.position = Vector2(mr - bs.lbl_partner.size.x, top - T.px(3))
	var mb := Vector2(hb.x * 0.7, hb.y)
	bs.mate_hp.size = mb; bs.mate_hp.position = Vector2(mr - mb.x, bs.lbl_partner.position.y + bs.lbl_partner.size.y + T.px(2))
	bs.lbl_mate_hp.size = Vector2(T.px(40), T.fs(T.FS_SMALL_PT) * 1.4)
	bs.lbl_mate_hp.position = Vector2(bs.mate_hp.position.x - T.px(4) - bs.lbl_mate_hp.size.x, bs.mate_hp.position.y - bs.lbl_mate_hp.size.y * 0.4)
	bs.lbl_mate_state.size = Vector2(T.px(110), T.fs(T.FS_SMALL_PT) * 1.4)
	bs.lbl_mate_state.position = Vector2(mr - bs.lbl_mate_state.size.x, bs.mate_hp.position.y + mb.y + T.px(2))
	# まん中の上:残り秒(数+ろうそくの棒)・その下に知らせ
	var tw := T.px(T.TIMER_BAR_PT.x)
	bs.lbl_stage.size = Vector2(tw, T.fs(T.FS_SMALL_PT) * 1.3); bs.lbl_stage.position = Vector2(W * 0.5 - tw * 0.5, top - T.px(2))
	bs.lbl_timer.size = Vector2(tw, T.fs(T.FS_BIG_PT) * 1.15); bs.lbl_timer.position = Vector2(W * 0.5 - tw * 0.5, bs.lbl_stage.position.y + bs.lbl_stage.size.y - T.px(4))
	bs.lbl_timer.pivot_offset = bs.lbl_timer.size * 0.5
	bs.timer_bar.size = Vector2(tw, T.px(T.TIMER_BAR_PT.y)); bs.timer_bar.position = Vector2(W * 0.5 - tw * 0.5, bs.lbl_timer.position.y + bs.lbl_timer.size.y)
	# 残り秒の知らせ・「ターン n」は残り秒の左(盤の上に字を置かない。同じ所に 1 つずつ)
	var nl := bs.lbl_me.position.x + T.px(150)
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
	var blocks := [_ink_rect([bs.me_face, bs.lbl_me, bs.me_hp, bs.lbl_me_hp, bs.lanterns, bs.lbl_energy, bs.lbl_block]).grow(hg),
		_ink_rect([bs.btn_menu, bs.mate_face, bs.lbl_partner, bs.mate_hp, bs.lbl_mate_hp, bs.lbl_mate_state]).grow(hg)]
	bs.board.frame(board_area, Vector2(W, H), -1.0, T.px(T.BOARD_HEAD_TOP_PT), blocks)
	bs.set_meta("board_area", board_area)
	# 左(自分の下・盤の左):見える物・相棒に聞く物・話してみよう(練習のステージ)
	var br := bs.board.board_rect(Vector2(W, H))
	bs.info_box.position = Vector2(side_px, bs.lanterns.position.y + bs.lanterns.size.y + T.px(8))
	bs.info_box.size = Vector2(maxf(col - gap, br.position.x - gap - side_px), 0)
	bs._place_info()
	# 扇の左(左下のボタンの上):いまやること
	var hint_w := bs.cards[0].position.x - gap - side_px if bs.cards.size() > 0 else T.px(200)
	bs.hint_box.size = Vector2(hint_w, 0); bs.hint_box.set_meta("bottom", bs.btn_undo.position.y - gap)
	bs._place_hint()
	bs.floats.position = Vector2.ZERO; bs.floats.size = Vector2(W, H)
	bs.hit_edge.position = Vector2.ZERO; bs.hit_edge.size = Vector2(W, H)
	# 窓(大きな札)と、そのボタン(左下・右下)
	var rb := Vector2(T.px(T.WINDOW_BTN_PT.x), T.px(T.WINDOW_BTN_PT.y))
	for L in [bs.result_layer, bs.wait_layer]:
		L.position = Vector2.ZERO; L.size = Vector2(W, H)
	var ch := minf(T.px(T.BIG_CARD_PT.y), bottom - rb.y - gap - T.px(16))
	var cw := minf(T.px(T.BIG_CARD_PT.x), W * 0.4)
	bs.new_layer.position = Vector2.ZERO; bs.new_layer.size = Vector2(W, H)
	for c in [bs.result_card, bs.wait_card, bs.deck_card, bs.new_card]:
		c.size = Vector2(cw, ch); c.position = Vector2(W * 0.5 - cw * 0.5, T.px(12)); c.pivot_offset = c.size * 0.5
	bs.deck_card.position.x = side_px
	bs.deck_card.size.y = minf(ch, bs.btn_deck.position.y - gap - T.px(12))
	bs.btn_title.size = rb; bs.btn_title.position = Vector2(side_px, bottom - rb.y)
	bs.btn_again.size = rb; bs.btn_again.position = Vector2(R - rb.x, bottom - rb.y)
	bs.btn_new_ok.size = rb; bs.btn_new_ok.position = bs.btn_again.position
	bs.btn_wait_leave.size = rb; bs.btn_wait_leave.position = bs.btn_title.position
	bs.btn_wait_ok.size = rb; bs.btn_wait_ok.position = bs.btn_again.position
	# パソコン:キーの案内は右下(決定の上)に小さく
	# (盤は決定の列をよけているので、決定の上の列に 1 行 1 つずつ・下ぞろえ)
	var kh := T.fs(T.FS_SMALL_PT) * 1.35 * 6.0
	bs.lbl_keys.set_meta("right", R)
	bs.lbl_keys.size = Vector2(maxf(dsz.x, T.px(T.KEY_HINT_W_PT)), kh)
	bs.lbl_keys.position.y = bs.btn_decide.position.y - T.px(T.KEY_HINT_GAP_PT) - kh
	bs._place_keys()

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
	return bs.size.y - T.bottom_px() - T.px(T.CARD_ARC_PT) * mid0 - T.px(T.CARD_PT.x) * 0.5 * sin(deg_to_rad(T.CARD_TILT_DEG * mid0))

## 扇:5 枚を下のまん中に。1 枚 CARD_TILT_DEG ずつ傾け、外ほど少し下げる。選んだ札は上げる。マスを選ぶあいだは全体を下げてうすく
static func _layout_fan(bs: BattleScreen) -> void:
	if bs.cards.is_empty(): return
	var W := bs.size.x
	var bottom := bs.size.y - T.bottom_px()
	var csz := Vector2(T.px(T.CARD_PT.x), T.px(T.CARD_PT.y))
	var gap := T.px(T.CARD_GAP_PT)
	var n := 0
	for c in bs.cards: if c.visible: n += 1
	n = maxi(n, 1)
	var w := csz.x * n + gap * (n - 1)
	var x := W * 0.5 - w * 0.5
	bottom = _fan_bottom(bs)
	var order := bs._order()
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
		b.position = Vector2(x + k * (csz.x + gap), bottom - csz.y + T.px(T.CARD_ARC_PT) * absf(off) - lift + T.px(T.FAN_PICK_DROP_PT) * bs._fan_k)
		k += 1

# ---- 部品を作る ----
static func _build_hud(bs: BattleScreen) -> void:
	bs.hud = Control.new(); bs.hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bs.add_child(bs.hud)
	bs.me_face = Face.new(); bs.me_face.c = T.C_HP_ME; bs.hud.add_child(bs.me_face)
	bs.lbl_me = T.label("", T.FS_BODY_PT, T.C_TEXT); bs.hud.add_child(bs.lbl_me)
	bs.me_hp = Bar.new(); bs.me_hp.c = T.C_HP_ME; bs.hud.add_child(bs.me_hp)
	bs.lbl_me_hp = T.label("", T.FS_SMALL_PT, T.C_TEXT); bs.hud.add_child(bs.lbl_me_hp)
	bs.lanterns = Lanterns.new(); bs.hud.add_child(bs.lanterns)
	bs.lbl_energy = T.label("", T.FS_SMALL_PT, T.C_TEXT_WARM); bs.hud.add_child(bs.lbl_energy)
	bs.lbl_block = T.label("", T.FS_SMALL_PT, T.C_TEXT_GOOD); bs.hud.add_child(bs.lbl_block)
	bs.mate_face = Face.new(); bs.mate_face.c = T.C_HP_MATE; bs.hud.add_child(bs.mate_face)
	bs.lbl_partner = T.label("", T.FS_BODY_PT, T.C_TEXT); bs.lbl_partner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; bs.hud.add_child(bs.lbl_partner)
	bs.lbl_partner.clip_text = true; bs.lbl_partner.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bs.mate_hp = Bar.new(); bs.mate_hp.c = T.C_HP_MATE; bs.hud.add_child(bs.mate_hp)
	bs.lbl_mate_hp = T.label("", T.FS_SMALL_PT, T.C_TEXT); bs.lbl_mate_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; bs.hud.add_child(bs.lbl_mate_hp)
	bs.lbl_mate_state = T.label("", T.FS_SMALL_PT, T.C_TEXT_GOOD); bs.lbl_mate_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; bs.hud.add_child(bs.lbl_mate_state)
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
	bs.info_box = VBoxContainer.new(); bs.info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bs.info_box.add_theme_constant_override("separation", int(T.px(2)))
	bs.hud.add_child(bs.info_box)
	for k in [["lbl_talk", T.FS_SMALL_PT, T.C_TEXT_WARM], ["lbl_see", T.FS_SMALL_PT, T.C_TEXT], ["lbl_unknown", T.FS_SMALL_PT, T.C_TEXT], ["lbl_ask", T.FS_SMALL_PT, T.C_TEXT_SUB]]:
		var l := T.label("", k[1], k[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bs.info_box.add_child(l)
		bs.set(k[0], l)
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
		var b := T.button("", T.CARD_PT)
		b.clip_contents = true
		UiSkin.apply_button(b, "ui_card", Vector2.ONE * T.px(3))    # 手札の台(HAKO の絵)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
			sb.set_content_margin_all(T.px(3)); b.add_theme_stylebox_override(st, sb)
		# 札の中:絵は札の上までいっぱい(力の丸は絵の左上に重ねる)・下に効きめの字(縫い目の内)
		var inset := T.px(3)
		var art := TextureRect.new(); art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.offset_left = inset; art.offset_top = inset; art.offset_right = -inset; art.offset_bottom = -T.px(T.CARD_DESC_BAND_PT)
		b.add_child(art)
		var name_l := T.label("", T.FS_CARD_NAME_PT, T.C_TEXT, false)     # 絵の無い札だけ名前の字
		name_l.set_meta("fs_max_pt", T.FS_CARD_NAME_MAX_PT); name_l.add_theme_font_size_override("font_size", T.fs_cap(T.FS_CARD_NAME_PT, T.FS_CARD_NAME_MAX_PT))
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_l.set_anchors_preset(Control.PRESET_FULL_RECT)
		name_l.offset_left = inset; name_l.offset_top = inset; name_l.offset_right = -inset; name_l.offset_bottom = -T.px(T.CARD_DESC_BAND_PT)
		b.add_child(name_l)
		var desc := T.label("", T.FS_CARD_DESC_PT, T.C_TEXT_SUB, false)
		desc.set_meta("fs_max_pt", T.FS_CARD_DESC_PT); desc.add_theme_font_size_override("font_size", T.fs_cap(T.FS_CARD_DESC_PT, T.FS_CARD_DESC_PT))   # 字の大きさ「大」でも大きくしない(縫い目に重ねない)
		desc.add_theme_font_override("font", UiTheme.font_head())    # 太字(作者「もう少し太字」)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.clip_text = true
		desc.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		desc.offset_left = T.px(T.CARD_NAME_LEFT_PT); desc.offset_right = -T.px(T.CARD_STITCH_SIDE_PT)   # 左はマークをよける
		desc.offset_bottom = -T.px(T.CARD_STITCH_BOTTOM_PT); desc.offset_top = -T.px(T.CARD_DESC_BAND_PT)
		b.add_child(desc)
		var top := CardTop.new(); top.band = false; top.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 力の丸(と選んだ順)だけ
		top.set_anchors_preset(Control.PRESET_TOP_WIDE)
		top.offset_left = inset; top.offset_right = -inset; top.offset_top = inset; top.offset_bottom = inset + T.px(T.CARD_COST_PT)
		b.add_child(top)
		var badge := Widgets.EffectBadge.new(); badge.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 効きめのマークと数字(札の左下・左に少しはみ出す)
		badge.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		var bsz := T.px(T.CARD_BADGE_PT)
		badge.offset_left = -T.px(T.CARD_BADGE_OUT_PT); badge.offset_right = badge.offset_left + bsz + T.px(T.CARD_BADGE_NUM_W_PT)
		badge.offset_bottom = -T.px(T.CARD_DESC_BAND_PT) + T.px(T.CARD_BADGE_OVER_PT); badge.offset_top = badge.offset_bottom - bsz
		b.add_child(badge)
		b.set_meta("art", art); b.set_meta("name", name_l); b.set_meta("desc", desc); b.set_meta("top", top); b.set_meta("badge", badge)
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
	bs.wait_layer = Control.new(); bs.wait_layer.visible = false
	bs.add_child(bs.wait_layer)
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	bs.wait_layer.add_child(dim)
	bs.wait_card = TarotCard.make(bs, "― 糸が きれた ―", "まって いる")
	bs.wait_layer.add_child(bs.wait_card)
	bs.btn_wait_leave = T.button("やめて戻る", T.WINDOW_BTN_PT)
	bs.btn_wait_leave.pressed.connect(bs.press_title)
	bs.btn_wait_ok = T.button("まつ", T.WINDOW_BTN_PT, true)
	bs.btn_wait_ok.pressed.connect(func(): bs.wait_layer.visible = false)
	bs.wait_layer.add_child(bs.btn_wait_leave); bs.wait_layer.add_child(bs.btn_wait_ok)

static func _build_result(bs: BattleScreen) -> void:
	bs.result_layer = Control.new(); bs.result_layer.visible = false
	bs.add_child(bs.result_layer)
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	bs.result_layer.add_child(dim)
	bs.result_card = TarotCard.make(bs, "", "")
	bs.result_layer.add_child(bs.result_card)
	bs.lbl_result = bs.result_card.band
	bs.lbl_result_sub = bs.result_card.body
	bs.btn_again = T.button("もう一度", T.WINDOW_BTN_PT, true)
	bs.btn_again.pressed.connect(bs.press_again)
	bs.btn_title = T.button("タイトルへ", T.WINDOW_BTN_PT)
	bs.btn_title.pressed.connect(bs.press_title)
	bs.result_layer.add_child(bs.btn_again); bs.result_layer.add_child(bs.btn_title)

## はじめて手札に出た札の説明(大きな札の窓。見たら次からは出ない:scripts/ui/card_book.gd)
static func _build_new(bs: BattleScreen) -> void:
	bs.new_layer = Control.new(); bs.new_layer.visible = false
	bs.add_child(bs.new_layer)
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	bs.new_layer.add_child(dim)
	bs.new_card = TarotCard.make(bs, "― あたらしい札 ―", "")
	bs.new_layer.add_child(bs.new_card)
	bs.btn_new_ok = T.button("わかった", T.WINDOW_BTN_PT, true)
	bs.btn_new_ok.pressed.connect(bs.press_new_ok)
	bs.new_layer.add_child(bs.btn_new_ok)

static func _check_new_cards(bs: BattleScreen) -> void:
	if bs.state.is_empty() or bs.state.get("result", "") != "": return
	for c in bs._me()["hand"]:
		var cd := Data.card(c)
		if cd.is_empty(): continue
		var base: String = cd["base"]
		if not CardBook.seen(base) and not bs._new_queue.has(base) and not (bs.new_layer.visible and bs.new_card.get_meta("base", "") == base):
			bs._new_queue.append(base)
	if not bs.new_layer.visible and not bs._new_queue.is_empty(): _show_new(bs)

static func _show_new(bs: BattleScreen) -> void:
	var base: String = bs._new_queue.pop_front()
	var cd := Data.card(base)
	bs.new_card.set_meta("base", base)
	bs.new_card.top.text = bs.tr("― あたらしい札 ―")
	bs.new_card.band.text = bs.tr(cd["name"])
	bs.new_card.body.text = bs.tr("種類:%s") % CardText.kind_name(cd) + "\n" + CardText.long(cd)
	bs.new_layer.visible = true
	bs.new_shown.append(base)
	Sfx.play(bs, "page_turn")
	bs._log("あたらしい札:%s" % cd["name"])
	bs._refresh()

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
	if bs.state.is_empty() or bs.new_layer.visible: return
	var hand: Array = bs._me()["hand"]
	if i >= hand.size(): return
	var cd := Data.card(hand[i])
	if cd.is_empty(): return
	bs.new_card.set_meta("base", cd["base"])
	bs.new_card.top.text = bs.tr("― 札の説明 ―")
	bs.new_card.band.text = bs.tr(cd["name"])
	bs.new_card.body.text = bs.tr("種類:%s") % CardText.kind_name(cd) + "\n" + CardText.long(cd)
	bs.new_layer.visible = true
	Sfx.play(bs, "page_turn")
	bs._refresh()

static func press_new_ok(bs: BattleScreen) -> void:
	if not bs.new_layer.visible: return
	CardBook.mark(str(bs.new_card.get_meta("base", "")))
	bs.new_layer.visible = false
	Sfx.play(bs, "ui_tap")
	if not bs._new_queue.is_empty(): _show_new(bs)
	else: bs._refresh()

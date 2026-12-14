extends Control
class_name BattleScreen
## 戦いの画面 — 案 2「タロットの扇」(docs/設計図/画面とボタン.md)。サーバーが正:選んだカードを送り、届いた {state, events} を見せるだけ。
##  まん中:3D の盤(横いっぱい。マスをタップしてねらう)/下のまん中:手札の扇/右下のはし:決定(決めたあとは「取り消す」)/
##  左下:↶ 戻す・山札/上:左に自分(顔・HP・力のランタン)とその下に「見える物・相棒に聞く物」、まん中にステージと残り秒、右に相棒とメニュー。
##  見える情報は 2 人で分ける(rules/seat_view.gd。サーバーが席ごとに送る):ともし守り = 予告のマス/針子 = 次のダメージ・ねらう人・ほつれ。
##  見えない所は「?」。相棒の札は見えない(「選んでいる…」「✓ 決めた」だけ)。
##  盤の上(世界の UI):敵の頭の上に HP と次のダメージ(とねらう人・ほつれ)、予告のマスに敵の種類ごとの形の印、
##  自分の立つマスが予告なら受けるダメージの数。窓(勝ち負け・つながらない・山札)は大きなタロットの札。
## net は net/net_client.gd(本番)か scripts/battle/local_net.gd(通信なしの試し)。どちらも poll()・send_plays()・send_preview()・seat を持つ。
## 色・大きさ・置き方の数字は scripts/ui/battle_theme.gd(T)。盤の 3D は board_view.gd(公開の関数だけ使う)。

signal finished(action: String)     # "title"(タイトルへ)/"room"(相棒が出た・部屋が閉じた → 部屋の画面。わけは leave_note)
signal rematch(net, seat: int, msg: Dictionary)   # 2 人とも「次へ」/「もう一度」→ 同じ部屋の次の "run"(ごほうび・地図)
signal menu_requested

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const Setup := preload("res://rules/battle_setup.gd")
const NetData := preload("res://net/net_data.gd")
const EnemyAI := preload("res://rules/enemy_ai.gd")
const AutoPlayer := preload("res://scripts/battle/auto_player.gd")
const PIXEL_SHADER := preload("res://shaders/battle_pixel.gdshader")
const BC := preload("res://scripts/battle/board_config.gd")

const DIR_NAME := {Vector2i.UP: "上", Vector2i.DOWN: "下", Vector2i.LEFT: "左", Vector2i.RIGHT: "右"}
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var net
var seat := 0
var state := {}            # 見せている状態(できごとの途中は少しずつ書きかえる)
var turn := 1
var turn_seconds := float(Data.TURN_SECONDS)   # この部屋の 1 ターンの秒(部屋を作った人が決める)
var seconds_left := float(Data.TURN_SECONDS)
var decided := [false, false]
var busy := false          # できごとを見せている間
var plays := []            # 選んだカード [{card, dir?, target?, idx}](idx = 手札の何枚目)
var pending := {}          # 向き・ねらいを待っているカード {card, idx, need: "dir"/"target"/"shift_dir", target?}
var partner_n := 0         # 相棒が選んでいる枚数(札は見えない)
var auto := false          # 自動の手(試し)
var auto_lose := false     # 自動の手を「わざと負ける」に(--lose)
var auto_input := ""       # 自動の手の入れ方(--auto-input):"" = 関数を呼ぶ・"touch" = 画面にタッチを送る・"keys" = キーボードを送る(クロスプレイの試し)
var auto_inputs := 0       # 送った入力の数・効かなくて関数で代わりにした数(試しが見る)
var auto_fallbacks := 0
var leave_note := ""       # 部屋の画面に出す知らせ(相棒が出た など)
var again_sent := false
var _rematch_msg := {}
var auto_delay := 0.25
var log_lines: Array[String] = []
var result_action := ""    # 試し用:勝ち負けの画面が出たら "win"/"lose"
var _queue := []           # 見せている間に届いたメッセージ
var _auto_busy := false
var _closed_why := ""
var _warned := -1          # 残り秒の知らせを出した秒(10・5)
var _ticked := -1          # 残り秒の時計の音(tick)を鳴らした秒
var _timeout_note := 0.0   # 「時間切れ」を出している残り秒
var _hit_times: Array[float] = []   # 画面のふちを出した時刻(1 秒 2 回まで)
var _fan_k := 0.0          # 扇の下げ具合(0 = ふつう・1 = マスを選ぶあいだ)
var _text_scale := -1.0
var _strong_marks := false
var cursor := Vector2i(-1, -1)   # パソコン:キー(矢印・WASD)かマウスで選んでいるマス(Enter/Space・クリックで決める)
var _hover_card := -1            # パソコン:マウスが乗っている札
var lbl_keys: Label              # パソコン:画面のすみのキーの案内(タッチの端末では出さない)

# 部品
var board: BoardView
var view: TextureRect
var hud: Control
var me_face: Face; var lbl_me: Label; var me_hp: Bar; var lbl_me_hp: Label; var lanterns: Lanterns; var lbl_energy: Label; var lbl_block: Label
var mate_face: Face; var lbl_partner: Label; var mate_hp: Bar; var lbl_mate_hp: Label; var lbl_mate_state: Label
var lbl_timer: Label; var timer_bar: Bar; var lbl_timer_note: Label; var lbl_stage: Label
var info_box: VBoxContainer; var lbl_talk: Label; var lbl_see: Label; var lbl_unknown: Label; var lbl_ask: Label; var info_plate: Panel
var banner: Label
var timer_plate: Panel; var banner_plate: Panel; var note_plate: Panel   # 上の字の下地(奥の列の敵の頭が字にかかっても読める)
var lbl_hint: Label; var lbl_steps: Label; var hint_box: VBoxContainer
var world: WorldUi
var cards: Array[Button] = []
var btn_decide: Button; var btn_undo: Button; var btn_deck: Button; var btn_menu: Button
var deck_card: TarotCard
var floats: Control
var hit_edge: HitEdge
var result_layer: Control; var result_card: TarotCard; var lbl_result: Label; var lbl_result_sub: Label
var btn_again: Button; var btn_title: Button
var wait_layer: Control; var wait_card: TarotCard; var btn_wait_leave: Button; var btn_wait_ok: Button
var _wait_until := -1.0
var new_layer: Control; var new_card: TarotCard; var btn_new_ok: Button   # はじめて手札に出た札の説明の窓
var _new_queue: Array = []
var new_shown: Array = []   # 試し用:出した説明の窓(札の名前)

func _ready() -> void:
	_use_text_size()
	board = BoardView.new()
	add_child(board)
	view = TextureRect.new()
	view.texture = board.get_texture()
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new(); mat.shader = PIXEL_SHADER
	mat.set_shader_parameter("sky_top", T.C_SKY_TOP); mat.set_shader_parameter("sky_mid", T.C_SKY_MID)
	mat.set_shader_parameter("sky_low", T.C_SKY_LOW); mat.set_shader_parameter("levels", BC.COLOR_LEVELS)
	mat.set_shader_parameter("dither", BC.DITHER); mat.set_shader_parameter("saturation", BC.SATURATION)
	mat.set_shader_parameter("vignette", BC.VIGNETTE)
	view.material = mat
	board.set_post(mat)      # 演出(色がもどる・ゆれ)は盤が仕上げに入れる
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_on_view_input)
	add_child(view)
	world = WorldUi.new(); world.screen = self; world.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(world)
	_build_hud()
	_build_hand()
	floats = Control.new(); floats.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(floats)
	hit_edge = HitEdge.new(); hit_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(hit_edge)
	_build_deck()
	_build_wait()
	_build_result()
	_build_new()
	get_viewport().size_changed.connect(_layout)
	_layout()

## 戦いを始める。msg = サーバーの "start" か "state"
func start(n, my_seat: int, msg: Dictionary) -> void:
	net = n; seat = my_seat
	_queue = msg.get("_queue", [])
	_apply_state_msg(msg)
	board.intro()            # マスが下から上がる・人形が立つ
	_log("戦いが始まった。あなたは %s" % _doll_name(seat))
	_show_banner(tr("ターン %d") % turn)

static func reduce_motion() -> bool:
	return bool(Gfx.settings.get("reduce_motion", false))

func _use_text_size() -> void:
	T.use_text_size(str(Gfx.settings.get("text_size", "small")))
	_text_scale = T.font_scale

# ---- 置き方(画面の大きさが変わるたび) ----
func _layout() -> void:
	var W := get_viewport_rect().size.x
	var H := get_viewport_rect().size.y
	size = Vector2(W, H)
	var side_px := T.side_px()
	var bottom := H - T.bottom_px()
	var gap := T.px(T.TAP_GAP_PT)
	var R := W - side_px
	view.position = Vector2.ZERO; view.size = Vector2(W, H)
	board.fit(W / H)
	hud.position = Vector2.ZERO; hud.size = Vector2(W, H)
	world.position = Vector2.ZERO; world.size = Vector2(W, H)
	# 上:左に自分・まん中に残り秒・右に相棒とメニュー
	var top := T.px(T.HUD_TOP_PT)
	var face := T.px(T.FACE_PT)
	me_face.position = Vector2(side_px, top); me_face.size = Vector2(face, face)
	var x0 := side_px + face + T.px(6)
	lbl_me.position = Vector2(x0, top - T.px(3)); lbl_me.size = Vector2(T.px(170), T.fs(T.FS_BODY_PT) * 1.3)
	var hb := Vector2(T.px(T.HP_BAR_PT.x), T.px(T.HP_BAR_PT.y))
	var hy := lbl_me.position.y + lbl_me.size.y
	me_hp.position = Vector2(x0, hy + T.px(2)); me_hp.size = hb
	lbl_me_hp.size = Vector2(T.px(60), T.fs(T.FS_SMALL_PT) * 1.4)
	lbl_me_hp.position = Vector2(x0 + hb.x + T.px(4), me_hp.position.y + hb.y * 0.5 - lbl_me_hp.size.y * 0.5 + T.px(4))
	var ly := me_hp.position.y + hb.y + T.px(6)
	lanterns.position = Vector2(x0, ly); lanterns.size = Vector2(T.px(T.LANTERN_PT) * 3 + T.px(8), T.px(T.LANTERN_PT))
	lbl_energy.position = Vector2(lanterns.position.x + lanterns.size.x + T.px(4), ly - T.fs(T.FS_SMALL_PT) * 0.3)
	lbl_energy.size = Vector2(T.px(60), T.fs(T.FS_SMALL_PT) * 1.4)
	lbl_block.position = Vector2(lbl_energy.position.x + T.px(48), lbl_energy.position.y); lbl_block.size = Vector2(T.px(80), lbl_energy.size.y)
	# 右上:メニュー(すみ)・その左に相棒
	var ms := Vector2(T.px(T.MENU_BTN_PT.x), T.px(T.MENU_BTN_PT.y)).max(btn_menu.get_combined_minimum_size())
	btn_menu.size = ms; btn_menu.position = Vector2(R - ms.x, top)
	var mf := T.px(T.FACE_MATE_PT)
	mate_face.size = Vector2(mf, mf); mate_face.position = Vector2(btn_menu.position.x - gap - mf, top)
	var mr := mate_face.position.x - T.px(6)
	lbl_partner.size = Vector2(T.px(96), T.fs(T.FS_BODY_PT) * 1.3); lbl_partner.position = Vector2(mr - lbl_partner.size.x, top - T.px(3))
	var mb := Vector2(hb.x * 0.7, hb.y)
	mate_hp.size = mb; mate_hp.position = Vector2(mr - mb.x, lbl_partner.position.y + lbl_partner.size.y + T.px(2))
	lbl_mate_hp.size = Vector2(T.px(40), T.fs(T.FS_SMALL_PT) * 1.4)
	lbl_mate_hp.position = Vector2(mate_hp.position.x - T.px(4) - lbl_mate_hp.size.x, mate_hp.position.y - lbl_mate_hp.size.y * 0.4)
	lbl_mate_state.size = Vector2(T.px(110), T.fs(T.FS_SMALL_PT) * 1.4)
	lbl_mate_state.position = Vector2(mr - lbl_mate_state.size.x, mate_hp.position.y + mb.y + T.px(2))
	# まん中の上:残り秒(数+ろうそくの棒)・その下に知らせ
	var tw := T.px(T.TIMER_BAR_PT.x)
	lbl_stage.size = Vector2(tw, T.fs(T.FS_SMALL_PT) * 1.3); lbl_stage.position = Vector2(W * 0.5 - tw * 0.5, top - T.px(2))
	lbl_timer.size = Vector2(tw, T.fs(T.FS_BIG_PT) * 1.15); lbl_timer.position = Vector2(W * 0.5 - tw * 0.5, lbl_stage.position.y + lbl_stage.size.y - T.px(4))
	lbl_timer.pivot_offset = lbl_timer.size * 0.5
	timer_bar.size = Vector2(tw, T.px(T.TIMER_BAR_PT.y)); timer_bar.position = Vector2(W * 0.5 - tw * 0.5, lbl_timer.position.y + lbl_timer.size.y)
	# 残り秒の知らせ・「ターン n」は残り秒の左(盤の上に字を置かない。同じ所に 1 つずつ)
	var nl := lbl_me.position.x + T.px(150)
	lbl_timer_note.size = Vector2(lbl_timer.position.x - T.px(8) - nl, T.fs(T.FS_BODY_PT) * 2.6)
	lbl_timer_note.position = Vector2(nl, top)
	banner.size = lbl_timer_note.size; banner.position = lbl_timer_note.position
	var pad := T.px(T.TOP_PLATE_PAD_PT)
	timer_plate.position = lbl_stage.position - Vector2(pad, 0)
	timer_plate.size = Vector2(tw + pad * 2.0, timer_bar.position.y + timer_bar.size.y + pad - lbl_stage.position.y)
	_hug_plate(banner, banner_plate); _hug_plate(lbl_timer_note, note_plate)
	# 右下のはし:決定
	var dsz := Vector2(T.px(T.DECIDE_PT.x), T.px(T.DECIDE_PT.y)).max(btn_decide.get_combined_minimum_size())
	btn_decide.size = dsz; btn_decide.position = Vector2(R - dsz.x, bottom - dsz.y)
	# 左下:↶ 戻す・山札
	var s := T.px(T.SIDE_BTN_PT)
	var ss := Vector2(s, s).max(btn_undo.get_combined_minimum_size()).max(btn_deck.get_combined_minimum_size())
	btn_undo.size = ss; btn_undo.position = Vector2(side_px, bottom - ss.y)
	btn_deck.size = ss; btn_deck.position = Vector2(side_px + ss.x + gap, bottom - ss.y)
	# 下のまん中:扇
	_layout_fan()
	# 盤:まん中・横いっぱい。手前のふちは「マスを選ぶあいだ(扇を下げた)」の扇の上より 8 pt 上
	var fan_top := _fan_bottom() - T.px(T.CARD_PT.y) + T.px(T.FAN_PICK_DROP_PT)
	# 横は左下のボタン(↶・山札)と右下の決定の列をよける(16:9・16:10 のパソコンでは盤が横で決まり、手前のすみのマスが決定に重なるため)
	var col := maxf(btn_deck.position.x + ss.x - side_px, dsz.x) + gap
	var board_area := Rect2(side_px + col, T.px(T.BOARD_TOP_PT), R - side_px - col * 2.0, fan_top - T.px(T.BOARD_FAN_GAP_PT) - T.px(T.BOARD_TOP_PT))
	board.frame(board_area, Vector2(W, H))
	set_meta("board_area", board_area)
	# 左(自分の下・盤の左):見える物・相棒に聞く物・話してみよう(練習のステージ)
	var br := board.board_rect(Vector2(W, H))
	info_box.position = Vector2(side_px, lanterns.position.y + lanterns.size.y + T.px(8))
	info_box.size = Vector2(maxf(col - gap, br.position.x - gap - side_px), 0)
	_place_info()
	# 扇の左(左下のボタンの上):いまやること
	var hint_w := cards[0].position.x - gap - side_px if cards.size() > 0 else T.px(200)
	hint_box.size = Vector2(hint_w, 0); hint_box.set_meta("bottom", btn_undo.position.y - gap)
	_place_hint()
	floats.position = Vector2.ZERO; floats.size = Vector2(W, H)
	hit_edge.position = Vector2.ZERO; hit_edge.size = Vector2(W, H)
	# 窓(大きな札)と、そのボタン(左下・右下)
	var rb := Vector2(T.px(140), T.px(T.TAP_PT))
	for L in [result_layer, wait_layer]:
		L.position = Vector2.ZERO; L.size = Vector2(W, H)
	var ch := minf(T.px(T.BIG_CARD_PT.y), bottom - rb.y - gap - T.px(16))
	var cw := minf(T.px(T.BIG_CARD_PT.x), W * 0.4)
	new_layer.position = Vector2.ZERO; new_layer.size = Vector2(W, H)
	for c in [result_card, wait_card, deck_card, new_card]:
		c.size = Vector2(cw, ch); c.position = Vector2(W * 0.5 - cw * 0.5, T.px(12)); c.pivot_offset = c.size * 0.5
	deck_card.position.x = side_px
	deck_card.size.y = minf(ch, btn_deck.position.y - gap - T.px(12))
	btn_title.size = rb; btn_title.position = Vector2(side_px, bottom - rb.y)
	btn_again.size = rb; btn_again.position = Vector2(R - rb.x, bottom - rb.y)
	btn_new_ok.size = rb; btn_new_ok.position = btn_again.position
	btn_wait_leave.size = rb; btn_wait_leave.position = btn_title.position
	btn_wait_ok.size = rb; btn_wait_ok.position = btn_again.position
	# パソコン:キーの案内は右下(決定の上)に小さく
	# (盤は決定の列をよけているので、決定の上の列に 1 行 1 つずつ・下ぞろえ)
	var kh := T.fs(T.FS_SMALL_PT) * 1.35 * 6.0
	lbl_keys.set_meta("right", R)
	lbl_keys.size = Vector2(maxf(dsz.x, T.px(T.KEY_HINT_W_PT)), kh)
	lbl_keys.position.y = btn_decide.position.y - T.px(T.KEY_HINT_GAP_PT) - kh
	_place_keys()

## 扇のまん中の札の下のふち:いちばん外の札も(傾けた角まで)下の安全な場所の内に
func _fan_bottom() -> float:
	var mid0 := float(Data.HAND_SIZE - 1) * 0.5
	return size.y - T.bottom_px() - T.px(T.CARD_ARC_PT) * mid0 - T.px(T.CARD_PT.x) * 0.5 * sin(deg_to_rad(T.CARD_TILT_DEG * mid0))

## 扇:5 枚を下のまん中に。1 枚 CARD_TILT_DEG ずつ傾け、外ほど少し下げる。選んだ札は上げる。マスを選ぶあいだは全体を下げてうすく
func _layout_fan() -> void:
	if cards.is_empty(): return
	var W := size.x
	var bottom := size.y - T.bottom_px()
	var csz := Vector2(T.px(T.CARD_PT.x), T.px(T.CARD_PT.y))
	var gap := T.px(T.CARD_GAP_PT)
	var n := 0
	for c in cards: if c.visible: n += 1
	n = maxi(n, 1)
	var w := csz.x * n + gap * (n - 1)
	var x := W * 0.5 - w * 0.5
	bottom = _fan_bottom()
	var order := _order()
	var k := 0
	for i in cards.size():
		var b := cards[i]
		if not b.visible: continue
		var mid := float(n - 1) * 0.5
		var off := float(k) - mid
		b.size = csz
		b.pivot_offset = Vector2(csz.x * 0.5, csz.y)
		b.rotation = deg_to_rad(off * T.CARD_TILT_DEG)
		var lift := T.px(T.CARD_LIFT_PT) if order.has(i) and _fan_k < 0.5 else 0.0
		if lift == 0.0 and i == _hover_card and _fan_k < 0.5 and not b.disabled and b.mouse_filter == Control.MOUSE_FILTER_STOP:
			lift = T.px(T.HOVER_LIFT_PT)
		b.position = Vector2(x + k * (csz.x + gap), bottom - csz.y + T.px(T.CARD_ARC_PT) * absf(off) - lift + T.px(T.FAN_PICK_DROP_PT) * _fan_k)
		k += 1

# ---- 部品を作る ----
func _build_hud() -> void:
	hud = Control.new(); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	me_face = Face.new(); me_face.c = T.C_HP_ME; hud.add_child(me_face)
	lbl_me = T.label("", T.FS_BODY_PT, T.C_TEXT); hud.add_child(lbl_me)
	me_hp = Bar.new(); me_hp.c = T.C_HP_ME; hud.add_child(me_hp)
	lbl_me_hp = T.label("", T.FS_SMALL_PT, T.C_TEXT); hud.add_child(lbl_me_hp)
	lanterns = Lanterns.new(); hud.add_child(lanterns)
	lbl_energy = T.label("", T.FS_SMALL_PT, T.C_TEXT_WARM); hud.add_child(lbl_energy)
	lbl_block = T.label("", T.FS_SMALL_PT, T.C_TEXT_GOOD); hud.add_child(lbl_block)
	mate_face = Face.new(); mate_face.c = T.C_HP_MATE; hud.add_child(mate_face)
	lbl_partner = T.label("", T.FS_BODY_PT, T.C_TEXT); lbl_partner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hud.add_child(lbl_partner)
	lbl_partner.clip_text = true; lbl_partner.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mate_hp = Bar.new(); mate_hp.c = T.C_HP_MATE; hud.add_child(mate_hp)
	lbl_mate_hp = T.label("", T.FS_SMALL_PT, T.C_TEXT); lbl_mate_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hud.add_child(lbl_mate_hp)
	lbl_mate_state = T.label("", T.FS_SMALL_PT, T.C_TEXT_GOOD); lbl_mate_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hud.add_child(lbl_mate_state)
	timer_plate = _plate(hud)
	lbl_stage = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB); lbl_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hud.add_child(lbl_stage)
	lbl_timer = T.label("", T.FS_BIG_PT, T.C_TEXT); lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hud.add_child(lbl_timer)
	timer_bar = Bar.new(); timer_bar.c = T.C_TIMER; hud.add_child(timer_bar)
	lbl_timer_note = T.label("", T.FS_BODY_PT, T.C_TEXT_BAD); lbl_timer_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hud.add_child(lbl_timer_note)
	lbl_timer_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_plate = _plate(lbl_timer_note)
	banner = T.label("", T.FS_HEAD_PT, T.C_TEXT_HI)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	banner.modulate.a = 0.0
	hud.add_child(banner)
	banner_plate = _plate(banner)
	info_plate = _plate(hud)
	info_box = VBoxContainer.new(); info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_box.add_theme_constant_override("separation", int(T.px(2)))
	hud.add_child(info_box)
	for k in [["lbl_talk", T.FS_SMALL_PT, T.C_TEXT_WARM], ["lbl_see", T.FS_SMALL_PT, T.C_TEXT], ["lbl_unknown", T.FS_SMALL_PT, T.C_TEXT], ["lbl_ask", T.FS_SMALL_PT, T.C_TEXT_SUB]]:
		var l := T.label("", k[1], k[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_box.add_child(l)
		set(k[0], l)
	hint_box = VBoxContainer.new(); hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_box.alignment = BoxContainer.ALIGNMENT_END
	hint_box.add_theme_constant_override("separation", 0)
	hud.add_child(hint_box)
	lbl_steps = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB)
	lbl_steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_box.add_child(lbl_steps)
	lbl_hint = T.label("", T.FS_CONTROL_PT, T.C_TEXT)
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_box.add_child(lbl_hint)
	lbl_keys = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB)
	lbl_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; lbl_keys.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lbl_keys.visible = Device.pc()
	hud.add_child(lbl_keys)
	btn_menu = T.button("メニュー", T.MENU_BTN_PT)
	btn_menu.pressed.connect(func(): menu_requested.emit())
	add_child(btn_menu)

func _build_hand() -> void:
	for i in Data.HAND_SIZE:
		var b := T.button("", T.CARD_PT)
		b.clip_contents = true
		UiSkin.apply_button(b, "ui_card", Vector2.ONE * T.px(3))    # 手札の台(HAKO の絵)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
			sb.set_content_margin_all(T.px(3)); b.add_theme_stylebox_override(st, sb)
		var col := VBoxContainer.new(); col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.set_anchors_preset(Control.PRESET_FULL_RECT)
		col.add_theme_constant_override("separation", 0)
		var top := CardTop.new(); top.custom_minimum_size.y = T.px(T.COST_DOT_PT + 4); top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(top)
		for k in [[T.FS_CARD_NAME_PT, T.C_TEXT], [T.FS_SMALL_PT, T.C_TEXT_SUB]]:
			var l := T.label("", k[0], k[1], false)
			if k[0] == T.FS_CARD_NAME_PT: l.set_meta("fs_max_pt", T.FS_CARD_NAME_MAX_PT); l.add_theme_font_size_override("font_size", T.fs_cap(T.FS_CARD_NAME_PT, T.FS_CARD_NAME_MAX_PT))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.size_flags_vertical = Control.SIZE_EXPAND_FILL
			col.add_child(l)
		b.add_child(col)
		b.pressed.connect(tap_card.bind(i))
		b.mouse_entered.connect(func(): _hover_card = i; _layout_fan())      # パソコン:乗ると少し上がる
		b.mouse_exited.connect(func(): if _hover_card == i: _hover_card = -1; _layout_fan())
		add_child(b)
		cards.append(b)
	btn_decide = T.button("決定", T.DECIDE_PT, true)
	btn_decide.add_theme_font_size_override("font_size", T.fs(T.FS_HEAD_PT)); btn_decide.set_meta("fs_pt", T.FS_HEAD_PT)
	btn_decide.pressed.connect(press_decide)
	add_child(btn_decide)
	btn_undo = T.button("↶\n戻す", Vector2(T.SIDE_BTN_PT, T.SIDE_BTN_PT))
	btn_undo.pressed.connect(press_undo)
	add_child(btn_undo)
	btn_deck = T.button("山札", Vector2(T.SIDE_BTN_PT, T.SIDE_BTN_PT))
	btn_deck.toggle_mode = true
	UiSkin.apply_button(btn_deck, "ui_plate", Vector2.ONE * T.px(6))   # 開いている間は「選ばれた」の絵
	btn_deck.toggled.connect(func(on): deck_card.visible = on; Sfx.play(self, "page_turn" if on else "ui_back"); _refresh())
	add_child(btn_deck)
	for b in [btn_undo, btn_deck]:     # 48 pt の四角に 2 行(字を大きくしても入るよう、内のすき間を小さく)
		b.add_theme_font_size_override("font_size", T.fs(T.FS_SMALL_PT + 1)); b.set_meta("fs_pt", T.FS_SMALL_PT + 1)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
			sb.set_content_margin_all(T.px(1)); b.add_theme_stylebox_override(st, sb)
		b.add_theme_constant_override("line_spacing", -int(T.px(2)))

func _build_deck() -> void:
	deck_card = TarotCard.make(self, "― 山札 ―", "山札")
	deck_card.visible = false
	add_child(deck_card)

## 相棒の通信が切れた・自分の通信が切れた:大きな札「まって いる」(つなぎ直す・待つ秒)
func _build_wait() -> void:
	wait_layer = Control.new(); wait_layer.visible = false
	add_child(wait_layer)
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	wait_layer.add_child(dim)
	wait_card = TarotCard.make(self, "― 糸が きれた ―", "まって いる")
	wait_layer.add_child(wait_card)
	btn_wait_leave = T.button("やめて戻る", Vector2(140, T.TAP_PT))
	btn_wait_leave.pressed.connect(press_title)
	btn_wait_ok = T.button("まつ", Vector2(140, T.TAP_PT), true)
	btn_wait_ok.pressed.connect(func(): wait_layer.visible = false)
	wait_layer.add_child(btn_wait_leave); wait_layer.add_child(btn_wait_ok)

func _build_result() -> void:
	result_layer = Control.new(); result_layer.visible = false
	add_child(result_layer)
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(dim)
	result_card = TarotCard.make(self, "", "")
	result_layer.add_child(result_card)
	lbl_result = result_card.band
	lbl_result_sub = result_card.body
	btn_again = T.button("もう一度", Vector2(140, T.TAP_PT), true)
	btn_again.pressed.connect(press_again)
	btn_title = T.button("タイトルへ", Vector2(140, T.TAP_PT))
	btn_title.pressed.connect(press_title)
	result_layer.add_child(btn_again); result_layer.add_child(btn_title)

## はじめて手札に出た札の説明(大きな札の窓。見たら次からは出ない:scripts/ui/card_book.gd)
func _build_new() -> void:
	new_layer = Control.new(); new_layer.visible = false
	add_child(new_layer)
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	new_layer.add_child(dim)
	new_card = TarotCard.make(self, "― あたらしい札 ―", "")
	new_layer.add_child(new_card)
	btn_new_ok = T.button("わかった", Vector2(140, T.TAP_PT), true)
	btn_new_ok.pressed.connect(press_new_ok)
	new_layer.add_child(btn_new_ok)

func _check_new_cards() -> void:
	if state.is_empty() or state.get("result", "") != "": return
	for c in _me()["hand"]:
		var cd := Data.card(c)
		if cd.is_empty(): continue
		var base: String = cd["base"]
		if not CardBook.seen(base) and not _new_queue.has(base) and not (new_layer.visible and new_card.get_meta("base", "") == base):
			_new_queue.append(base)
	if not new_layer.visible and not _new_queue.is_empty(): _show_new()

func _show_new() -> void:
	var base: String = _new_queue.pop_front()
	var cd := Data.card(base)
	new_card.set_meta("base", base)
	new_card.band.text = tr(cd["name"])
	new_card.body.text = tr("種類:%s") % CardText.kind_name(cd) + "\n" + CardText.long(cd)
	new_layer.visible = true
	new_shown.append(base)
	Sfx.play(self, "page_turn")
	_log("あたらしい札:%s" % cd["name"])
	_refresh()

func press_new_ok() -> void:
	if not new_layer.visible: return
	CardBook.mark(str(new_card.get_meta("base", "")))
	new_layer.visible = false
	Sfx.play(self, "ui_tap")
	if not _new_queue.is_empty(): _show_new()
	else: _refresh()

# ---- 押せる物の一覧(点検のテストが使う) ----
func tappables() -> Array:
	if new_layer.visible:
		return [btn_new_ok]
	if result_layer.visible:
		return [btn_again, btn_title]
	if wait_layer.visible:
		return [btn_wait_leave, btn_wait_ok]
	var out := []
	for c in fan_cards(): out.append(c)
	out.append_array([btn_decide, btn_undo, btn_deck, btn_menu])
	return out

## いま押せる扇の札(マスを選ぶあいだは扇を下げてうすくし、押せない。やめるのは ↶ 戻す)
func fan_cards() -> Array:
	var out := []
	for c in cards:
		if c.visible and c.mouse_filter != Control.MOUSE_FILTER_IGNORE: out.append(c)
	return out

## 盤のマスの画面での四角(点検のテストが使う)
func tile_rects() -> Array:
	var out := []
	for y in Data.BOARD_H:
		for x in Data.BOARD_W:
			out.append(board.tile_rect(Vector2i(x, y), size))
	return out

# ---- 毎フレーム ----
func _process(dt: float) -> void:
	if not is_equal_approx(_text_scale, T.TEXT_SIZES.get(str(Gfx.settings.get("text_size", "small")), 1.0)):
		_use_text_size(); T.refont(self); _layout(); _refresh()
	if _strong_marks != bool(Gfx.settings.get("strong_marks", false)):      # 設定「予告の模様を濃く」はすぐ盤に
		_strong_marks = not _strong_marks; _refresh()
	var want := 1.0 if not pending.is_empty() and can_choose() else 0.0
	if not is_equal_approx(_fan_k, want):
		_fan_k = want if reduce_motion() else move_toward(_fan_k, want, dt / 0.15)
		_layout_fan()
		for c in cards: c.modulate.a = lerpf(c.modulate.a, _card_alpha(), 1.0) if c.visible else 1.0
	world.queue_redraw()
	if _wait_until > 0.0 and wait_layer.visible:
		wait_card.body.text = _wait_text()
	if net == null: return
	if not busy and state.get("result", "") == "" and timed():
		seconds_left = maxf(0.0, seconds_left - dt)
		_refresh_timer()
	if _timeout_note > 0.0:
		_timeout_note -= dt
		if _timeout_note <= 0.0: lbl_timer_note.text = ""
	if note_plate.visible != (lbl_timer_note.text != "") or note_plate.get_meta("t", "") != lbl_timer_note.text:
		_hug_plate(lbl_timer_note, note_plate)
	for msg in net.poll():
		if _rematch_msg.is_empty() and not (busy and msg["t"] in ["turn", "state", "start", "run"]): _handle(msg)
		else: _queue.append(msg)
	if not busy and not _queue.is_empty() and _rematch_msg.is_empty():
		_handle(_queue.pop_front())
	if not _rematch_msg.is_empty():     # 2 戦目:あとに届いた分は次の画面へ渡す
		var m := _rematch_msg
		m["_queue"] = _queue.duplicate()
		var n = net
		net = null; _queue.clear(); _rematch_msg = {}
		rematch.emit(n, seat, m)
		return
	if net.has_method("is_closed") and net.is_closed() and state.get("result", "") == "" and _closed_why == "":
		_lost_connection()
	if auto and not busy and not _auto_busy: _auto_step()

func _handle(msg: Dictionary) -> void:
	match msg["t"]:
		"start", "state", "run":
			if msg["t"] in ["start", "run"] and result_action != "":   # もう一度:同じ部屋の 2 戦目(_process で次の画面へ)
				_rematch_msg = msg
				return
			if msg["t"] == "run": return
			_apply_state_msg(msg)
		"again":
			if msg["seat"] != seat and result_action != "":
				lbl_result_sub.text = tr("相棒は「%s」を押した") % tr(_again_word())
				_log("相棒は「%s」を押した" % _again_word())
		"turn":
			_play_turn(msg)
		"decided":
			if msg["turn"] == turn: decided[msg["seat"]] = true
			if msg["seat"] != seat:
				_log("相棒が決めた")
				Sfx.play(self, "partner_decide")
			_refresh()
		"undecided":
			if msg["turn"] == turn: decided[msg["seat"]] = false
			_refresh()
		"preview":
			if msg["seat"] != seat: partner_n = int(msg.get("n", 0)); _refresh()
		"partner":
			if msg["status"] == "left": _show_wait(tr("%s との つながりが切れました。\nつなぎ直すのを待っています…") % tr(_doll_name(1 - seat)), NetData.REJOIN_SECONDS)
			else:
				wait_layer.visible = false; _wait_until = -1.0
				_show_banner(tr("相棒がもどった"))
		"closed":
			_closed_why = str(msg.get("why", ""))
			wait_layer.visible = false
			if result_action in ["win", "lose"]: _partner_gone()
			else: _show_result("closed")
		"room":
			pass
		"error":
			_log(tr("サーバー:%s") % str(msg.get("why", "")))

func _apply_state_msg(msg: Dictionary) -> void:
	state = msg["state"]
	for e in state["enemies"]:     # 針子には予告のマスが来ない(見えない = 空)
		if not e.has("intent"): e["intent"] = []
	turn = int(msg.get("turn", state.get("turn", 1)))
	turn_seconds = float(msg.get("turn_seconds", turn_seconds))
	seconds_left = float(msg.get("seconds_left", turn_seconds))
	decided = msg.get("decided", [false, false]).duplicate()
	plays.clear(); pending.clear(); partner_n = 0
	_warned = -1; _ticked = -1
	board.set_state(state)
	_refresh()
	if state.get("result", "") != "": _show_result(state["result"])
	else: _check_new_cards()

# ---- 選ぶ(タップ) ----
func _me() -> Dictionary:
	return state["players"][seat]

func can_choose() -> bool:
	return net != null and not busy and not (new_layer != null and new_layer.visible) and state.get("result", "") == "" and not decided[seat] and _me()["hp"] > 0

func _energy_left() -> int:
	var e: int = _me()["energy"]
	for p in plays: e -= Data.card(p["card"])["cost"]
	if not pending.is_empty(): e -= Data.card(pending["card"])["cost"]
	return e

func _used(i: int) -> bool:
	if not pending.is_empty() and pending["idx"] == i: return true
	for p in plays: if p["idx"] == i: return true
	return false

## 手札の何枚目 → 選んだ順(1 から)
func _order() -> Dictionary:
	var order := {}
	for n in plays.size(): order[plays[n]["idx"]] = n + 1
	if not pending.is_empty(): order[pending["idx"]] = plays.size() + 1
	return order

func tap_card(i: int) -> void:
	if not can_choose(): return
	var hand: Array = _me()["hand"]
	if i >= hand.size(): return
	if not pending.is_empty() and pending["idx"] == i:
		pending.clear()                     # もう一度で外す
		Sfx.play(self, "card_unselect")
	elif _used(i):
		for k in plays.size():
			if plays[k]["idx"] == i: plays.remove_at(k); break
		Sfx.play(self, "card_unselect")
	else:
		pending.clear()                     # ほかのカードの向き待ちはやめる
		var card: String = hand[i]
		if _energy_left() < Data.card(card)["cost"]: return
		var kind: String = Data.card(card)["kind"]
		var p := {"card": card, "idx": i}
		match kind:
			"move": pending = {"card": card, "idx": i, "need": "dir"}
			"attack", "shift":
				var alive := _alive_enemies()
				if alive.size() == 1:
					p["target"] = alive[0]
					if kind == "shift": pending = {"card": card, "idx": i, "need": "shift_dir", "target": alive[0]}
				elif alive.size() > 1:
					pending = {"card": card, "idx": i, "need": "target"}
				else: return
		if pending.is_empty(): plays.append(p)
		Sfx.play(self, "card_select")
	_changed()

func tap_tile(t: Vector2i) -> void:
	if not can_choose() or pending.is_empty(): return
	var choices := _choices()
	if not choices.has(t): return
	match pending["need"]:
		"dir":
			plays.append({"card": pending["card"], "idx": pending["idx"], "dir": t - _planned_pos(seat, plays)})
			pending.clear()
		"target":
			var k := _enemy_at(t)
			if Data.card(pending["card"])["kind"] == "shift":
				pending["need"] = "shift_dir"; pending["target"] = k
			else:
				plays.append({"card": pending["card"], "idx": pending["idx"], "target": k})
				pending.clear()
		"shift_dir":
			var c := _intent_center(pending["target"])
			plays.append({"card": pending["card"], "idx": pending["idx"], "target": pending["target"], "dir": t - c})
			pending.clear()
	Sfx.play(self, "ui_tap")
	_changed()

## ↶ 戻す:選びかけの札をやめる → なければ最後に選んだ札を 1 つ戻す
func press_undo() -> void:
	if not can_choose(): return
	if pending.is_empty() and plays.is_empty(): return
	if not pending.is_empty(): pending.clear()
	elif not plays.is_empty(): plays.pop_back()
	Sfx.play(self, "ui_back")
	_changed()

## 決定(右下)。決めたあと相棒を待つあいだは「取り消す」(サーバーに unselect)
func press_decide() -> void:
	if decided[seat] and not busy and state.get("result", "") == "" and net != null:
		if net.has_method("send_unselect"):
			net.send_unselect(turn)
			decided[seat] = false
			Sfx.play(self, "ui_back")
			_log("決定を取り消した")
			_changed()
		return
	if not can_choose(): return
	pending.clear()
	net.send_plays(turn, _wire_plays(plays))
	decided[seat] = true
	Sfx.play(self, "card_decide")
	_log("決定した(%d 枚)" % plays.size())
	_refresh()

## 相棒には「選んでいる」ことと枚数だけ送る(札は見せない)
func _changed() -> void:
	if net: net.send_preview(plays.size() + (0 if pending.is_empty() else 1))
	_refresh()

static func _wire_plays(ps: Array) -> Array:
	var out := []
	for p in ps:
		var w := {"card": p["card"]}
		if p.has("dir"): w["dir"] = p["dir"]
		if p.has("target"): w["target"] = p["target"]
		out.append(w)
	return out

## いま選べるマス
func _choices() -> Array:
	var out := []
	if pending.is_empty(): return out
	match pending["need"]:
		"dir":
			var pos := _planned_pos(seat, plays)
			for d in DIRS:
				var n: Vector2i = pos + d
				if EnemyAI.inside(n) and _enemy_at(n) < 0: out.append(n)
		"target":
			for k in _alive_enemies(): out.append(state["enemies"][k]["pos"])
		"shift_dir":
			var c := _intent_center(pending["target"])
			for d in DIRS:
				if EnemyAI.inside(c + d): out.append(c + d)
	return out

func _alive_enemies() -> Array:
	var out := []
	for k in state["enemies"].size():
		if state["enemies"][k]["hp"] > 0: out.append(k)
	return out

func _enemy_at(t: Vector2i) -> int:
	return EnemyAI.enemy_at(state, t) if not state.is_empty() else -1

func _intent_center(k: int) -> Vector2i:
	var tiles: Array = state["enemies"][k]["intent"]
	if tiles.is_empty(): return state["enemies"][k]["pos"]
	var s := Vector2.ZERO
	for t in tiles: s += Vector2(t)
	s /= tiles.size()
	return Vector2i(roundi(s.x), roundi(s.y))

## 歩くカードを順に当てたあとの場所(盤の外と敵のマスには入れない)
func _planned_pos(who: int, ps: Array) -> Vector2i:
	var pos: Vector2i = state["players"][who]["pos"]
	for p in ps:
		if Data.card(p["card"])["kind"] != "move" or not p.has("dir"): continue
		for k in Data.card(p["card"])["steps"]:
			var n: Vector2i = pos + p["dir"]
			if EnemyAI.inside(n) and _enemy_at(n) < 0: pos = n
	return pos

## そのマスに立つと敵の一撃で受けるダメージ(予告に入っている敵の合計)。数が見えない(ともし守り)なら -1
func intent_damage_at(t: Vector2i) -> int:
	var dmg := 0
	for e in state["enemies"]:
		if e["hp"] > 0 and e["intent"].has(t):
			if not e.has("dmg"): return -1
			dmg += int(e["dmg"])
	return dmg

## 敵の頭の札の 2 行目:針子は「次 8→あなた」(ねらいなし は「→どこか」・ためている「ため あと 1」・将軍「ねじを巻く」)/ともし守り(数が見えない)は「次 ?」
func next_text(e: Dictionary) -> String:
	if not e.has("dmg"): return tr("次 ?")
	if e.get("winding", false): return tr("ねじを巻く")
	if int(e.get("wait", 0)) > 0: return tr("ため あと %d") % int(e["wait"])
	var aim: int = e.get("aim", -1)
	var who := tr("どこか") if aim < 0 else (tr("あなた") if aim == seat else tr("相棒"))
	return tr("次 %d→%s") % [int(e["dmg"]), who]

## 敵の予告の模様(盤の しま 0 / 格子 1)と形の印(rules/data の ENEMIES の mark・shape)。種類で決める(番号ではない)
static func mark_of(e: Dictionary) -> int:
	return int(Data.ENEMIES[e["kind"]].get("mark", 0))

static func shape_of(e: Dictionary) -> String:
	return str(Data.ENEMIES[e["kind"]].get("shape", "circle"))

## 針子だけ:頭の札の 3 行目(ねじまで あと n)
func wind_text(e: Dictionary) -> String:
	if not e.has("wind_in") or e.get("winding", false) or int(e["wind_in"]) < 0: return ""
	return tr("ねじまで あと %d") % int(e["wind_in"])

## このステージは時間を数えるか(サーバーの turn_seconds が 0 = 練習:時間なし)
func timed() -> bool:
	return turn_seconds > 0.0

## 勝ち負けのあとのボタンの字:勝てば「次へ」(ごほうび)、負けは「もう一度」(この章のはじめから)
func _again_word() -> String:
	return "次へ" if state.get("result", "") == "win" else "もう一度"

func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var t := board.tile_at(e.position, size)
		if t.x >= 0: tap_tile(t)
	elif e is InputEventMouseMotion and not pending.is_empty():     # パソコン:選べるマスに乗ると枠(キーの枠と同じ)
		var t := board.tile_at(e.position, size)
		var c := t if _choices().has(t) else Vector2i(-1, -1)
		if c != cursor: cursor = c; view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if c.x >= 0 else Control.CURSOR_ARROW
	# ホイールは何もしない(盤を回したり近づけたりしない)

## ---- パソコン:マウスの右クリック・キーボード(タッチの端末でも、つないだキーボードなら効く) ----
## 右クリック:選びかけ → 最後の札 の順に 1 つ外す(↶ 戻す と同じ)。札やボタンの上でも効くよう _input で受ける
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and is_visible_in_tree():
		if can_choose() and (not pending.is_empty() or not plays.is_empty()):
			press_undo()
			get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo: return
	var k: Key = e.physical_keycode
	var done := true
	if new_layer.visible:
		if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]: press_new_ok()
		else: done = false
	elif result_layer.visible:
		if k in [KEY_ENTER, KEY_KP_ENTER] and not btn_again.disabled: press_again()
		else: done = false
	elif wait_layer.visible:
		if k in [KEY_ENTER, KEY_KP_ENTER]: wait_layer.visible = false
		else: done = false
	elif k in T.KEYS_CARD or k in T.KEYS_CARD_KP:
		var i := T.KEYS_CARD.find(k) if k in T.KEYS_CARD else T.KEYS_CARD_KP.find(k)
		if i < cards.size() and cards[i].visible and not decided[seat]: tap_card(i)
	elif T.KEYS_DIR.has(k) and not pending.is_empty():
		move_cursor(T.KEYS_DIR[k])
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not pending.is_empty():
		var ch := _choices()
		if cursor.x < 0 and ch.size() == 1: cursor = ch[0]
		if cursor.x >= 0: tap_tile(cursor)
	elif k in [KEY_ENTER, KEY_KP_ENTER]:
		if can_choose() or decided[seat]: press_decide()
	elif k == KEY_BACKSPACE:
		if decided[seat]: press_decide()     # 決めたあとは「取り消す」
		else: press_undo()
	else: done = false
	if done: get_viewport().set_input_as_handled()

## キーでマスを動かす:向き・ずらす向きは「もとのマス + 向き」、敵をねらうときは左右(上下)で敵を順に
func move_cursor(d: Vector2i) -> void:
	var ch := _choices()
	if ch.is_empty(): return
	match pending["need"]:
		"dir", "shift_dir":
			var o := _planned_pos(seat, plays) if pending["need"] == "dir" else _intent_center(pending["target"])
			if ch.has(o + d): cursor = o + d
		_:
			var i := ch.find(cursor)
			var step := 1 if d in [Vector2i.RIGHT, Vector2i.DOWN] else -1
			cursor = ch[(i + step + ch.size()) % ch.size()] if i >= 0 else ch[0]
	Sfx.play(self, "ui_tap")
	_refresh()

## キーの案内の右はしを決定の右にそろえる(字の幅で広がっても画面の外に出さない)
func _place_keys() -> void:
	if not lbl_keys.has_meta("right"): return
	lbl_keys.size.x = maxf(maxf(btn_decide.size.x, T.px(T.KEY_HINT_W_PT)), lbl_keys.get_combined_minimum_size().x)
	lbl_keys.position.x = float(lbl_keys.get_meta("right")) - lbl_keys.size.x

## キーの案内(パソコンだけ)。いまの手順で使うキーだけを 2〜3 行
func _key_hint() -> String:
	if not Device.pc(): return ""
	var lines := [tr("1〜5 札"), tr("Enter 決定"), tr("Backspace 戻す"), tr("右クリック 外す"), tr("Esc メニュー")]
	if state.get("result", "") != "": lines = [tr("Enter %s") % tr(_again_word()), tr("Esc メニュー")]
	elif not pending.is_empty(): lines = [tr("矢印・WASD マス"), tr("Enter・Space 決める"), tr("Backspace やめる"), tr("Esc メニュー")]
	elif decided[seat]: lines = [tr("Backspace 取り消す"), tr("Esc メニュー")]
	return "\n".join(lines)

## マスの画面の上のまん中(自動の手・テストがタップするため)
func tile_center(t: Vector2i) -> Vector2:
	return board.tile_rect(t, size).get_center()

# ---- 見せる ----
func _refresh() -> void:
	if state.is_empty(): return
	var me: Dictionary = _me()
	var pa: Dictionary = state["players"][1 - seat]
	var my_max: int = Data.DOLLS[me["doll"]]["hp"]
	lbl_me.text = tr("%s(あなた)") % tr(_doll_name(seat))
	me_hp.k = float(me["hp"]) / my_max; me_hp.queue_redraw()
	lbl_me_hp.text = "%d/%d" % [me["hp"], my_max]
	var el := _energy_left()
	lanterns.lit = maxi(el, 0); lanterns.total = Data.ENERGY; lanterns.queue_redraw()
	lbl_energy.text = "%s %d/%d" % [tr(T.WORD_POWER), maxi(el, 0), Data.ENERGY]
	lbl_block.text = (tr("守り %d") % me["block"]) if me["block"] > 0 else ""
	lbl_partner.text = tr(_doll_name(1 - seat))
	mate_hp.k = float(pa["hp"]) / Data.DOLLS[pa["doll"]]["hp"]; mate_hp.queue_redraw()
	lbl_mate_hp.text = str(pa["hp"])
	mate_face.check = decided[1 - seat]; mate_face.queue_redraw()
	me_face.check = decided[seat]; me_face.queue_redraw()
	lbl_mate_state.text = "" if state["result"] != "" else (tr("✓ 決めた") if decided[1 - seat] else (tr("選んでいる…") if partner_n > 0 else ""))
	lbl_stage.text = _stage_text()
	_refresh_info()
	_refresh_timer()
	var h := _hint()
	lbl_steps.text = h[0]; lbl_hint.text = h[1]
	if not _choices().has(cursor): cursor = Vector2i(-1, -1)
	lbl_keys.text = _key_hint()
	_place_keys()
	_place_hint()
	# 手札
	var hand: Array = me["hand"]
	var order := _order()
	var picking := not pending.is_empty() and can_choose()
	for i in cards.size():
		var b := cards[i]
		b.visible = i < hand.size()
		if not b.visible: continue
		var card: Dictionary = Data.card(hand[i])
		var col: VBoxContainer = b.get_child(0)
		var top: CardTop = col.get_child(0)
		top.kind = card["kind"]; top.cost = card["cost"]; top.order = order.get(i, 0); top.queue_redraw()
		var sel := order.has(i)
		(col.get_child(1) as Label).text = _card_name(card)
		(col.get_child(2) as Label).text = _card_desc(card)
		T.set_selected(b, sel)
		b.disabled = not can_choose() or (not sel and el < card["cost"])
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE if picking or decided[seat] else Control.MOUSE_FILTER_STOP
		top.off = b.disabled
		for l in [col.get_child(1), col.get_child(2)]:
			l.add_theme_color_override("font_color", T.C_TEXT_OFF if b.disabled else (T.C_TEXT_HI if sel else T.C_TEXT))
		b.modulate.a = _card_alpha()
		b.tooltip_text = "%s(%s)%s" % [_card_name(card), CardText.kind_name(card), _card_desc(card)]
	_layout_fan()
	var waiting: bool = decided[seat] and state["result"] == "" and not busy
	btn_decide.disabled = not (can_choose() or (waiting and net != null and net.has_method("send_unselect")))
	btn_decide.text = tr("取り消す") if waiting else tr("決定")
	btn_decide.add_theme_font_size_override("font_size", T.fs(T.FS_CONTROL_PT if waiting else T.FS_HEAD_PT))
	btn_undo.disabled = not can_choose() or (plays.is_empty() and pending.is_empty())
	btn_deck.text = "%d\n%s" % [me.get("draw_count", 0), tr("山札")]
	if deck_card.visible:
		var counts := {}
		for c in me["discard"]: counts[c] = counts.get(c, 0) + 1
		var dl := []
		for c in counts: dl.append("%s×%d" % [tr(Data.card(c)["name"]), counts[c]])
		deck_card.body.text = tr("山札 %d 枚\n捨て札 %d 枚\n%s") % [me.get("draw_count", 0), me["discard"].size(), " ".join(dl)]
	_refresh_marks()

func _card_alpha() -> float:
	if decided[seat] and state.get("result", "") == "": return T.FAN_WAIT_ALPHA
	return lerpf(1.0, T.FAN_PICK_ALPHA, _fan_k)

## 残り秒:数+ろうそくの棒。10 秒・5 秒で字の知らせと小さな動き(色だけにしない・点滅させない)
func _refresh_timer() -> void:
	timer_bar.visible = timed()
	if not timed():     # 練習のステージ:数と棒を出さない
		lbl_timer.text = tr("練習:時間なし")
		lbl_timer.add_theme_font_size_override("font_size", T.fs(T.FS_BODY_PT)); lbl_timer.set_meta("fs_pt", T.FS_BODY_PT)
		lbl_timer.add_theme_color_override("font_color", T.C_TEXT)
		lbl_timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	lbl_timer.add_theme_font_size_override("font_size", T.fs(T.FS_BIG_PT)); lbl_timer.set_meta("fs_pt", T.FS_BIG_PT)
	var s := ceili(seconds_left)
	lbl_timer.text = str(s)
	timer_bar.k = clampf(seconds_left / maxf(turn_seconds, 1.0), 0.0, 1.0)
	var low: bool = s <= T.TIMER_WARN[0] and not busy and state.get("result", "") == ""
	timer_bar.c = T.C_TIMER_LOW if low else T.C_TIMER
	timer_bar.queue_redraw()
	lbl_timer.add_theme_color_override("font_color", T.C_TIMER_LOW if low else T.C_TEXT)
	if busy or state.get("result", "") != "" or s <= 0: return
	if s <= T.TIMER_WARN[-1] and s != _ticked:     # 残り 5 秒から 1 秒ごとに小さな時計の音(字と棒の色はそのまま)
		_ticked = s
		Sfx.play(self, "tick")
	for w in T.TIMER_WARN:
		if s <= w and (_warned < 0 or _warned > w):
			_warned = w
			banner.modulate.a = 0.0
			lbl_timer_note.text = tr("あと %d 秒") % w
			_timeout_note = 0.0
			if not reduce_motion():
				var tw := lbl_timer.create_tween()
				tw.tween_property(lbl_timer, "scale", Vector2.ONE * T.TIMER_WARN_SCALE, 0.15)
				tw.tween_property(lbl_timer, "scale", Vector2.ONE * (T.TIMER_WARN_SCALE if w == T.TIMER_WARN[-1] else 1.0), 0.25)
	if s > T.TIMER_WARN[0] and _timeout_note <= 0.0 and lbl_timer_note.text != "":
		lbl_timer_note.text = ""; lbl_timer.scale = Vector2.ONE

func _refresh_marks() -> void:
	var marks := {}
	var put := func(t: Vector2i, key: String, v) -> void:
		if not marks.has(t): marks[t] = {"intent": [false, false]}
		marks[t][key] = v
	for k in state["enemies"].size():
		var e: Dictionary = state["enemies"][k]
		if e["hp"] <= 0: continue
		for t in EnemyAI.tiles_of(e): put.call(t, "enemy", mark_of(e))
		for t in e["intent"]:
			if not marks.has(t): marks[t] = {"intent": [false, false]}
			marks[t]["intent"][mark_of(e)] = true
	if state["players"][seat]["hp"] > 0: put.call(state["players"][seat]["pos"], "me", true)
	if not busy:
		var goal := _planned_pos(seat, plays)
		if goal != state["players"][seat]["pos"]: put.call(goal, "plan", true)
		for t in _choices(): put.call(t, "pick", true)
	board.set_marks(marks)

## 上の「1 章 3/7」(章の n 番目のマス/ボスまでの数)
func _stage_text() -> String:
	return tr("%d 章 %d/%d") % [int(state.get("chapter", 1)), int(state.get("stage", 1)), int(state.get("stages", 1))]

## 札の名前(強くした札は「+」)
func _card_name(card: Dictionary) -> String:
	var n := tr(str(Data.CARDS.get(card.get("base", ""), card)["name"]))
	return n + Data.UP_MARK if str(card.get("id", "")).ends_with(Data.UP_MARK) else n

## 見える物・相棒に聞く物(色だけにしない:「?」と字)。1 章(練習)は「話してみよう」も 1 行(筋書きのターンごと)
func _refresh_info() -> void:
	var talk: Array = state.get("talk", [])
	lbl_talk.text = (tr("話してみよう:%s") % tr(talk[seat])) if seat < talk.size() and state.get("result", "") == "" else ""
	lbl_talk.visible = lbl_talk.text != ""
	var fray: bool = state.get("fray_on", true)
	var charge := false
	var wind := false
	for e in state["enemies"]:
		if Data.ENEMIES[e["kind"]].has("every"): charge = true
		if Data.ENEMIES[e["kind"]].has("wind"): wind = true
	var nums := [tr("ダメージ"), tr("ねらう人")]
	if fray: nums.append(tr("ほつれ"))
	if charge: nums.append(tr("ため"))
	if wind: nums.append(tr("ねじ"))
	var tiles := [tr("光るマス")]
	var tail: bool = state.has("tails") or state.has("tail_count")
	var gear: bool = state.has("gears") or state.has("gear_count")
	if tail: tiles.append(tr("しっぽのマス"))
	if gear: tiles.append(tr("歯車のマス"))
	if seat == 0:
		lbl_see.text = tr("見える:%s") % "・".join(tiles)
		lbl_unknown.text = "? " + "・".join(nums)
	else:
		var extra := []
		if tail: extra.append(tr("しっぽ %d 本") % int(state.get("tail_count", 0)))
		if gear: extra.append(tr("歯車 %d 枚") % int(state.get("gear_count", 0)))
		lbl_see.text = tr("見える:%s") % "・".join(nums) + ("\n" + "・".join(extra) if not extra.is_empty() else "")
		lbl_unknown.text = "? " + "・".join(tiles)
	lbl_ask.text = tr("相棒に聞こう")
	_place_info()

func _place_info() -> void:
	if info_box == null or info_plate == null: return
	var h := 0.0     # 折り返した字の高さ(VBox の最小の大きさは折り返しの前の幅で出るので、行の数から数える)
	var n := 0
	for l in info_box.get_children():
		if l.visible and l.text != "":
			l.size.x = info_box.size.x
			h += l.get_line_height() * maxi(l.get_line_count(), 1); n += 1
	info_box.size.y = h + info_box.get_theme_constant("separation") * maxi(n - 1, 0)
	var pad := T.px(T.TOP_PLATE_PAD_PT)
	info_plate.position = info_box.position - Vector2(pad, pad * 0.5)
	info_plate.size = info_box.size + Vector2(pad * 2.0, pad)
	info_plate.visible = not state.is_empty()

func _place_hint() -> void:
	if not hint_box.has_meta("bottom"): return
	hint_box.size.y = 0
	var h := hint_box.get_combined_minimum_size().y
	hint_box.size.y = h
	hint_box.position = Vector2(T.side_px(), float(hint_box.get_meta("bottom")) - h)

## いまやること:[手順の行, 1 行]。手順は 1 えらぶ → 2 マス → 3 決定(いまの手順に ▶。色だけにしない)
func _hint() -> Array:
	if state["result"] != "": return ["", ""]
	if busy: return ["", tr("みんなが動いている…")]
	if _me()["hp"] <= 0: return ["", tr("倒れている。相棒を見守る")]
	if decided[seat]: return ["", tr("札を出した・%s を待っている") % tr(_doll_name(1 - seat))]
	var step := 1
	var pc := Device.pc()
	var line := tr("札をクリック(右クリックで外す)") if pc else tr("札をタップ(もう一度で外す)")
	if not pending.is_empty():
		step = 2
		match pending["need"]:
			"dir": line = tr("動く先:光るマスをクリック") if pc else tr("動く先:光るマスをタップ")
			"target": line = tr("ねらう敵:光るマスをクリック") if pc else tr("ねらう敵:光るマスをタップ")
			"shift_dir": line = tr("予告をずらす向き:光るマスをクリック") if pc else tr("予告をずらす向き:光るマスをタップ")
	elif not plays.is_empty():
		step = 3; line = tr("よければ右下の「決定」")
	var names := [tr("えらぶ"), tr("マス"), tr("決定")]
	var parts := []
	for i in 3:
		parts.append(("▶%d%s" if i + 1 == step else "%d%s") % [i + 1, names[i]])
	return [" ".join(parts), line]

func _card_desc(card: Dictionary) -> String:
	return CardText.short(card)

func _play_text(p: Dictionary) -> String:
	var s := tr(Data.card(p["card"])["name"])
	if p.has("target") and p["target"] is int and p["target"] < state["enemies"].size():
		s += "→" + tr(Data.ENEMIES[state["enemies"][p["target"]]["kind"]]["name"])
	if p.has("dir") and DIR_NAME.has(p["dir"]): s += "→" + tr(DIR_NAME[p["dir"]])
	return s

func _doll_name(i: int) -> String:
	return Data.DOLLS[state["players"][i]["doll"]]["name"] if not state.is_empty() else ""

func _log(s: String) -> void:
	log_lines.append(tr(s) if not s.contains("%") else s)
	if log_lines.size() > 30: log_lines.pop_front()
	print("[battle %d] %s" % [seat, s])

## 上の字の下地(帯の色)。parent の後ろに描く
func _plate(parent: Control) -> Panel:
	var p := Panel.new(); p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", T.band_box())
	if parent == hud:
		hud.add_child(p)
	else:
		p.show_behind_parent = true
		parent.add_child(p)
	return p

## 右ぞろえの字の幅だけに下地を合わせる(字が無いときは出さない)
func _hug_plate(l: Label, p: Panel) -> void:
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
var _banner_tw: Tween
func _show_banner(s: String) -> void:
	banner.text = s
	lbl_timer_note.text = ""; _timeout_note = 0.0
	_hug_plate(banner, banner_plate); _hug_plate(lbl_timer_note, note_plate)
	if _banner_tw: _banner_tw.kill()
	var tw := create_tween()
	_banner_tw = tw
	banner.modulate.a = 1.0
	tw.tween_interval(T.BANNER_SEC)
	tw.tween_property(banner, "modulate:a", 0.0, 0.3)

## 頭の上の数(22 pt・黒い縁)。sub = 横にそえる小さな字(守りで消えた分)
func _float(world_pos: Vector3, s: String, c: Color, sub := "") -> void:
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
	floats.add_child(box)
	box.size = Vector2(T.px(200), T.fs(T.FS_FLOAT_PT) * 1.4)
	var p := board.to_screen(world_pos + Vector3(0, 1.1, 0), size) - Vector2(box.size.x * 0.5, box.size.y)
	box.position = p
	var tw := box.create_tween().set_parallel()
	if not reduce_motion(): tw.tween_property(box, "position:y", p.y - T.px(T.FLOAT_RISE_PT), T.FLOAT_SEC)
	tw.tween_property(box, "modulate:a", 0.0, T.FLOAT_SEC).set_delay(T.FLOAT_SEC * 0.5)
	tw.chain().tween_callback(box.queue_free)

## 自分が受けたときだけ:画面のふちを C_HIT_EDGE で(強さ 0.25・0.3 秒・1 秒 2 回まで・動きを減らす設定では出さない)
func _hit_edge() -> void:
	if reduce_motion(): return
	var now := Time.get_ticks_msec() / 1000.0
	_hit_times = _hit_times.filter(func(t): return now - t < 1.0)
	if _hit_times.size() >= T.HIT_EDGE_MAX_PER_SEC: return
	_hit_times.append(now)
	var tw := hit_edge.create_tween()
	tw.tween_method(func(v): hit_edge.a = v; hit_edge.queue_redraw(), T.HIT_EDGE_A, 0.0, T.HIT_EDGE_SEC)

# ---- サーバーのできごとを順に見せる(1 つ EV_MAX 秒以内) ----
func _play_turn(msg: Dictionary) -> void:
	busy = true
	if timed() and seconds_left <= 0.5 and not decided[seat] and _me()["hp"] > 0:     # 時間切れ:決めていない人は決めた札(なし)で動く
		banner.modulate.a = 0.0
		lbl_timer_note.text = tr("時間切れ:決めた札で動く"); _timeout_note = T.TIMEOUT_NOTE_SEC
	plays.clear(); pending.clear(); partner_n = 0
	_refresh()
	Sfx.play(self, "cards_flip")
	for ev in msg["events"]:
		var d := _play_event(ev)
		if d > 0.0: await get_tree().create_timer(minf(d, T.EV_MAX)).timeout
		if not is_inside_tree(): return
	busy = false
	_apply_state_msg(msg)
	if state["result"] == "": _show_banner(tr("ターン %d") % turn)

func _play_event(ev: Dictionary) -> float:
	var ps: Array = state["players"]
	var es: Array = state["enemies"]
	match ev["type"]:
		"move":
			ps[ev["who"]]["pos"] = ev["to"]
			Sfx.play(self, "step")
			_refresh()
			return board.anim_move(ev["who"], ev["to"], T.EV_MOVE)
		"bump":
			for w in ev["who"]: board.anim_bump(w, T.EV_SHORT)
			Sfx.play(self, "bump")
			_log("ぶつかって、その場に")
			return T.EV_SHORT
		"guard":
			ps[ev["who"]]["block"] = ev["block"]
			Sfx.play(self, "kindle")
			board.fx_doll("light", ev["who"])
			_float(board.dolls[ev["who"]].position, tr("守り %d") % ev["block"], T.C_TEXT_GOOD)
			_refresh()
			return T.EV_SHORT
		"shift":
			es[ev["enemy"]]["intent"] = ev.get("intent", [])     # 針子には新しいマスは来ない
			Sfx.play(self, "shine")
			board.fx_tiles("shine", es[ev["enemy"]]["intent"])
			_log(tr("%s が予告をずらした") % tr(_doll_name(ev["who"])))
			_refresh()
			return T.EV_SHORT
		"attack":
			var e: Dictionary = es[ev["enemy"]]
			e["hp"] = maxi(0, e["hp"] - ev["damage"])
			var s := "-%d" % ev["damage"]
			board.anim_attack(ev["who"], ev["enemy"], T.EV_HIT, ev["combo"])
			Sfx.play(self, "combo" if ev["combo"] or ev.get("fray", false) else "sew")
			_float(board.enemies[ev["enemy"]].position, s, T.C_TEXT_WARM, tr("ほつれ ×%d") % Data.FRAY_RATE if ev.get("fray", false) else (tr("連携") if ev["combo"] else ""))
			_refresh()
			return T.EV_HIT
		"enemy_down":
			_log(tr("%s をたおした") % tr(Data.ENEMIES[es[ev["enemy"]]["kind"]]["name"]))
			Sfx.play(self, "enemy_restore")
			return board.anim_enemy_down(ev["enemy"], T.EV_HIT)
		"enemy_attack":
			board.anim_enemy_strike(ev["enemy"], T.EV_HIT)
			board.fx_tiles("enemy_hit", ev.get("tiles", es[ev["enemy"]]["intent"]))   # 当たったマスは結果なので 2 人とも見える
			Sfx.play(self, "enemy_attack")
			var hurt_me := false; var blocked_me := false
			for h in ev["hits"]:
				if h["who"] == seat: hurt_me = h["damage"] > 0; blocked_me = h["damage"] == 0 and h["blocked"] > 0
				var p: Dictionary = ps[h["who"]]
				p["hp"] = maxi(0, p["hp"] - h["damage"])
				p["block"] = maxi(0, p["block"] - h["blocked"])
				board.anim_player_hit(h["who"], false, T.EV_HIT)
				_float(board.dolls[h["who"]].position, "-%d" % h["damage"], T.C_TEXT_BAD, (tr("守り %d") % h["blocked"]) if h["blocked"] > 0 else "")
				if h["who"] == seat and h["damage"] > 0: _hit_edge()
			if hurt_me: Sfx.play(self, "hurt")
			elif blocked_me: Sfx.play(self, "block")
			_refresh()
			return T.EV_HIT
		"player_down":
			_log(tr("%s が倒れた") % tr(_doll_name(ev["who"])))
			Sfx.play(self, "down")
			return board.anim_player_hit(ev["who"], true, T.EV_HIT)
		"intent":
			es[ev["enemy"]]["intent"] = ev.get("tiles", [])
			for k in ["dmg", "aim", "wait", "wind_in"]: if ev.has(k): es[ev["enemy"]][k] = ev[k]
			if ev.has("wind_in"): es[ev["enemy"]]["winding"] = int(ev.get("dmg", 1)) == 0 and Data.ENEMIES[es[ev["enemy"]]["kind"]].has("wind")
			Sfx.play(self, "enemy_warn")
			_refresh()
			return T.EV_SHORT * 0.5
		"skip":
			_log(tr("%s:出せないカード(%s)") % [tr(_doll_name(ev["who"])), ev["why"]])
		"enemy_move":
			es[ev["enemy"]]["pos"] = ev["to"]
			Sfx.play(self, "step")
			_refresh()
			return board.anim_enemy_move(ev["enemy"], es[ev["enemy"]], T.EV_MOVE)
		"push":     # 歯車のマスで流れた(結果なので 2 人とも見える)
			ps[ev["who"]]["pos"] = ev["to"]
			_float(board.dolls[ev["who"]].position, tr("歯車"), T.C_TEXT_SUB)
			_log(tr("%s が歯車で流れた") % tr(_doll_name(ev["who"])))
			_refresh()
			return board.anim_move(ev["who"], ev["to"], T.EV_MOVE)
		"swap":
			_log("入れかわった")
		"heal":
			var gain: int = int(ev["hp"]) - int(ps[ev["who"]]["hp"])
			ps[ev["who"]]["hp"] = ev["hp"]
			_float(board.dolls[ev["who"]].position, "+%d" % gain, T.C_TEXT_GOOD)
			_refresh()
			return T.EV_SHORT
		"clear":
			for e in es:
				e["intent"] = e["intent"].filter(func(t): return not ev.get("tiles", []).has(t))
			Sfx.play(self, "shine")
			board.fx_doll("light", ev["who"])
			_log(tr("%s が まわりの予告を消した") % tr(_doll_name(ev["who"])))
			_refresh()
			return T.EV_SHORT
		"stop":
			_float(board.enemies[ev["enemy"]].position, tr("縫いとめ"), T.C_TEXT_WARM)
			return T.EV_SHORT * 0.5
		"stopped":
			_float(board.enemies[ev["enemy"]].position, tr("動けない"), T.C_TEXT_SUB)
			return T.EV_SHORT * 0.5
		"charge":
			if ev.has("wait"): es[ev["enemy"]]["wait"] = ev["wait"]
			_float(board.enemies[ev["enemy"]].position, tr("ためている"), T.C_TEXT_SUB)
			return T.EV_SHORT * 0.5
		"winding":
			_float(board.enemies[ev["enemy"]].position, tr("ねじを巻いている"), T.C_TEXT_WARM)
			return T.EV_SHORT
		"tail_cut":
			if state.has("tails"):
				for i in state["tails"].size():
					if state["tails"][i] == ev.get("tile"): state["tails"][i] = null
			if state.has("tail_count"): state["tail_count"] = maxi(0, int(state["tail_count"]) - 1)
			_float(board.dolls[ev["who"]].position, tr("しっぽを縫った"), T.C_TEXT_WARM)
			Sfx.play(self, "combo")
			_log(tr("%s が しっぽを縫った") % tr(_doll_name(ev["who"])))
			_refresh()
			return T.EV_HIT
		"untied":
			state["tied"] = false
			_show_banner(tr("王さまが ばらばらに"))
			return T.EV_SHORT
		"gears":
			_show_banner(tr("歯車が広がった"))
			return T.EV_SHORT
		"saved":
			_float(board.dolls[ev["who"]].position, tr("しおりが守った"), T.C_TEXT_GOOD)
			return T.EV_SHORT
	return 0.0

# ---- 勝ち負け・切れた(大きなタロットの札) ----
func _show_result(r: String) -> void:
	var first := result_action == ""
	result_action = r
	if first and auto_input != "": print("[battle %d] AUTO INPUT %s sent=%d fallback=%d" % [seat, auto_input, auto_inputs, auto_fallbacks])
	var show_after := 0.0
	if first: Bgm.stop(self, 0.8)
	if first: show_after = board.restore_colors() if r == "win" else (board.night_falls() if r == "lose" else 0.0)
	if show_after > 0.0: await get_tree().create_timer(show_after).timeout   # 色がもどる所を窓で隠さない
	if not is_inside_tree(): return
	if first and r in ["win", "lose"]: Bgm.play(self, r)
	if first and r == "win" and not Bgm.audible(): Sfx.play(self, "reward")     # BGM があるときは勝ちの曲が代わり
	result_layer.visible = true
	wait_layer.visible = false
	deck_card.visible = false
	match r:
		"win":
			result_card.top.text = "― %s ―" % _stage_text()
			lbl_result.text = tr("勝ち")
			lbl_result_sub.text = tr("色が少しだけ もどった") + "\n" + _down_text() + "\n" + tr("次へ:ごほうびの札を選ぶ")
		"lose":
			result_card.top.text = "― %s ―" % _stage_text()
			lbl_result.text = tr("夜が きた")
			lbl_result_sub.text = tr("2 人とも倒れた。\nランタンの火は まだ小さく残っている") + "\n" + _down_text() + "\n" + tr("もう一度:この章のはじめから")
			var m: ShaderMaterial = view.material     # 色があせて夜に(盤の描き方の数字は変えず、明るさの段だけ下げる)
			if reduce_motion(): m.set_shader_parameter("saturation", 0.2)
			else: create_tween().tween_method(func(v): m.set_shader_parameter("saturation", v), BC.SATURATION, 0.2, 0.8)
		_:
			result_card.top.text = tr("― 糸が きれた ―")
			lbl_result.text = tr("おしまい")
			lbl_result_sub.text = tr("相棒がもどらなかった") if _closed_why == "partner_timeout" else tr("サーバーとの通信が切れた")
	result_card.band.add_theme_color_override("font_color", T.C_INK_BAD if r == "lose" else T.C_INK)
	btn_again.text = tr(_again_word())
	if not reduce_motion():
		result_card.scale = Vector2(0.9, 0.9); result_card.modulate.a = 0.0
		var tw := result_card.create_tween().set_parallel()
		tw.tween_property(result_card, "scale", Vector2.ONE, 0.25)
		tw.tween_property(result_card, "modulate:a", 1.0, 0.25)
	print("[battle %d] RESULT %s" % [seat, r])
	_refresh()

func _down_text() -> String:
	var n := 0
	for e in state["enemies"]: if e["hp"] <= 0: n += 1
	return tr("たおした敵 %d / %d") % [n, state["enemies"].size()]

## 待つ窓(大きな札「まって いる」):わけ + 待つ秒。やめて戻る/まつ
func _show_wait(why: String, sec: float) -> void:
	_wait_until = Time.get_ticks_msec() / 1000.0 + sec
	wait_card.set_meta("why", why)
	wait_card.body.text = _wait_text()
	wait_layer.visible = true

func _wait_text() -> String:
	var left := maxi(0, ceili(_wait_until - Time.get_ticks_msec() / 1000.0))
	return str(wait_card.get_meta("why", "")) + "\n" + tr("あと %d 秒 待ちます。") % left

## 勝ち負けのあと:次へ/もう一度(相棒も押すと同じ部屋で次の "run":ごほうび か 章のはじめの地図)
func press_again() -> void:
	if again_sent: return
	if net == null or not net.has_method("send_again") or _closed_why != "":
		finished.emit("room"); return
	again_sent = true
	Sfx.play(self, "ui_tap")
	net.send_again()
	btn_again.disabled = true
	lbl_result_sub.text = tr("相棒を待っている")
	_log("%sを押した" % _again_word())

func press_title() -> void:
	if net != null and net.has_method("leave") and net.is_open():
		net.leave(); net.close()
	net = null
	finished.emit("title")

## 勝ち負けのあとに相棒が出た・部屋が閉じた → 知らせて部屋の画面へ
func _partner_gone() -> void:
	leave_note = tr("相棒がタイトルへもどった") if _closed_why == "partner_left" else tr("時間が過ぎて部屋が閉じた")
	lbl_result_sub.text = leave_note
	btn_again.disabled = true
	_log(leave_note)
	if net: net.close()
	net = null
	await get_tree().create_timer(T.NOTE_SEC).timeout
	if is_inside_tree(): finished.emit("room")

var _reconnect_at := 0.0
var _reconnect_until := -1.0

func _lost_connection() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _reconnect_until < 0.0:
		_reconnect_until = now + NetData.REJOIN_SECONDS
		_show_wait(tr("サーバーとの つながりが切れました。\nつなぎ直しています…"), NetData.REJOIN_SECONDS)
	if now > _reconnect_until:
		_closed_why = "lost"; _show_result("closed"); return
	if now >= _reconnect_at and net.has_method("open"):
		_reconnect_at = now + 2.0
		net.open(net.url)
		_wait_open_rejoin()

func _wait_open_rejoin() -> void:
	for k in 40:
		await get_tree().create_timer(0.05).timeout
		net.poll()
		if net.is_open():
			net.rejoin(); _reconnect_until = -1.0
			wait_layer.visible = false; _wait_until = -1.0
			_log("つなぎ直した")
			return

# ---- 自動の手(試し):人と同じく、カード → マス → 決定 の順にタップする ----
func _auto_step() -> void:
	if new_layer.visible:
		_auto_busy = true
		await get_tree().create_timer(auto_delay).timeout
		if auto_input == "touch" and new_layer.visible: await _send_touch(btn_new_ok.get_global_rect().get_center())
		elif auto_input == "keys" and new_layer.visible: await _send_key(KEY_ENTER)
		if new_layer.visible: press_new_ok()
		_auto_busy = false
		return
	if not can_choose(): return
	_auto_busy = true
	var plan := AutoPlayer.plan(state, seat, auto_lose)
	for p in plan:
		await get_tree().create_timer(auto_delay).timeout
		if not can_choose(): break
		var hand: Array = _me()["hand"]
		var idx := -1
		for i in hand.size():
			if hand[i] == p["card"] and not _used(i): idx = i; break
		if idx < 0: continue
		await _auto_card(idx)
		if not pending.is_empty() and pending["need"] == "target":
			await _auto_tile(state["enemies"][p["target"]]["pos"])
		if not pending.is_empty() and pending["need"] == "dir":
			await _auto_tile(_planned_pos(seat, plays) + p["dir"])
		if not pending.is_empty() and pending["need"] == "shift_dir":
			await _auto_tile(_intent_center(pending["target"]) + p.get("dir", Vector2i.UP))
		if not pending.is_empty(): press_undo()
	await get_tree().create_timer(auto_delay).timeout
	if can_choose():
		if auto_input == "": press_decide()
		else:
			if auto_input == "touch": await _send_touch(btn_decide.get_global_rect().get_center())
			else: await _send_key(KEY_ENTER)
			if can_choose(): auto_fallbacks += 1; press_decide()
	_auto_busy = false

## 自動の手:札を選ぶ(タッチ = 札のまん中をタッチ・キー = 1〜5)。効かなければ関数で代わりに(数える)
func _auto_card(idx: int) -> void:
	if auto_input == "": tap_card(idx); return
	var before := _order().size() + (0 if pending.is_empty() else 100)
	if auto_input == "touch": await _send_touch(cards[idx].get_global_rect().get_center())
	else: await _send_key(T.KEYS_CARD[idx])
	if _order().size() + (0 if pending.is_empty() else 100) == before and can_choose():
		auto_fallbacks += 1; tap_card(idx)

## 自動の手:マスを決める(タッチ = マスのまん中・キー = 矢印/WASD で枠を動かして Space)
func _auto_tile(t: Vector2i) -> void:
	if auto_input == "": _auto_tap(t); return
	var was := pending.duplicate()
	if auto_input == "touch":
		await _send_touch(tile_center(t))
	else:
		var ch := _choices()
		for k in ch.size() + 1:
			if cursor == t: break
			if pending["need"] == "target":
				await _send_key(KEY_D)
			else:
				var o := _planned_pos(seat, plays) if pending["need"] == "dir" else _intent_center(pending["target"])
				var d := t - o
				await _send_key({Vector2i.UP: KEY_W, Vector2i.DOWN: KEY_S, Vector2i.LEFT: KEY_A, Vector2i.RIGHT: KEY_D}.get(d, KEY_W))
				break
		await _send_key(KEY_SPACE)
	if pending == was and not pending.is_empty():
		auto_fallbacks += 1; _auto_tap(t)

## 画面にタッチを 1 回(指を置いて離す)。マウスのまねでボタンと盤に届く(本物のタッチと同じ道)
func _send_touch(p: Vector2) -> void:
	var wp := get_viewport().get_final_transform() * p
	for down in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = 0; e.position = wp; e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame; await get_tree().process_frame
	auto_inputs += 1

func _send_key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame; await get_tree().process_frame
	auto_inputs += 1

## 画面の点で盤をタップする(本物のタップと同じ道を通す)
func _auto_tap(t: Vector2i) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true
	ev.position = tile_center(t)
	_on_view_input(ev)


# ---- 小さな部品(色・大きさは T の名前だけ) ----

## 上の顔の四角(人形の色の地+頭の丸)。決めたら ✓ の印(字の「決めた」もそえる)
class Face extends Control:
	var c := Color.WHITE
	var check := false
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), BattleTheme.C_BAND)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-3), Color(c, 0.85))
		draw_circle(size * Vector2(0.5, 0.46), size.x * 0.24, BattleTheme.C_PAPER)
		draw_rect(Rect2(size * Vector2(0.38, 0.42), size * Vector2(0.06, 0.06)), BattleTheme.C_INK)
		draw_rect(Rect2(size * Vector2(0.56, 0.42), size * Vector2(0.06, 0.06)), BattleTheme.C_INK)
		draw_rect(Rect2(Vector2.ZERO, size), BattleTheme.C_INK, false, 2.0)
		if check:
			var r := Rect2(size * Vector2(0.55, 0.55), size * 0.5)
			draw_circle(r.get_center(), r.size.x * 0.5, BattleTheme.C_INK)
			draw_polyline(PackedVector2Array([r.position + r.size * Vector2(0.22, 0.52), r.position + r.size * Vector2(0.42, 0.72), r.position + r.size * Vector2(0.78, 0.3)]), BattleTheme.C_TEXT_GOOD, 3.0)

## 棒(HP・残り秒)。k = 0〜1
class Bar extends Control:
	var c := Color.WHITE
	var k := 1.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size).grow(1), BattleTheme.C_INK)
		draw_rect(Rect2(Vector2.ZERO, size), BattleTheme.C_BAR_BG)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(k, 0.0, 1.0), size.y)), c)

## 力のランタン(灯っている = ぬりつぶし・使った = 輪郭だけ。色だけで分けない)
class Lanterns extends Control:
	var lit := 3
	var total := 3
	func _draw() -> void:
		var s := size.y
		for i in total:
			var r := Rect2(Vector2(i * (s + 4), 0), Vector2(s * 0.8, s))
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.3, 0), Vector2(r.size.x * 0.4, r.size.y * 0.15)), BattleTheme.C_TEXT_SUB)
			var body := Rect2(r.position + Vector2(0, r.size.y * 0.2), Vector2(r.size.x, r.size.y * 0.8))
			if i < lit:
				draw_rect(body, BattleTheme.C_TIMER)
				draw_rect(body.grow(-body.size.x * 0.3), BattleTheme.C_PAPER)
			draw_rect(body, BattleTheme.C_TEXT_SUB, false, 2.0)

## 札の上の帯:種類の色+種類の印(足あと・ランタン・光の線・針)+左上の力の丸+右上の選んだ順
class CardTop extends Control:
	var kind := "move"
	var cost := 1
	var order := 0
	var off := false
	func _draw() -> void:
		var a := 0.45 if off else 1.0
		draw_rect(Rect2(Vector2.ZERO, size), Color(BattleTheme.C_KIND.get(kind, BattleTheme.C_BTN), 0.9 * a))
		var r := size.y * 0.4
		var cp := Vector2(r + 3, size.y * 0.5)
		draw_circle(cp, r, Color(BattleTheme.C_PAPER, a)); draw_arc(cp, r, 0, TAU, 20, Color(BattleTheme.C_INK, a), 2.0)
		var f := UiTheme.font()
		var fsz := int(r * 1.3)
		draw_string(f, cp + Vector2(-r, fsz * 0.36), str(cost), HORIZONTAL_ALIGNMENT_CENTER, r * 2, fsz, Color(BattleTheme.C_INK, a))
		var ic := BattleTheme.px(BattleTheme.KIND_ICON_PT)
		draw_kind(self, str(BattleTheme.KIND_ICON.get(kind, "")), Rect2(Vector2(size.x * 0.5 - ic * 0.5, size.y * 0.5 - ic * 0.5), Vector2(ic, ic)), Color(BattleTheme.C_INK, a))
		if order > 0:
			var q := Rect2(Vector2(size.x - r * 2 - 3, size.y * 0.5 - r), Vector2(r * 2, r * 2))
			draw_rect(q, BattleTheme.C_TEXT_WARM); draw_rect(q, BattleTheme.C_INK, false, 2.0)
			draw_string(f, Vector2(q.position.x, q.get_center().y + fsz * 0.36), str(order), HORIZONTAL_ALIGNMENT_CENTER, q.size.x, fsz, BattleTheme.C_INK)

	## 種類の印を r の中に描く(扇の札・相棒の小さな札で同じ形)
	static func draw_kind(ci: CanvasItem, icon: String, r: Rect2, c: Color) -> void:
		var w := r.size.x
		var o := r.position
		match icon:
			"foot":     # 足あと 2 つ
				for p in [Vector2(0.3, 0.62), Vector2(0.68, 0.32)]:
					ci.draw_circle(o + Vector2(w, w) * p, w * 0.17, c)
					ci.draw_circle(o + Vector2(w, w) * (p + Vector2(0.0, -0.24)), w * 0.08, c)
			"lantern":  # ランタン
				ci.draw_rect(Rect2(o + Vector2(w * 0.4, 0), Vector2(w * 0.2, w * 0.14)), c)
				ci.draw_rect(Rect2(o + Vector2(w * 0.2, w * 0.18), Vector2(w * 0.6, w * 0.72)), c, false, maxf(2.0, w * 0.12))
				ci.draw_rect(Rect2(o + Vector2(w * 0.4, w * 0.42), Vector2(w * 0.2, w * 0.26)), c)
			"rays":     # 光の線
				var ctr := o + Vector2(w, w) * 0.5
				ci.draw_circle(ctr, w * 0.14, c)
				for i in 8:
					var d := Vector2.RIGHT.rotated(TAU * i / 8.0)
					ci.draw_line(ctr + d * w * 0.26, ctr + d * w * 0.48, c, maxf(1.5, w * 0.08))
			"needle":   # 針(ななめの線+穴)
				ci.draw_line(o + Vector2(w * 0.12, w * 0.88), o + Vector2(w * 0.82, w * 0.18), c, maxf(2.0, w * 0.12))
				ci.draw_arc(o + Vector2(w * 0.82, w * 0.18), w * 0.12, 0, TAU, 12, c, maxf(1.5, w * 0.07))

## 大きなタロットの札(窓):紙の地・黒い枠・上に小さな題・下の帯に大きな題
class TarotCard extends PanelContainer:
	var top: Label
	var body: Label
	var band: Label
	static func make(_owner: Node, top_text: String, band_text: String) -> TarotCard:
		var c := TarotCard.new()
		var sb := BattleTheme.box(BattleTheme.C_PAPER, BattleTheme.C_INK, BattleTheme.CARD_BORDER_PX, 12.0)
		sb.shadow_color = BattleTheme.C_SHADOW; sb.shadow_size = int(BattleTheme.px(4)); sb.shadow_offset = Vector2(0, BattleTheme.px(3))
		c.add_theme_stylebox_override("panel", sb)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", int(BattleTheme.px(6)))
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(v)
		c.top = BattleTheme.label(top_text, BattleTheme.FS_SMALL_PT, BattleTheme.C_INK_SUB, false)
		c.top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c.top)
		c.body = BattleTheme.label("", BattleTheme.FS_BODY_PT, BattleTheme.C_INK, false)
		c.body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.body.add_theme_constant_override("line_spacing", int(BattleTheme.px(5)))
		v.add_child(c.body)
		var line := ColorRect.new(); line.color = BattleTheme.C_INK; line.custom_minimum_size.y = 2; line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(line)
		c.band = BattleTheme.label(band_text, BattleTheme.FS_HEAD_PT + 5, BattleTheme.C_INK, false)
		c.band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.band.custom_minimum_size.y = BattleTheme.px(BattleTheme.BIG_CARD_BAND_PT) - 12
		c.band.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(c.band)
		return c

## 自分が受けたときの画面のふち(まん中は色をつけない)
class HitEdge extends Control:
	var a := 0.0
	func _draw() -> void:
		if a <= 0.001: return
		var e := minf(size.x, size.y) * BattleTheme.HIT_EDGE_FRAC
		var c0 := Color(BattleTheme.C_HIT_EDGE, a)
		var c1 := Color(BattleTheme.C_HIT_EDGE, 0.0)
		var W := size.x; var H := size.y
		for q in [[Vector2(0, 0), Vector2(W, 0), Vector2(W - e, e), Vector2(e, e)], [Vector2(0, H), Vector2(e, H - e), Vector2(W - e, H - e), Vector2(W, H)],
				[Vector2(0, 0), Vector2(e, e), Vector2(e, H - e), Vector2(0, H)], [Vector2(W, 0), Vector2(W, H), Vector2(W - e, H - e), Vector2(W - e, e)]]:
			draw_polygon(PackedVector2Array(q), PackedColorArray([c0, c0 if q[1].y == q[0].y or q[1].x == q[0].x else c1, c1, c1 if q[3].x != q[0].x and q[3].y != q[0].y else c0]))

## 盤の上の UI(世界の UI):敵の頭の上の HP と次のダメージ(針子だけ数・ねらう人・ほつれ。ともし守りは「?」)/
## 予告のマスの敵ごとの形の印(ともし守りだけ)/自分の立つマスの受けるダメージ/自分の動く先への点線。相棒の札とねらう先は出さない
class WorldUi extends Control:
	var screen: BattleScreen
	var partner_rects: Array = []   # 点検のテストが見る:相棒の札の四角(いつも空)・糸の本数・いちばん小さい字(px)・自分のマスのダメージの字・敵の札の字
	var threads := 0
	var small_px := 0
	var dmg_text := ""
	var tag_texts: Array = []
	func _draw() -> void:
		partner_rects = []; threads = 0; dmg_text = ""; tag_texts = []
		var s := screen
		if s == null or s.state.is_empty() or s.board == null: return
		var f := UiTheme.font()
		var es: Array = s.state["enemies"]
		var sz := s.size
		# パソコン:キー・マウスで選んでいるマスの枠(黒い縁+紙の色。色だけでなく太さで分かる)
		if s.cursor.x >= 0:
			var q: PackedVector2Array = s.board.tile_quad(s.cursor, sz)
			q.append(q[0])
			var cw := BattleTheme.px(BattleTheme.KEY_CURSOR_W_PT)
			draw_polyline(q, BattleTheme.C_INK, cw + 4.0, true)
			draw_polyline(q, BattleTheme.C_KEY_CURSOR, cw, true)
		# 予告のマスの形の印(横 1 列の敵 = 丸・十字の敵 = 四角)。2 体が重なるマスは横に並べる
		var mk := BattleTheme.px(BattleTheme.INTENT_MARK_PT)
		for k in es.size():
			var e: Dictionary = es[k]
			if e["hp"] <= 0: continue
			for t in e["intent"]:
				var both := false
				for k2 in es.size():
					if k2 != k and es[k2]["hp"] > 0 and es[k2]["intent"].has(t): both = true
				var p := s.board.to_screen(BoardView.tile_world(t), sz) + Vector2((mk * 0.7) * (-1 if BattleScreen.mark_of(e) == 0 else 1) if both else 0.0, 0)
				_shape(p, mk, BattleScreen.mark_of(e), BattleScreen.shape_of(e))
		# しっぽのマス(輪)・歯車のマス(矢印)— ともし守りだけに来る。字もそえる(色だけにしない)
		for t in s.state.get("tails", []):
			if t == null: continue
			var p := s.board.to_screen(BoardView.tile_world(t), sz)
			draw_arc(p, mk * 0.95, 0, TAU, 24, BattleTheme.C_INK, 5.0); draw_arc(p, mk * 0.95, 0, TAU, 24, BattleTheme.C_TAG_ME, 3.0)
			_small(p + Vector2(0, mk * 1.3), tr("しっぽ"))
		for g in s.state.get("gears", []):
			var p := s.board.to_screen(BoardView.tile_world(g["pos"]), sz)
			var q := s.board.to_screen(BoardView.tile_world(g["pos"]) + Vector3(g["dir"].x, 0, g["dir"].y) * 0.38, sz)
			draw_line(p, q, BattleTheme.C_INK, 6.0); draw_line(p, q, BattleTheme.C_TAG_MATE, 3.0)
			draw_circle(q, 4.0, BattleTheme.C_TAG_MATE)
			_small(p + Vector2(0, mk * 1.1), tr("歯車"))
		# 敵の頭の上の札:1 行目 形の印・HP/2 行目 次のダメージ(とねらう人)/3 行目 ほつれ(針子だけ)
		var fsz := BattleTheme.fs(BattleTheme.FS_SMALL_PT)
		small_px = fsz
		for k in es.size():
			var e: Dictionary = es[k]
			if e["hp"] <= 0 or k >= s.board.enemies.size(): continue
			var lines := ["HP %d" % e["hp"], s.next_text(e)]
			if s.state.get("fray", -1) == k: lines.append(tr("ほつれ ×%d") % BattleScreen.Data.FRAY_RATE)
			if s.wind_text(e) != "": lines.append(s.wind_text(e))
			tag_texts.append(lines)
			var w := 0.0
			for l in lines: w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x)
			var pad := BattleTheme.px(4)
			var lh := fsz * 1.25
			var h := lh * lines.size() + pad * 0.5
			w += mk + pad * 3
			var c := s.board.to_screen(s.board.enemies[k].position + Vector3(0, 1.0, 0), sz)
			c.y = maxf(c.y, s.timer_bar.position.y + s.timer_bar.size.y + h + BattleTheme.px(4))   # 上の残り秒に重ねない
			var r := Rect2(c - Vector2(w * 0.5, h), Vector2(w, h))
			var m := BattleScreen.mark_of(e)
			draw_rect(r, BattleTheme.C_ENEMY_TAG); draw_rect(r, BattleTheme.C_INTENT[m], false, 2.0)
			_shape(r.position + Vector2(pad + mk * 0.5, lh * 0.5 + pad * 0.25), mk * 0.8, m, BattleScreen.shape_of(e))
			for i in lines.size():
				var col := BattleTheme.C_TEXT if i == 0 else BattleTheme.C_TEXT_WARM
				draw_string(f, r.position + Vector2(pad * 2 + mk, pad * 0.25 + lh * i + lh * 0.5 + fsz * 0.36), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)
		if s.busy or s.state.get("result", "") != "": return
		var me: Dictionary = s.state["players"][s.seat]
		# 自分の動く先・ねらう先への点線(ランタンの色)
		if me["hp"] > 0 and s.seat < s.board.dolls.size():
			_threads(s.board.dolls[s.seat].position, s.seat, s.plays, BattleTheme.C_ME_THREAD)
			# 自分の立つマスが予告なら、受けるダメージの数(数が見えないときは「?」)
			var goal := s._planned_pos(s.seat, s.plays)
			var dmg := s.intent_damage_at(goal)
			if dmg != 0:
				var big := BattleTheme.fs(BattleTheme.FS_CONTROL_PT)
				var txt := "-%d" % dmg if dmg > 0 else "-?"
				dmg_text = txt
				var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + BattleTheme.px(8)
				var p := s.board.to_screen(BoardView.tile_world(goal) + Vector3(-0.42, 0, 0.3), sz)
				var r := Rect2(p - Vector2(tw, big * 1.3 * 0.5), Vector2(tw, big * 1.3))
				draw_rect(r, BattleTheme.C_DMG_TAG); draw_rect(r, BattleTheme.C_INK, false, 2.0)
				draw_string(f, Vector2(r.position.x, r.get_center().y + big * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, big, BattleTheme.C_TEXT_HI)

	func _small(p: Vector2, txt: String) -> void:
		var f := UiTheme.font()
		var fsz := BattleTheme.fs(BattleTheme.FS_SMALL_PT)
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + 6.0
		var r := Rect2(p - Vector2(w * 0.5, 0), Vector2(w, fsz * 1.2))
		draw_rect(r, BattleTheme.C_ENEMY_TAG)
		draw_string(f, Vector2(r.position.x, r.position.y + fsz * 0.95), txt, HORIZONTAL_ALIGNMENT_CENTER, w, fsz, BattleTheme.C_TEXT)

	## 敵の形の印(shape:丸・四角・三角・ひし形・星・六角)+ 中の線(k:0 = しま「/」・1 = 格子「#」。盤の予告の模様と同じ)。予告の色+黒い縁
	func _shape(p: Vector2, d: float, k: int, shape := "") -> void:
		var c: Color = BattleTheme.C_INTENT[k].lightened(0.25)
		var ink := BattleTheme.C_INK
		var lw := maxf(1.5, d * 0.1)
		if shape == "": shape = "circle" if BattleTheme.INTENT_SHAPE[k] == "circle" else "square"
		if shape in ["triangle", "diamond", "star", "hex"]:
			var pts := PackedVector2Array()
			var n: int = {"triangle": 3, "diamond": 4, "star": 10, "hex": 6}[shape]
			for i in n:
				var a := -PI * 0.5 + TAU * i / n
				var r := d * 0.55 * (0.5 if shape == "star" and i % 2 == 1 else 1.0)
				pts.append(p + Vector2(cos(a), sin(a)) * r)
			var big := PackedVector2Array()
			for q in pts: big.append(p + (q - p) * 1.25)
			draw_colored_polygon(big, ink); draw_colored_polygon(pts, c)
			var o := Vector2(d, -d) * 0.15 if k == 0 else Vector2(d * 0.18, 0)
			draw_line(p - o, p + o, ink, lw)
			if k == 1: draw_line(p - Vector2(0, d * 0.18), p + Vector2(0, d * 0.18), ink, lw)
		elif shape == "circle":
			draw_circle(p, d * 0.5 + 2, ink); draw_circle(p, d * 0.5 - 1, c)
			var o := Vector2(d, -d) * 0.2
			draw_line(p - o, p + o, ink, lw)
			if k == 1: draw_line(p - Vector2(d, d) * 0.2, p + Vector2(d, d) * 0.2, ink, lw)
		else:
			var r := Rect2(p - Vector2(d, d) * 0.45, Vector2(d, d) * 0.9)
			draw_rect(r.grow(2), ink); draw_rect(r.grow(-1), c)
			for f in [1.0 / 3.0, 2.0 / 3.0]:
				draw_line(Vector2(r.position.x + r.size.x * f, r.position.y + 1), Vector2(r.position.x + r.size.x * f, r.end.y - 1), ink, lw)
				draw_line(Vector2(r.position.x + 1, r.position.y + r.size.y * f), Vector2(r.end.x - 1, r.position.y + r.size.y * f), ink, lw)

	## 人形から、出す札のねらう先へ点線(歩く → 動く先・縫う → 敵・照らす → ずらす予告)
	func _threads(from: Vector3, who: int, ps: Array, c: Color) -> void:
		var s := screen
		var sz := s.size
		var a := s.board.to_screen(from + Vector3(0, 0.6, 0), sz)
		var goal := s._planned_pos(who, ps)
		if goal != s.state["players"][who]["pos"]:
			_dotted(a, s.board.to_screen(BoardView.tile_world(goal), sz), c)
		for p in ps:
			var kind: String = BattleScreen.Data.card(p["card"])["kind"]
			if not p.has("target") or not (p["target"] is int) or p["target"] >= s.state["enemies"].size(): continue
			if kind == "attack" and p["target"] < s.board.enemies.size():
				_dotted(a, s.board.to_screen(s.board.enemies[p["target"]].position + Vector3(0, 0.5, 0), sz), c)
			elif kind == "shift":
				_dotted(a, s.board.to_screen(BoardView.tile_world(s._intent_center(p["target"])), sz), c)

	func _dotted(a: Vector2, b: Vector2, c: Color) -> void:
		threads += 1
		var dot := BattleTheme.px(BattleTheme.THREAD_DOT_PT)
		var step := dot + BattleTheme.px(BattleTheme.THREAD_GAP_PT)
		var L := a.distance_to(b)
		var d := (b - a) / maxf(L, 1.0)
		var t := 0.0
		while t < L:
			draw_rect(Rect2(a + d * t - Vector2(dot, dot) * 0.5 - Vector2(1, 1), Vector2(dot + 2, dot + 2)), BattleTheme.C_INK)
			draw_rect(Rect2(a + d * t - Vector2(dot, dot) * 0.5, Vector2(dot, dot)), c)
			t += step

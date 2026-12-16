extends Control
class_name RoomScreen
## 部屋の画面。タイトルの「部屋を作る」「部屋に入る」・招待のリンク(?room=1234)のあと。作者の決定(2026-12-14・15):
##   別の画面にせず、タイトルの延長(背景の 3D の世界・題字・曲の上・over_title)。タイトルから直接 作る/入る(あいだの選ぶ画面は無い)。
## 流れ:start_as = "create" → つなぐ → 待ち合い(LOBBY)/"join" → 数字のパッド(KEYPAD)→ つなぐ → 待ち合い/"link" → つなぐ → 待ち合い。
## 待ち合い:あいことばを大きく・招待のリンクをコピー(ブラウザ版)・自分の人形の見た目を 4 種から選ぶ(相棒の選びも見える)・
##   1 ターンの秒(作った人だけ)・2 人そろったら作った人の「スタート」(入った人は「待っている」)。"run" が来たら started。
##   2 人のセーブ(scripts/pair_save.gd):2 人の印が分かったら この 2 人の続きをサーバーへ出す → 続きがあれば作った人に「つづきから」
##   (スタートは「はじめから」になる)。つづきからは ランタ/ツムギ が前と同じ人になるよう、サーバーが席を入れかえることがある("room" が また来る)。
## うまくいかない(作る・リンク):back_requested(知らせ)でタイトルへ。数字で入るときは パッドのまま知らせを出す。
## つなぐ先は net/net_client.gd の server_url()。色・大きさは scripts/ui/battle_theme.gd(T)。

signal started(net, seat: int, msg: Dictionary)
signal back_requested(note: String)

const T := preload("res://scripts/ui/battle_theme.gd")
const C := preload("res://scripts/battle/board_config.gd")
const NetClient := preload("res://net/net_client.gd")
const NetData := preload("res://net/net_data.gd")
const Data := preload("res://rules/data/battle_data.gd")
const Setup := preload("res://rules/battle_setup.gd")

enum Mode { KEYPAD, CONNECTING, LOBBY }

## 試し:ネイティブでも招待のリンクのボタンを出す(ページの URL のかわり。撮る・点検するとき)
static var test_page := ""

var mode := Mode.KEYPAD
var start_as := "create"   # "create" / "join" / "link"(招待のリンク。link_code に入る)
var link_code := ""
var net = null
var url := ""
var digits := ""
var _want := ""            # つながったら送る:"create" / "join"
var _last_want := ""
var _open_deadline := 0.0
var _wake_until := 0.0     # ここまでは、つながらなくても「サーバーを起こしています」でつなぎ直す(net_data.gd の WAKE_SECONDS)
var _wake_from := -1.0     # 起こしはじめた秒(-1 = まだ)
var _retry_at := 0.0
var auto := ""             # 試し:"create"(相棒が来たらスタートを押す)/"join"(あいことばを打つ)/"link"
var auto_code_file := ""   # 試し:作った人があいことばを書く・入る人が読むファイル("js" = ページの window.autoCode)
var first_notice := ""
var over_title := false    # タイトルの背景(BootAmbience)の上に出す:下地を塗らず、うす暗い幕だけ(main.gd が決める)

# 待ち合いの今(サーバーの "lobby")
var seat := -1
var here := [false, false]
var looks := [0, 0]
var lobby_seconds := Data.TURN_SECONDS
var marks := ["", ""]      # 2 人の端末の印(サーバーの "lobby")
var resume = null          # 2 人の続き {chapter, at}(null = 無い)
var _offered := ""         # 続きを出した組(同じ組に 2 回 出さない)

var title: Label
var notice: Label
var sub: Label
var veil: ColorRect
var code_row: HBoxContainer
var digit_boxes: Array[Label] = []
var keypad: GridContainer
var keys: Array[Button] = []
var btn_enter: Button; var btn_del: Button; var btn_back: Button
var lbl_server: Label
var btn_link: Button       # 招待のリンクをコピー(ブラウザ版だけ)
var lbl_link: Label        # コピーしたリンク(コピーできなかったときも読める)
var look_head: Label
var look_row: HBoxContainer      # ◀ 大きな絵 ▶
var look_prev: Button
var look_next: Button
var look_big: TextureRect
var mate_box: VBoxContainer      # 相棒の小さな絵と字(大きな絵の左)
var mate_l: Label
var mate_pic: TextureRect
var turn_row: HBoxContainer
var turn_btns := {}        # 秒 → Button(作った人だけ)
var btn_start: Button
var btn_resume: Button     # 「つづきから」(作った人・2 人の続きがあるとき)
var wait_l: Label          # 入った人:「作った人のスタートを待っている」

func _ready() -> void:
	url = NetClient.server_url()
	veil = ColorRect.new(); veil.color = T.C_ROOM_VEIL if over_title else T.C_SCREEN_BG
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	title = T.label("", T.FS_HEAD_PT, T.C_TEXT_HI)
	add_child(title)
	sub = _wrap(T.label("", T.FS_BODY_PT, T.C_TEXT_SUB))
	notice = _wrap(T.label("", T.FS_BODY_PT, T.C_TEXT_BAD))
	code_row = HBoxContainer.new(); code_row.add_theme_constant_override("separation", int(T.px(8)))
	add_child(code_row)
	for i in NetData.CODE_DIGITS:
		var l := T.label("", T.FS_BIG_PT, T.C_TEXT_HI, false)
		l.custom_minimum_size = Vector2(T.px(T.DIGIT_BOX_PT.x), T.px(T.DIGIT_BOX_PT.y))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_stylebox_override("normal", T.box(T.C_PANEL, T.C_PANEL_BORDER, 2, 0))
		code_row.add_child(l); digit_boxes.append(l)
	keypad = GridContainer.new(); keypad.columns = 3
	keypad.add_theme_constant_override("h_separation", int(T.px(T.KEY_GAP_PT)))
	keypad.add_theme_constant_override("v_separation", int(T.px(T.KEY_GAP_PT)))
	add_child(keypad)
	for n in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "消す", "0", "入る"]:
		var b := T.button(n, Vector2(T.KEY_PT * 1.25, T.KEY_PT), n == "入る")
		if n.is_valid_int():
			b.add_theme_font_size_override("font_size", int(T.px(T.FS_HEAD_PT + 3)))
			b.pressed.connect(press_digit.bind(n))
			keys.append(b)
		elif n == "消す":
			b.pressed.connect(press_delete); btn_del = b
		else:
			b.pressed.connect(press_enter); btn_enter = b
		keypad.add_child(b)
	btn_back = T.keyable(T.button("もどる", Vector2(T.TAP_PT * 2, T.TAP_PT)))
	btn_back.pressed.connect(press_back)
	add_child(btn_back)
	lbl_server = T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB)     # つなぐ先(つながらないときだけ出す)
	add_child(lbl_server)
	_build_lobby()
	get_viewport().size_changed.connect(_layout)
	notice.text = first_notice
	match start_as:
		"join": _set_mode(Mode.KEYPAD)
		"link": digits = link_code; _show_digits(digits); _connect("join")
		_: _connect("create")
	if auto == "join": _auto_join.call_deferred()

func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	return l

## 待ち合いの部品:招待のリンク・見た目の 4 枚の板・相棒の選び・1 ターンの秒・スタート
func _build_lobby() -> void:
	btn_link = T.keyable(T.button("招待のリンクをコピー", T.LINK_BTN_PT))
	btn_link.pressed.connect(press_copy_link)
	add_child(btn_link)
	lbl_link = _wrap(T.label("", T.FS_SMALL_PT, T.C_TEXT_SUB))
	look_head = T.label("自分の見た目", T.FS_BODY_PT, T.C_TEXT)
	add_child(look_head)
	look_row = HBoxContainer.new(); look_row.add_theme_constant_override("separation", int(T.px(T.TAP_GAP_PT)))
	look_row.alignment = BoxContainer.ALIGNMENT_END
	add_child(look_row)
	# 左:相棒の選んだ見た目(小さな絵と字)
	mate_box = VBoxContainer.new(); mate_box.alignment = BoxContainer.ALIGNMENT_CENTER
	mate_box.custom_minimum_size.x = T.px(T.LOOK_MATE_W_PT)
	mate_pic = TextureRect.new(); mate_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mate_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mate_pic.custom_minimum_size = Vector2(T.px(T.LOOK_MATE_PT.x), T.px(T.LOOK_MATE_PT.y))
	mate_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mate_box.add_child(mate_pic)
	mate_l = T.label("", T.FS_SMALL_PT, T.C_PARTNER)
	mate_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mate_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mate_l.custom_minimum_size.x = T.px(T.LOOK_MATE_W_PT)
	mate_box.add_child(mate_l)
	look_row.add_child(mate_box)
	# ◀ 大きな絵 ▶(1 体ずつ。押すとすぐ相棒にも届く)
	look_prev = T.keyable(T.button("◀", T.LOOK_ARROW_PT)); look_prev.pressed.connect(press_look_step.bind(-1))
	look_prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	look_row.add_child(look_prev)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", T.box(T.C_LOOK_BG, T.C_LOOK_BORDER, 3, 2.0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	look_big = TextureRect.new(); look_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	look_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	look_big.custom_minimum_size = Vector2(T.px(T.LOOK_BIG_PT.x), T.px(T.LOOK_BIG_PT.y))
	look_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(look_big)
	look_row.add_child(frame)
	look_next = T.keyable(T.button("▶", T.LOOK_ARROW_PT)); look_next.pressed.connect(press_look_step.bind(1))
	look_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	look_row.add_child(look_next)
	look_prev.focus_neighbor_right = look_prev.get_path_to(look_next); look_next.focus_neighbor_left = look_next.get_path_to(look_prev)
	turn_row = HBoxContainer.new(); turn_row.add_theme_constant_override("separation", int(T.px(T.TAP_GAP_PT)))
	turn_row.alignment = BoxContainer.ALIGNMENT_END
	var tl := T.label("1 ターン", T.FS_BODY_PT, T.C_TEXT_SUB)
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turn_row.add_child(tl)
	for t in Data.TURN_SECONDS_CHOICES:
		var tb := T.keyable(T.button(tr("%d 秒") % t, T.TURN_SEG_PT))
		tb.pressed.connect(press_turn.bind(t))
		turn_row.add_child(tb); turn_btns[t] = tb
	add_child(turn_row)
	btn_start = T.keyable(T.button("スタート", T.ROOM_BTN_PT, true))
	btn_start.pressed.connect(press_start)
	add_child(btn_start)
	btn_resume = T.keyable(T.button("つづきから(1 章)", T.ROOM_BTN_PT, true))
	btn_resume.pressed.connect(press_resume)
	add_child(btn_resume)
	wait_l = T.label("", T.FS_BODY_PT, T.C_TEXT)      # 2 行(折り返さない:折り返すと高さが先に決まって上へずれる)
	add_child(wait_l)
	wait_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _layout() -> void:
	var W := get_viewport_rect().size.x
	var H := get_viewport_rect().size.y
	size = Vector2(W, H)
	var side := T.side_px()
	var port := T.is_portrait()
	var top := T.px(T.ROOM_TOP_PT) + T.top_px()
	if port: top = maxf(top, H * T.ROOM_PORTRAIT_TOP_K)   # 縦持ち:上のまん中に よけた題字の下から
	var bottom := H - T.bottom_px()
	var R := W - side
	title.position = Vector2(side, top); title.size = Vector2(W * 0.5, T.px(T.FS_HEAD_PT * 1.6))
	btn_back.size = btn_back.custom_minimum_size
	btn_back.position = Vector2(side, bottom - btn_back.size.y)
	lbl_server.position = Vector2(btn_back.position.x + btn_back.size.x + T.px(16), bottom - T.px(T.FS_SMALL_PT * 1.8))
	lbl_server.size = Vector2(W * 0.4, T.px(T.FS_SMALL_PT * 1.6))
	lbl_server.visible = notice.text != "" and mode != Mode.LOBBY
	keypad.reset_size()
	var ks := keypad.get_combined_minimum_size()
	keypad.size = ks
	keypad.position = Vector2(R - ks.x, bottom - ks.y)     # 数字のボタン:右の親指のところ(右下)
	if port: keypad.position = Vector2(W * 0.5 - ks.x * 0.5, btn_back.position.y - T.px(T.TAP_GAP_PT * 2) - ks.y)   # 縦持ち:下のまん中(「やめる」の上)
	code_row.reset_size()
	var cs := code_row.get_combined_minimum_size()
	code_row.size = cs
	var gap := T.px(T.ROOM_GAP_PT)
	if mode == Mode.LOBBY:
		_layout_lobby(side, top, bottom, R, cs, gap)
		return
	var left_w := (keypad.position.x if mode == Mode.KEYPAD and not port else R) - side - T.px(24)
	code_row.position = Vector2(side + maxf(0.0, (left_w - cs.x) * 0.5), H * 0.30)
	if port: code_row.position.y = minf(H * 0.22, keypad.position.y - cs.y - T.px(140))
	sub.position = Vector2(side, code_row.position.y + cs.y + T.px(16)); sub.size = Vector2(left_w, T.px(60))
	notice.position = Vector2(side, sub.position.y + T.px(56)); notice.size = Vector2(left_w, T.px(60))
	if mode == Mode.CONNECTING:
		sub.position.y = title.position.y + T.px(48)
		notice.position.y = sub.position.y + T.px(64)

## 待ち合い:左 = あいことば(大きく)・伝え方・招待のリンク/右 = 自分の見た目の 4 枚・相棒の選び・1 ターンの秒・スタート(右下の親指)
func _layout_lobby(side: float, top: float, bottom: float, R: float, cs: Vector2, gap: float) -> void:
	var y := top + T.px(T.FS_HEAD_PT * 1.6) + gap
	code_row.position = Vector2(side, y)
	sub.position = Vector2(side, y + cs.y + T.px(6)); sub.size = Vector2(cs.x + T.px(40), T.px(T.FS_BODY_PT * 1.5))
	var ly := sub.position.y + sub.size.y + T.px(6)
	btn_link.size = btn_link.custom_minimum_size
	btn_link.position = Vector2(side, ly)
	lbl_link.position = Vector2(side, ly + btn_link.size.y + T.px(4)); lbl_link.size = Vector2(cs.x + T.px(60), T.px(T.FS_SMALL_PT * 3.2))
	notice.position = Vector2(side, (btn_link.position.y + btn_link.size.y if btn_link.visible else ly) + T.px(4))
	notice.size = Vector2(cs.x + T.px(60), T.px(60))
	# 右:スタート(右下)→ その上に 1 ターンの秒 → 見た目の板(上)・相棒
	btn_start.size = btn_start.custom_minimum_size
	btn_start.position = Vector2(R - btn_start.size.x, bottom - btn_start.size.y)
	btn_resume.size = btn_resume.custom_minimum_size
	btn_resume.position = Vector2(btn_start.position.x - gap - btn_resume.size.x, btn_start.position.y)
	wait_l.reset_size()
	wait_l.size = Vector2(maxf(wait_l.get_combined_minimum_size().x, btn_start.size.x), maxf(wait_l.get_combined_minimum_size().y, btn_start.size.y))
	wait_l.position = Vector2(R - wait_l.size.x, bottom - wait_l.size.y)
	wait_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	turn_row.reset_size()
	var ts := turn_row.get_combined_minimum_size()
	turn_row.size = ts
	turn_row.position = Vector2(R - ts.x, btn_start.position.y - gap - ts.y)
	look_row.reset_size()
	var rs := look_row.get_combined_minimum_size()
	look_row.size = rs
	var lx := R - rs.x
	look_head.position = Vector2(lx, top); look_head.size = Vector2(rs.x, T.px(T.FS_BODY_PT * 1.6))
	look_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	look_row.position = Vector2(lx, look_head.position.y + look_head.size.y)
	if T.is_portrait():   # 縦持ち:見た目の板は あいことばと招待のリンクの下のまん中・1 ターンの秒はその下
		var W := size.x
		var below := maxf(notice.position.y + (notice.size.y if notice.text != "" else 0.0), lbl_link.position.y + lbl_link.size.y) + gap * 2.0
		look_head.position = Vector2(W * 0.5 - rs.x * 0.5, below)
		look_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		look_row.position = Vector2(W * 0.5 - rs.x * 0.5, look_head.position.y + look_head.size.y)
		turn_row.position = Vector2(W * 0.5 - ts.x * 0.5, look_row.position.y + rs.y + gap)

## 押せる物の一覧(点検のテストが使う)
func tappables() -> Array:
	var out := [btn_back]
	for c in [keypad, btn_link, btn_resume, btn_start]:
		if not c.visible: continue
		if c == keypad: out.append_array(keypad.get_children())
		else: out.append(c)
	if look_row.visible: out.append_array([look_prev, look_next])
	if turn_row.visible: out.append_array(turn_btns.values())
	return out

func _set_mode(m: Mode) -> void:
	WebBusy.show(m == Mode.CONNECTING)     # つないでいる間は右下に回るマーク
	mode = m
	if over_title: veil.color = T.C_ROOM_VEIL_DEEP if m in [Mode.KEYPAD, Mode.LOBBY] else T.C_ROOM_VEIL
	T.ink_outline(self)
	var big := m == Mode.LOBBY
	for l in digit_boxes:     # あいことばの箱:打つときはふつう、待ち合い(相棒に伝える)は大きく
		var bs: Vector2 = T.CODE_BOX_PT if big else T.DIGIT_BOX_PT
		l.custom_minimum_size = Vector2(T.px(bs.x), T.px(bs.y)); l.size = l.custom_minimum_size
		l.set_meta("fs_pt", T.FS_CODE_PT if big else T.FS_BIG_PT)
		l.add_theme_font_size_override("font_size", T.fs(T.FS_CODE_PT if big else T.FS_BIG_PT))
	keypad.visible = m == Mode.KEYPAD
	code_row.visible = m != Mode.CONNECTING
	for c in [look_head, look_row, lbl_link]: c.visible = m == Mode.LOBBY
	btn_link.visible = m == Mode.LOBBY and invite_url() != ""
	btn_back.text = tr("やめる") if m == Mode.LOBBY else tr("もどる")
	lbl_server.text = tr("サーバー %s") % url
	match m:
		Mode.KEYPAD:
			print("[room] keypad")
			title.text = tr("部屋に入る")
			sub.text = tr("相棒から聞いた 4 けたの数字")
			if Device.pc(): sub.text += "\n" + tr("キーボードの数字でも打てる(Backspace 消す・Enter 入る)")
			_show_digits(digits)
		Mode.CONNECTING:
			title.text = tr("つないでいる…")
			sub.text = ""
		Mode.LOBBY:
			if Device.pc(): btn_back.grab_focus.call_deferred()
	_refresh_keys()
	_refresh_lobby()
	_layout()

## 待ち合いの今を出す(だれがいるか・2 人の見た目・秒・スタート)
func _refresh_lobby() -> void:
	var on := mode == Mode.LOBBY
	var host := seat == 0
	var both: bool = here[0] and here[1]
	turn_row.visible = on and host
	btn_start.visible = on and host
	btn_resume.visible = on and host and resume != null
	wait_l.visible = on and not host
	if not on: return
	title.text = tr("部屋を作った") if host else tr("部屋に入った")
	var mine: String = Setup.DOLL_ORDER[seat]
	var mate: String = Setup.DOLL_ORDER[1 - seat]
	look_big.texture = look_texture(mine, looks[seat])
	var nm: String = tr(Data.DOLLS[mine]["name"]) if Data.DOLLS[mine].has("name") else ""
	look_head.text = (tr("自分の見た目(%s)") % nm if nm != "" else tr("自分の見た目")) + "  %d / %d" % [looks[seat] + 1, NetData.LOOK_COUNT]
	var mate_here: bool = here[1 - seat]
	mate_pic.texture = look_texture(mate, looks[1 - seat]) if mate_here else null
	mate_l.text = tr("相棒の見た目") if mate_here else tr("相棒を待っている…")
	for t in turn_btns: T.set_selected(turn_btns[t], t == lobby_seconds)
	btn_start.disabled = not both
	btn_start.text = tr("はじめから") if resume != null else tr("スタート")
	btn_resume.disabled = not both
	sub.text = tr("この あいことば を相棒に伝える") if host else tr("部屋のあいことば")
	wait_l.text = tr("作った人の「スタート」を待っている") + "\n" + tr("1 ターン %d 秒(2 章から)") % lobby_seconds
	if resume != null:
		btn_resume.text = tr("つづきから(%d 章)") % int(resume.get("chapter", 1))
		if not host: wait_l.text = tr("作った人が「つづきから」か") + "\n" + tr("「はじめから」を選ぶのを待っている")

## 見た目の小さな絵(tools/bake_looks.gd が作る assets/ui/looks/<key>.png)。無ければ null
static func look_texture(doll: String, look: int) -> Texture2D:
	var p := "res://assets/ui/looks/%s.png" % C.doll_key(doll, look)
	return load(p) if ResourceLoader.exists(p) else null

## 部屋を作るときの 1 ターンの秒(設定に覚える。選べない古い値は TURN_SECONDS)。1 章は練習で時間なし
static func turn_seconds() -> int:
	var t := int(Gfx.settings.get("turn_seconds", Data.TURN_SECONDS))
	return t if Data.TURN_SECONDS_CHOICES.has(t) else Data.TURN_SECONDS

## 招待のリンク(ブラウザ版だけ):このページの URL + ?room=あいことば(つなぐ先が既定でなければ &server=)。ネイティブは ""
func invite_url() -> String:
	if net == null or str(net.code) == "": return ""
	var page = test_page
	if OS.has_feature("web"): page = JavaScriptBridge.eval("location.origin + location.pathname", true)
	if str(page) == "": return ""
	return NetClient.invite_link(str(page), str(net.code), url)

func _show_digits(s: String) -> void:
	for i in digit_boxes.size():
		digit_boxes[i].text = s[i] if i < s.length() else ""

func _refresh_keys() -> void:
	var full := digits.length() >= NetData.CODE_DIGITS
	for b in keys: b.disabled = full
	btn_del.disabled = digits.is_empty()
	btn_enter.disabled = not full

# ---- 押す ----
func press_digit(n: String) -> void:
	if digits.length() >= NetData.CODE_DIGITS: return
	digits += n
	Sfx.play(self, "ui_tap")
	_show_digits(digits); _refresh_keys()

func press_delete() -> void:
	if digits.is_empty(): return
	digits = digits.substr(0, maxi(0, digits.length() - 1))
	Sfx.play(self, "ui_back")
	_show_digits(digits); _refresh_keys()

func press_enter() -> void:
	if digits.length() < NetData.CODE_DIGITS: return
	Sfx.play(self, "card_decide")
	notice.text = ""
	_connect("join")

## もどる(打つ・つなぐ)/やめる(待ち合い):部屋を出て タイトルへ
func press_back() -> void:
	Sfx.play(self, "ui_back")
	if net != null and mode == Mode.LOBBY: net.leave()
	_close()
	back_requested.emit("")

## 見た目を選ぶ(覚えておき、次の部屋も同じ)→ 相棒にも届く
func press_look(i: int) -> void:
	if mode != Mode.LOBBY: return
	Sfx.play(self, "ui_tap")
	looks[seat] = i
	DollLook.put(Setup.DOLL_ORDER[seat], i)
	if net != null: net.send_lobby(i)
	_refresh_lobby()

## ◀ ▶:見た目を 1 つ前・次へ(はしは ぐるっと回る)
func press_look_step(d: int) -> void:
	if seat < 0: return
	press_look(posmod(int(looks[seat]) + d, NetData.LOOK_COUNT))

## 1 ターンの秒(作った人だけ。覚えておき、次に作るときもこの秒)
func press_turn(t: int) -> void:
	if mode != Mode.LOBBY or seat != 0: return
	Sfx.play(self, "ui_tap")
	Gfx.set_value("turn_seconds", t, get_tree())
	lobby_seconds = t
	if net != null: net.send_lobby(-1, t)
	_refresh_lobby()

func press_start() -> void:
	if mode != Mode.LOBBY or seat != 0 or not (here[0] and here[1]) or net == null: return
	Sfx.play(self, "card_decide")
	btn_start.disabled = true; btn_resume.disabled = true
	net.send_begin()

## 「つづきから」:2 人のセーブの続きの場面から(サーバーが新しいほうの続きを使う)
func press_resume() -> void:
	if mode != Mode.LOBBY or seat != 0 or not (here[0] and here[1]) or net == null or resume == null: return
	Sfx.play(self, "card_decide")
	btn_start.disabled = true; btn_resume.disabled = true
	net.send_begin(true)

## 招待のリンクをコピー(ブラウザ版:navigator.clipboard。押した手の中で書く)。下にリンクも出す(コピーできない端末でも読める)
func press_copy_link() -> void:
	var link := invite_url()
	if link == "": return
	Sfx.play(self, "ui_tap")
	DisplayServer.clipboard_set(link)
	lbl_link.text = tr("コピーした。相棒に送る") + "\n" + link
	print("[room] invite ", link)

## パソコン:あいことばはキーボードの数字でも打てる(上の段・テンキー)。Backspace で消す・Enter で入る
func _unhandled_input(e: InputEvent) -> void:
	if mode != Mode.KEYPAD or not (e is InputEventKey) or not e.pressed or e.echo: return
	var k: int = e.physical_keycode
	if k >= KEY_0 and k <= KEY_9: press_digit(str(k - KEY_0))
	elif k >= KEY_KP_0 and k <= KEY_KP_9: press_digit(str(k - KEY_KP_0))
	elif k == KEY_BACKSPACE: press_delete()
	elif k in [KEY_ENTER, KEY_KP_ENTER]: press_enter()
	else: return
	get_viewport().set_input_as_handled()

# ---- つなぐ ----
func _connect(what: String) -> void:
	_close()
	_want = what
	net = NetClient.new()
	var err: Error = net.open(url)
	if err != OK:
		_fail(tr("サーバーのアドレスがおかしい(%s)") % url); return
	_open_deadline = Time.get_ticks_msec() / 1000.0 + NetData.HANDSHAKE_SECONDS
	_wake_until = Time.get_ticks_msec() / 1000.0 + NetData.WAKE_SECONDS
	_wake_from = -1.0
	_set_mode(Mode.CONNECTING)

## つながらない:無料のサーバーはねむっていることがある(起きるまで 1 分ほど)。WAKE_SECONDS まではつなぎ直しを続ける
func _keep_waking(now: float) -> void:
	if _wake_from < 0.0:
		_wake_from = now; _retry_at = now
		print("[room] サーバーを起こしている ", url)
	sub.text = tr("サーバーを起こしています(1 分ほど)") + "\n" + tr("しばらく だれも遊ばないと サーバーは ねむる。起きたら自動でつながる") \
		+ "  " + tr("%d 秒") % int(now - _wake_from)
	if now >= _retry_at and (net.is_closed() or now > _open_deadline):
		net.close()
		net.open(url)
		_open_deadline = now + NetData.WAKE_TRY_SECONDS
		_retry_at = now + NetData.WAKE_RETRY_SECONDS

func _close() -> void:
	WebBusy.show(false)
	if net != null: net.close()
	net = null; _want = ""

## うまくいかない:数字で入るときはパッドのまま知らせ。作る・リンク・待ち合いのあとはタイトルへ(知らせはタイトルに出る)
func _fail(why: String) -> void:
	_close()
	print("[room] ", why)
	if start_as == "join" and mode != Mode.LOBBY:
		notice.text = why
		_set_mode(Mode.KEYPAD)
		return
	notice.text = why
	back_requested.emit(why)

func _process(_dt: float) -> void:
	if net == null: return
	var msgs: Array = net.poll()
	var now := Time.get_ticks_msec() / 1000.0
	if _want != "" and net.is_open():
		_last_want = _want
		if _want == "create": net.create_room(turn_seconds(), DollLook.of(Setup.DOLL_ORDER[0]), Nest.me())
		else: net.join_room(digits, DollLook.of(Setup.DOLL_ORDER[1]), Nest.me())
		if _wake_from >= 0.0: print("[room] サーバーが起きた(%d 秒)" % int(now - _wake_from))
		_wake_from = -1.0
		_want = ""
	elif _want != "" and now < _wake_until and (_wake_from >= 0.0 or net.is_closed() or now > _open_deadline):
		_keep_waking(now)
	elif _want != "" and (net.is_closed() or now > _open_deadline):
		_last_want = _want
		_fail(tr("サーバーにつながらない。少し待ってもう一度")); return
	for msg in msgs:
		match msg["t"]:
			"room":
				seat = int(net.seat)
				_show_digits(net.code)
				print("[room] code ", net.code, " seat ", net.seat)
				if auto_code_file != "" and _last_want == "create":
					var f := FileAccess.open(auto_code_file, FileAccess.WRITE)
					if f: f.store_string(net.code); f.close()
			"lobby":
				on_lobby(msg)
			"start", "run":     # 作った人がスタートを押した(1 章の地図から)
				Sfx.play(self, "partner_decide")
				var n = net
				net = null
				started.emit(n, n.seat, msg)
				return
			"error":
				var why := str(msg.get("why", ""))
				if why in ["not_ready", "bad_pick", "not_host", "bad_phase", "bad_save"]: continue   # 待ち合いの押しちがい・読めない続き:そのまま
				if why == "no_save": resume = null; _refresh_lobby(); continue
				_fail(_why_text(why)); return
			"closed":
				_fail(tr("部屋が閉じた")); return
	if net != null and mode == Mode.LOBBY and net.is_closed():
		_fail(tr("サーバーとの通信が切れた"))

## サーバーの "lobby"(待ち合いの今)。相棒が来た・見た目を変えた・秒を変えた
func on_lobby(msg: Dictionary) -> void:
	var was_both: bool = here[0] and here[1]
	here = msg.get("here", here)
	looks = msg.get("looks", looks)
	lobby_seconds = int(msg.get("turn_seconds", lobby_seconds))
	marks = msg.get("marks", marks)
	resume = msg.get("resume")
	if seat < 0 and net != null: seat = int(net.seat)
	if seat < 0: seat = 0
	if mode != Mode.LOBBY:
		print("[room] lobby seat ", seat)
		_set_mode(Mode.LOBBY)
	else:
		_refresh_lobby(); _layout()
	var both: bool = here[0] and here[1]
	if both and str(marks[0]) != "" and str(marks[1]) != "":     # 2 人の印が分かった:この 2 人の続きを出す(1 組 1 回)
		var k := PairSave.key_of(marks)
		if k != _offered:
			_offered = k
			PairSave.offer(net, marks)
	elif not both:
		_offered = ""
	if both and not was_both:
		Sfx.play(self, "partner_decide")     # 相棒が来た
		print("[room] partner here")
		if auto == "create" and seat == 0:
			get_tree().create_timer(0.8).timeout.connect(press_start)

func _why_text(why: String) -> String:
	match why:
		"no_room": return tr("その あいことば の部屋はない(もう閉じたかも)")
		"room_full": return tr("その部屋はもう 2 人いる")
		"server_full": return tr("サーバーがこんでいる。少し待ってもう一度")
		"version": return tr("ゲームの版がサーバーとちがう。ページを読みこみ直す(アプリは新しくする)と なおる")
	return tr("うまくいかなかった(%s)") % why

func _auto_join() -> void:
	var code := ""
	for k in 1500:
		if auto_code_file == "js" and OS.has_feature("web"):   # ブラウザ版:ページの window.autoCode から読む
			code = str(JavaScriptBridge.eval("window.autoCode || ''", true)).strip_edges()
			if code.length() == NetData.CODE_DIGITS: break
		elif FileAccess.file_exists(auto_code_file):
			code = FileAccess.get_file_as_string(auto_code_file).strip_edges()
			if code.length() == NetData.CODE_DIGITS: break
		await get_tree().create_timer(0.1).timeout
	for ch in code:
		await get_tree().create_timer(0.15).timeout
		press_digit(ch)
	await get_tree().create_timer(0.2).timeout
	if mode == Mode.KEYPAD: press_enter()

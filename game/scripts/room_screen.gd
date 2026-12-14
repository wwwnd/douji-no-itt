extends Control
class_name RoomScreen
## 部屋の画面(タイトルの「あそぶ」のあと)。作者の決定(2026-12-14):別の画面にせず、タイトルの延長(背景の 3D の世界・題字・曲の上・over_title)。
## 選ぶ物は 2 つの大きなボタンだけ:「部屋を作る」(その上に 1 ターンの秒を 1 行・ふつう 20 を選んだ状態)/「あいことばで入る」。
## 作ったら あいことばを大きく出して待つ。入るなら数字のパッド(4 けた)。つながらないときの知らせ(そのときだけ つなぐ先も小さく)。2 人そろって "run"(地図)か "start"(戦い)が来たら started を出す。
## つなぐ先は net/net_client.gd の server_url()(--server=… > ページの ?server=… > net_data.gd の SERVER_URL)。
## 色・大きさは scripts/ui/battle_theme.gd(T)。

signal started(net, seat: int, msg: Dictionary)
signal back_requested

const T := preload("res://scripts/ui/battle_theme.gd")
const NetClient := preload("res://net/net_client.gd")
const NetData := preload("res://net/net_data.gd")
const Data := preload("res://rules/data/battle_data.gd")

enum Mode { MENU, KEYPAD, CONNECTING, WAITING }

var mode := Mode.MENU
var net = null
var url := ""
var digits := ""
var _want := ""            # つながったら送る:"create" / "join"
var _open_deadline := 0.0
var _wake_until := 0.0     # ここまでは、つながらなくても「サーバーを起こしています」でつなぎ直す(net_data.gd の WAKE_SECONDS)
var _wake_from := -1.0     # 起こしはじめた秒(-1 = まだ)
var _retry_at := 0.0
var auto := ""             # 試し:"create" / "join"
var auto_code_file := ""
var auto_input := ""       # 試し:"keys" = あいことばをキーボードの数字で打つ(クロスプレイの試し)   # 試し:作った人があいことばを書く・入る人が読むファイル
var first_notice := ""     # はじめに出す知らせ(勝ち負けのあと相棒が出た など)
var over_title := false    # タイトルの背景(BootAmbience)の上に出す:下地を塗らず、うす暗い幕だけ(main.gd が決める)

var title: Label
var notice: Label
var sub: Label
var menu_box: VBoxContainer
var btn_create: Button; var btn_join: Button; var btn_back: Button
var code_row: HBoxContainer
var digit_boxes: Array[Label] = []
var keypad: GridContainer
var keys: Array[Button] = []
var btn_enter: Button; var btn_del: Button
var lbl_server: Label
var veil: ColorRect
var turn_row: HBoxContainer
var turn_btns := {}        # 秒 → Button(部屋を作る人だけが使う)

func _ready() -> void:
	url = NetClient.server_url()
	veil = ColorRect.new(); veil.color = T.C_ROOM_VEIL if over_title else T.C_SCREEN_BG
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	title = T.label("ふたりで あそぶ", T.FS_HEAD_PT, T.C_TEXT_HI)
	add_child(title)
	sub = T.label("", T.FS_BODY_PT, T.C_TEXT_SUB)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(sub)
	notice = T.label("", T.FS_BODY_PT, T.C_TEXT_BAD)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(notice)
	menu_box = VBoxContainer.new(); menu_box.add_theme_constant_override("separation", int(T.px(T.TAP_GAP_PT * 2)))
	add_child(menu_box)
	# 1 ターンの秒(部屋を作る人だけが決める・2 章から):「部屋を作る」のすぐ上に 1 行(説明は左上の字。見出しの字は題字に重なるので置かない)
	turn_row = HBoxContainer.new(); turn_row.add_theme_constant_override("separation", int(T.px(T.TAP_GAP_PT)))
	turn_row.alignment = BoxContainer.ALIGNMENT_END
	for t in Data.TURN_SECONDS_CHOICES:
		var tb := T.keyable(T.button(tr("%d 秒") % t, T.TURN_SEG_PT))
		tb.pressed.connect(press_turn.bind(t))
		turn_row.add_child(tb); turn_btns[t] = tb
	menu_box.add_child(turn_row)
	btn_create = T.keyable(T.button("部屋を作る", T.ROOM_BTN_PT, true))
	btn_create.pressed.connect(press_create)
	btn_join = T.keyable(T.button("あいことばで入る", T.ROOM_BTN_PT))
	btn_join.pressed.connect(press_join_menu)
	for b in [btn_create, btn_join]: b.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_box.add_child(btn_create); menu_box.add_child(btn_join)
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
	_refresh_turn()
	get_viewport().size_changed.connect(_layout)
	_set_mode(Mode.MENU)
	notice.text = first_notice
	_layout()
	if auto == "create": press_create.call_deferred()
	elif auto == "join": _auto_join.call_deferred()

func _layout() -> void:
	var W := get_viewport_rect().size.x
	var H := get_viewport_rect().size.y
	size = Vector2(W, H)
	var side := T.side_px()
	var bottom := H - T.bottom_px()
	var R := W - side
	title.position = Vector2(side, T.px(16)); title.size = Vector2(W * 0.5, T.px(T.FS_HEAD_PT * 1.6))
	btn_back.size = btn_back.custom_minimum_size
	btn_back.position = Vector2(side, bottom - btn_back.size.y)
	lbl_server.position = Vector2(btn_back.position.x + btn_back.size.x + T.px(16), bottom - T.px(T.FS_SMALL_PT * 1.8))
	lbl_server.size = Vector2(W * 0.4, T.px(T.FS_SMALL_PT * 1.6))
	# 数字のボタン:右の親指のところ(右下)
	keypad.reset_size()
	var ks := keypad.get_combined_minimum_size()
	keypad.size = ks
	keypad.position = Vector2(R - ks.x, bottom - ks.y)
	# 部屋を作る/入る:右下(右の親指)
	menu_box.reset_size()
	var ms := menu_box.get_combined_minimum_size()
	menu_box.size = ms
	menu_box.position = Vector2(R - ms.x, bottom - ms.y)
	# あいことばの 4 けた:左のまん中
	code_row.reset_size()
	var cs := code_row.get_combined_minimum_size()
	var left_w := (keypad.position.x if mode == Mode.KEYPAD else (menu_box.position.x if mode != Mode.WAITING else R)) - side - T.px(24)
	code_row.size = cs
	code_row.position = Vector2(side + maxf(0.0, (left_w - cs.x) * 0.5), H * 0.30)
	sub.position = Vector2(side, code_row.position.y + cs.y + T.px(16)); sub.size = Vector2(left_w, T.px(60))
	notice.position = Vector2(side, sub.position.y + T.px(56)); notice.size = Vector2(left_w, T.px(60))
	if mode == Mode.MENU or mode == Mode.CONNECTING:
		sub.position.y = title.position.y + T.px(48)
		notice.position.y = sub.position.y + T.px(64)
	if mode == Mode.WAITING:       # 作ったあいことば:左のまん中に大きく、その下に説明
		code_row.position = Vector2(side + maxf(0.0, (left_w - cs.x) * 0.5), (H - cs.y) * 0.5 - T.px(24))
		sub.position = Vector2(side + maxf(0.0, (left_w - cs.x) * 0.5), code_row.position.y + cs.y + T.px(14))
		sub.size = Vector2(maxf(cs.x, W * 0.4), T.px(60))
		notice.position.y = sub.position.y + T.px(56)
	lbl_server.visible = notice.text != ""

## 押せる物の一覧(点検のテストが使う)
func tappables() -> Array:
	var out := [btn_back]
	if menu_box.visible: out.append_array([btn_create, btn_join])
	if keypad.visible:
		for b in keypad.get_children(): out.append(b)
	if menu_box.visible: out.append_array(turn_btns.values())
	return out

func _set_mode(m: Mode) -> void:
	mode = m
	if over_title: veil.color = T.C_ROOM_VEIL_DEEP if m in [Mode.KEYPAD, Mode.WAITING] else T.C_ROOM_VEIL
	# あいことばの箱:打つときはふつう、作ったとき(相棒に伝える)は大きく
	var big := m == Mode.WAITING
	for l in digit_boxes:
		var bs: Vector2 = T.CODE_BOX_PT if big else T.DIGIT_BOX_PT
		l.custom_minimum_size = Vector2(T.px(bs.x), T.px(bs.y)); l.size = l.custom_minimum_size
		l.set_meta("fs_pt", T.FS_CODE_PT if big else T.FS_BIG_PT)
		l.add_theme_font_size_override("font_size", T.fs(T.FS_CODE_PT if big else T.FS_BIG_PT))
	menu_box.visible = m == Mode.MENU
	keypad.visible = m == Mode.KEYPAD
	code_row.visible = m == Mode.KEYPAD or m == Mode.WAITING
	btn_create.disabled = false; btn_join.disabled = false
	btn_back.text = tr("タイトルへ") if m == Mode.MENU else (tr("やめる") if m == Mode.WAITING else tr("もどる"))
	lbl_server.text = tr("サーバー %s") % url
	match m:
		Mode.MENU:
			title.text = tr("ふたりで あそぶ")
			sub.text = tr("1 人が部屋を作り、もう 1 人が あいことば(4 けた)で入る") + "\n" + tr("作る人は 1 ターンの秒も選ぶ(2 章から)")
			if Device.pc(): btn_create.grab_focus.call_deferred()
		Mode.KEYPAD:
			title.text = tr("あいことばで入る")
			sub.text = tr("相棒から聞いた 4 けたの数字")
			if Device.pc(): sub.text += "\n" + tr("キーボードの数字でも打てる(Backspace 消す・Enter 入る)")
			if btn_back.has_focus() or btn_join.has_focus(): btn_back.release_focus()
			_show_digits(digits)
		Mode.CONNECTING:
			title.text = tr("つないでいる…")
			sub.text = ""
		Mode.WAITING:
			title.text = tr("相棒を待っている…")
			sub.text = tr("この あいことば を相棒に伝える") + "\n" + tr("1 ターン %d 秒(2 章から)") % turn_seconds()
			if Device.pc(): btn_back.grab_focus.call_deferred()
	_refresh_keys()
	_layout()

## 部屋を作るときの 1 ターンの秒(設定。選べない古い値は TURN_SECONDS)。ステージ 1・2 は練習で時間なし
static func turn_seconds() -> int:
	var t := int(Gfx.settings.get("turn_seconds", Data.TURN_SECONDS))
	return t if Data.TURN_SECONDS_CHOICES.has(t) else Data.TURN_SECONDS

func _show_digits(s: String) -> void:
	for i in digit_boxes.size():
		digit_boxes[i].text = s[i] if i < s.length() else ""

func _refresh_keys() -> void:
	var full := digits.length() >= NetData.CODE_DIGITS
	for b in keys: b.disabled = full
	btn_del.disabled = digits.is_empty()
	btn_enter.disabled = not full

func _refresh_turn() -> void:
	for t in turn_btns: T.set_selected(turn_btns[t], t == turn_seconds())

# ---- 押す ----
## 1 ターンの秒を選ぶ(覚えておき、次に作るときもこの秒)
func press_turn(t: int) -> void:
	Sfx.play(self, "ui_tap")
	Gfx.set_value("turn_seconds", t, get_tree())
	_refresh_turn()

func press_create() -> void:
	Sfx.play(self, "ui_tap")
	notice.text = ""
	_connect("create")

func press_join_menu() -> void:
	Sfx.play(self, "ui_tap")
	notice.text = ""
	digits = ""
	_set_mode(Mode.KEYPAD)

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

func press_back() -> void:
	Sfx.play(self, "ui_back")
	if mode == Mode.MENU:
		_close(); back_requested.emit(); return
	_close()
	_set_mode(Mode.MENU)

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
	if net != null: net.close()
	net = null; _want = ""

func _fail(why: String) -> void:
	_close()
	notice.text = why
	print("[room] ", why)
	_set_mode(Mode.KEYPAD if digits.length() > 0 and mode != Mode.WAITING and _last_want == "join" else Mode.MENU)

var _last_want := ""

func _process(_dt: float) -> void:
	if net == null: return
	var msgs: Array = net.poll()
	if _want != "" and net.is_open():
		_last_want = _want
		if _want == "create": net.create_room(turn_seconds())
		else: net.join_room(digits)
		if _wake_from >= 0.0: print("[room] サーバーが起きた(%d 秒)" % int(Time.get_ticks_msec() / 1000.0 - _wake_from))
		_wake_from = -1.0
		_want = ""
	elif _want != "" and Time.get_ticks_msec() / 1000.0 < _wake_until \
			and (_wake_from >= 0.0 or net.is_closed() or Time.get_ticks_msec() / 1000.0 > _open_deadline):
		_keep_waking(Time.get_ticks_msec() / 1000.0)
	elif _want != "" and (net.is_closed() or Time.get_ticks_msec() / 1000.0 > _open_deadline):
		_last_want = _want
		_fail(tr("サーバーにつながらない。少し待ってもう一度")); return
	for msg in msgs:
		match msg["t"]:
			"room":
				_show_digits(net.code)
				if mode != Mode.WAITING and _last_want == "create": _set_mode(Mode.WAITING)
				print("[room] code ", net.code, " seat ", net.seat)
				if auto_code_file != "" and _last_want == "create":
					var f := FileAccess.open(auto_code_file, FileAccess.WRITE)
					if f: f.store_string(net.code); f.close()
			"start", "run":     # 2 人そろった(1 章の地図から)
				Sfx.play(self, "partner_decide")     # 相棒が来た(字の「相棒を待っている…」は画面が変わって分かる)
				var n = net
				net = null
				started.emit(n, n.seat, msg)
				return
			"error":
				_fail(_why_text(str(msg.get("why", "")))); return
			"closed":
				_fail(tr("部屋が閉じた")); return
	if net != null and mode == Mode.WAITING and net.is_closed():
		_fail(tr("サーバーとの通信が切れた"))

func _why_text(why: String) -> String:
	match why:
		"no_room": return tr("その あいことば の部屋はない")
		"room_full": return tr("その部屋はもう 2 人いる")
		"server_full": return tr("サーバーがこんでいる。少し待ってもう一度")
		"version": return tr("ゲームの版がちがう。新しくしてもう一度")
	return tr("うまくいかなかった(%s)") % why

func _auto_join() -> void:
	var code := ""
	for k in 1500:
		if auto_code_file == "js" and OS.has_feature("web"):   # ブラウザ版の試し:試しの道具(tools/test_web.mjs)がページの window.autoCode に入れる
			code = str(JavaScriptBridge.eval("window.autoCode || ''", true)).strip_edges()
			if code.length() == NetData.CODE_DIGITS: break
		elif FileAccess.file_exists(auto_code_file):
			code = FileAccess.get_file_as_string(auto_code_file).strip_edges()
			if code.length() == NetData.CODE_DIGITS: break
		await get_tree().create_timer(0.1).timeout
	press_join_menu()
	for ch in code:
		await get_tree().create_timer(0.15).timeout
		if auto_input == "keys": await _send_key(KEY_0 + int(ch))
		else: press_digit(ch)
	await get_tree().create_timer(0.2).timeout
	if auto_input == "keys":
		if digits == code: print("[room] AUTO TYPED CODE keys ", digits)
		await _send_key(KEY_ENTER)
	if mode == Mode.KEYPAD: press_enter()

func _send_key(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame

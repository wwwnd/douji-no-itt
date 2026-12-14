# 画面の点検(部屋の画面・戦いの画面):押せる物が全部「44 pt 以上・安全な場所の内・重ならない(間 8 pt 以上)」か、
# 盤のマスが 44 pt 以上か、字が 11 pt 以上か、字と下地の差が 4.5:1 以上か を数字で見て、画面を撮る。
#   tools/test_ui.sh が 3 つの大きさ(844×390・812×375・926×428)で窓を開いて動かす(画面が要るので Xvfb)。
#   godot --path game --resolution 1688x780 res://tests/ui_check.tscn -- --pt=844x390 --out=/tmp
# 最後に「OK n・NG m」、NG があれば終了コード 1。
extends Node

const T := preload("res://scripts/ui/battle_theme.gd")
const LocalNet := preload("res://scripts/battle/local_net.gd")

var ok := 0
var ng := 0
var pt_size := Vector2(844, 390)   # iPhone の大きさ(pt)
var out_dir := "/tmp"
var tag := ""
var scr := ""

func _ready() -> void:
	Gfx.no_save = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pt="):
			var p := a.substr(5).split("x"); pt_size = Vector2(float(p[0]), float(p[1]))
		if a.begins_with("--out="): out_dir = a.substr(6)
	tag = "%dx%d" % [pt_size.x, pt_size.y]
	Gfx.ensure_loaded(); Gfx.settings.lang = "ja"; I18n.set_lang("ja")
	await _frames(3)
	print("画面 %s pt → Godot の画面 %s(1 pt = %.2f px)" % [tag, get_viewport().get_visible_rect().size, 1.0 / _k()])
	_contrast()
	# ---- 部屋の画面 ----
	var room := RoomScreen.new()
	add_child(room)
	await _frames(3)
	scr = "部屋・はじめ"; _check_controls(room.tappables()); _check_fonts(room)
	await _shot("room")
	room.press_join_menu(); room.press_digit("0"); room.press_digit("4")
	await _frames(3)
	scr = "部屋・数字"; _check_controls(room.tappables())
	await _shot("room_keypad")
	# つながらないとき:だれも待っていないポートにつなぐ → 知らせが出て、はじめの画面に戻る
	room.url = "ws://127.0.0.1:9"
	room.press_back(); room.press_create()
	for i in 400:
		await get_tree().process_frame
		if room.notice.text != "": break
	scr = "部屋・つながらない"
	_ok(room.notice.text != "" and room.mode == RoomScreen.Mode.MENU, "つながらないときに知らせが出る(「%s」)" % room.notice.text)
	_check_controls(room.tappables())
	await _shot("room_error")
	room.queue_free()
	# ---- 戦いの画面(通信なし:手もとのルール + 自動の相棒) ----
	var net := LocalNet.new(7, 0)
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 0, net.start_msg())
	await _frames(3)
	# 縫う か 歩く を 1 枚選んで、ねらう・動く先のマスを光らせた形で点検する
	var hand: Array = b.state["players"][0]["hand"]
	for i in hand.size():
		if hand[i] == "tomosu": b.tap_card(i); break
	for i in hand.size():
		if hand[i] in ["aruku", "nuu"]: b.tap_card(i); break
	await _frames(4)
	scr = "戦い"
	_check_controls(b.tappables())
	_check_fonts(b)
	var taps := b.tappables()
	for y in 5:
		for x in 5:
			var t := Vector2i(x, y)
			var m: Vector2 = b.board.tile_min_size(t, b.size) * _k()
			_ok(m.x >= T.TAP_MIN_PT and m.y >= T.TAP_MIN_PT, "盤のマス %s が 44 pt 以上(幅 %.1f・高さ %.1f pt)" % [t, m.x, m.y])
			var r: Rect2 = b.board.tile_rect(t, b.size)
			var hit := false
			for c in taps: if r.intersects(c.get_global_rect()): hit = true
			_ok(not hit, "盤のマス %s がボタンと重ならない" % t)
			var c0: Vector2 = r.get_center()
			_ok(b.board.tile_at(c0, b.size) == t, "マス %s のまん中をタップすると そのマス" % t)
	var a: Vector2 = b.board.tile_min_size(Vector2i(2, 0), b.size) * _k()
	var f: Vector2 = b.board.tile_min_size(Vector2i(2, 4), b.size) * _k()
	print("盤のマス(pt):奥 %.0f×%.0f・手前 %.0f×%.0f" % [a.x, a.y, f.x, f.y])
	await _shot("battle")
	b._show_result("win")
	await _frames(3)
	scr = "勝ち負け"; _check_controls(b.tappables())
	await _shot("result")
	print("OK %d・NG %d" % [ok, ng])
	get_tree().quit(1 if ng > 0 else 0)

## Godot の画面の 1 px が何 pt か
func _k() -> float:
	return pt_size.y / get_viewport().get_visible_rect().size.y

func _ok(cond: bool, what: String) -> void:
	if cond: ok += 1
	else:
		ng += 1; print("NG: [%s %s] %s" % [tag, scr, what])

func _check_controls(list: Array) -> void:
	var k := _k()
	var W := get_viewport().get_visible_rect().size.x
	var H := get_viewport().get_visible_rect().size.y
	var rects := []
	for c in list:
		var r: Rect2 = c.get_global_rect()
		var name := "「%s」" % (c.text if c.text != "" else c.get_class())
		var sp := r.size * k
		_ok(sp.x >= T.TAP_MIN_PT and sp.y >= T.TAP_MIN_PT, "%s が 44 pt 以上(%.0f×%.0f pt)" % [name, sp.x, sp.y])
		_ok(r.position.x * k >= 47.0 and (W - r.end.x) * k >= 47.0, "%s が左右の安全な場所の内(左 %.0f・右 %.0f pt)" % [name, r.position.x * k, (W - r.end.x) * k])
		_ok((H - r.end.y) * k >= 21.0 and r.position.y >= 0.0, "%s が下の安全な場所の内(下 %.0f pt)" % [name, (H - r.end.y) * k])
		for o in rects:
			var g: float = T.TAP_GAP_PT / k - 0.5
			_ok(not r.grow(g).intersects(o[0]), "%s と %s が重ならない(間 8 pt 以上)" % [name, o[1]])
		rects.append([r, name])

func _check_fonts(root: Node) -> void:
	var small := 999.0
	for n in _all(root):
		if (n is Label or n is Button) and n.is_visible_in_tree() and n.text != "":
			var px: int = n.get_theme_font_size("font_size")
			small = minf(small, px * _k())
	_ok(small >= T.FS_SMALL_PT - 0.01, "いちばん小さい字が 11 pt 以上(%.1f pt)" % small)

func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children(): out.append_array(_all(c))
	return out

func _contrast() -> void:
	scr = "色"
	var cm: Dictionary = (T as Script).get_script_constant_map()
	for p in T.CONTRAST_PAIRS:
		var r := T.contrast(cm[p[0]], cm[p[1]])
		_ok(r >= p[2], "%s と %s の差 %.2f:1(%.1f 以上)" % [p[0], p[1], r, p[2]])

func _shot(name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var path := "%s/ui_%s_%s.png" % [out_dir, tag, name]
	get_viewport().get_texture().get_image().save_png(path)
	print("撮った ", path)

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

# 画面の点検(部屋の画面・戦いの画面):押せる物が全部「44 pt 以上・安全な場所の内・重ならない(間 8 pt 以上)」か、
# 盤のマスが 44 pt 以上か、字が 11 pt 以上か、字と下地の差が 4.5:1 以上か を数字で見て、画面を撮る。
#   tools/test_ui.sh が 3 つの大きさ(844×390・812×375・926×428)で窓を開いて動かす(画面が要るので Xvfb)。
#   godot --path game --resolution 1688x780 res://tests/ui_check.tscn -- --pt=844x390 --out=/tmp
# 最後に「OK n・NG m」、NG があれば終了コード 1。
extends Node

const T := preload("res://scripts/ui/battle_theme.gd")
const LocalNet := preload("res://scripts/battle/local_net.gd")
const Cfg := preload("res://boot/opening_config.gd")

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
	# ---- 戦いの画面(案 2:扇・決定・相棒の札)。字の大きさ「小」と「大」の 2 回 ----
	for ts in ["small", "large"]:
		await _battle(ts)
	# ---- 設定の画面(メニュー:表示・遊びやすさ・操作)。字の大きさの設定はゲームの画面だけにかかる ----
	await _settings()
	# ---- タイトルのメニューの字(日本語・英語):11 pt 以上 ----
	scr = "タイトル"
	for lang in ["ja", "en"]:
		I18n.set_lang(lang)
		var mi := UiTheme.menu_item(Cfg.ja("continue"))
		add_child(mi); await _frames(1)
		_ok(mi.get_theme_font_size("font_size") * _k() >= T.FS_SMALL_PT, "タイトルのメニューの字が 11 pt 以上(%s・%.1f pt)" % [lang, mi.get_theme_font_size("font_size") * _k()])
		mi.queue_free()
	I18n.set_lang("ja")
	print("OK %d・NG %d" % [ok, ng])
	get_tree().quit(1 if ng > 0 else 0)

func _battle(ts: String) -> void:
	Gfx.settings.text_size = ts
	var sfx := "" if ts == "small" else "_large"
	var net := LocalNet.new(7, 0)
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 0, net.start_msg())
	await _frames(3)
	# 選ぶ前:扇の 5 枚・決定・戻す・山札・メニュー
	scr = "戦い・選ぶ前" + sfx
	_ok(b.fan_cards().size() == 5, "扇の札が 5 枚とも押せる(%d)" % b.fan_cards().size())
	_check_controls(b.tappables()); _check_fonts(b)
	for c in b.fan_cards():
		var sz: Vector2 = c.size * _k()
		_ok(sz.x >= T.CARD_PT.x - 0.5 and sz.y >= T.CARD_PT.y - 0.5, "扇の札が %d×%d pt 以上(%.0f×%.0f)" % [T.CARD_PT.x, T.CARD_PT.y, sz.x, sz.y])
		_ok(absf(absf(rad_to_deg(c.rotation)) - T.CARD_TILT_DEG * absf(b.fan_cards().find(c) - 2)) < 0.01, "扇の札の傾き(1 枚 %.0f°)" % T.CARD_TILT_DEG)
	var d: Vector2 = b.btn_decide.size * _k()
	_ok(d.x >= T.DECIDE_PT.x - 0.5 and d.y >= T.DECIDE_PT.y - 0.5, "決定が %d×%d pt 以上(%.0f×%.0f)" % [T.DECIDE_PT.x, T.DECIDE_PT.y, d.x, d.y])
	var W := get_viewport().get_visible_rect().size.x
	_ok(W - b.btn_decide.get_global_rect().end.x <= T.px(T.SAFE_SIDE_PT + T.EDGE_PT) + 1.0, "決定は右下のはし")
	await _shot("battle" + sfx)
	# 灯す を選ぶ(選んだ札は上がる)
	var hand: Array = b.state["players"][0]["hand"]
	for i in hand.size():
		if hand[i] == "tomosu": b.tap_card(i); break
	await _wait(0.3)
	scr = "戦い・選んだ" + sfx
	_check_controls(b.tappables())
	# 歩く か 縫う:マスを選ぶあいだ(扇を下げてうすく・押せない。盤のマスを点検)
	for i in hand.size():
		if hand[i] in ["aruku", "nuu"] and not b._used(i): b.tap_card(i); break
	await _wait(0.4)
	scr = "戦い・マスを選ぶ" + sfx
	_ok(not b.pending.is_empty(), "マスを選ぶ札を選んだ")
	_ok(b.fan_cards().is_empty(), "マスを選ぶあいだ扇の札は押せない(↶ でやめる)")
	_ok(absf(b.cards[0].modulate.a - T.FAN_PICK_ALPHA) < 0.05, "マスを選ぶあいだ扇はうすい(%.2f)" % b.cards[0].modulate.a)
	_check_controls(b.tappables()); _check_fonts(b)
	var taps := b.tappables()
	var fan_top := 99999.0
	for c in b.cards:
		if c.visible: for p in _poly(c): fan_top = minf(fan_top, p.y)
	var front := 0.0
	for x in 5: for p in b.board.tile_quad(Vector2i(x, 4), b.size): front = maxf(front, p.y)
	_ok((fan_top - front) * _k() >= T.BOARD_FAN_GAP_PT - 0.01, "盤の手前のふちが扇の上より 8 pt 以上上(%.1f pt)" % ((fan_top - front) * _k()))
	for y in 5:
		for x in 5:
			var t := Vector2i(x, y)
			var m: Vector2 = b.board.tile_min_size(t, b.size) * _k()
			_ok(m.x >= T.TAP_MIN_PT and m.y >= T.TAP_MIN_PT, "盤のマス %s が 44 pt 以上(幅 %.1f・高さ %.1f pt)" % [t, m.x, m.y])
			var q: PackedVector2Array = b.board.tile_quad(t, b.size)
			var hit := false
			for c in taps + b.cards: if not Geometry2D.intersect_polygons(q, _poly(c)).is_empty(): hit = hit or c in taps
			_ok(not hit, "盤のマス %s がボタンと重ならない" % t)
			var c0: Vector2 = b.board.tile_rect(t, b.size).get_center()
			_ok(b.board.tile_at(c0, b.size) == t, "マス %s のまん中をタップすると そのマス" % t)
			if y == 4:
				var covered := false
				for c in b.cards: if c.visible and Geometry2D.is_point_in_polygon(c0, _poly(c)): covered = true
				_ok(not covered, "手前の列のマス %s のまん中が札に隠れない" % t)
	var a: Vector2 = b.board.tile_min_size(Vector2i(2, 0), b.size) * _k()
	var f: Vector2 = b.board.tile_min_size(Vector2i(2, 4), b.size) * _k()
	print("盤のマス(pt):奥 %.0f×%.0f・手前 %.0f×%.0f" % [a.x, a.y, f.x, f.y])
	await _shot("battle_pick" + sfx)
	b.press_undo()
	await _wait(0.3)
	# 相棒が選んだとき:相棒の頭の上の小さな札と点線の糸
	b._handle({"t": "preview", "seat": 1, "plays": [{"card": "nuu", "target": 1}, {"card": "tomosu"}]})
	b._handle({"t": "decided", "seat": 1, "turn": b.turn})
	await _frames(3)
	scr = "戦い・相棒の札" + sfx
	var pr: Array = b.world.partner_rects
	_ok(pr.size() == 2, "相棒の札が頭の上に 2 枚(%d)" % pr.size())
	for r in pr:
		var rs: Vector2 = r.size * _k()
		_ok(rs.x >= T.PARTNER_CARD_PT.x - 0.5 and rs.y >= T.PARTNER_CARD_PT.y - 0.5, "相棒の札の大きさ(%.0f×%.0f pt)" % [rs.x, rs.y])
		_ok(r.position.y >= 0.0 and r.end.y <= b.size.y and r.position.x >= 0.0 and r.end.x <= b.size.x, "相棒の札が画面の中")
	_ok(b.world.threads >= 1, "相棒の札からねらう先へ点線の糸(%d 本)" % b.world.threads)
	_ok(b.world.small_px * _k() >= T.FS_SMALL_PT - 0.01, "盤の上の字が 11 pt 以上(%.1f pt)" % (b.world.small_px * _k()))
	_ok(b.lbl_mate_state.text.contains("✓"), "相棒が決めたら ✓ の印と字(%s)" % b.lbl_mate_state.text)
	_check_controls(b.tappables())
	await _shot("battle_partner" + sfx)
	# 自分の立つマスが予告なら受けるダメージの数
	var me_pos: Vector2i = b.state["players"][0]["pos"]
	b.state["enemies"][0]["intent"] = [me_pos]
	b._refresh(); await _frames(2)
	_ok(b.world.dmg_text == "-%d" % b.intent_damage_at(me_pos) and b.intent_damage_at(me_pos) > 0, "自分のマスが予告なら受けるダメージの数(%s)" % b.world.dmg_text)
	# 時間切れの前の知らせ(字と小さな動き。色だけにしない)
	scr = "戦い・残り秒" + sfx
	b.seconds_left = 9.5; b._refresh_timer()
	_ok(b.lbl_timer_note.text.contains("10"), "残り 10 秒の字(%s)" % b.lbl_timer_note.text)
	b.seconds_left = 4.5; b._refresh_timer()
	_ok(b.lbl_timer_note.text.contains("5"), "残り 5 秒の字(%s)" % b.lbl_timer_note.text)
	await _shot("battle_timer" + sfx)
	# ダメージ:全体を赤くしない。自分が受けたときだけ、ふちを 0.25・1 秒 2 回まで・動きを減らす設定では出さない
	b._play_event({"type": "enemy_attack", "enemy": 0, "hits": [{"who": 1, "damage": 3, "blocked": 0}]})
	await _frames(2)
	_ok(b.hit_edge.a == 0.0, "相棒が受けたときは画面のふちを出さない")
	var fl = b.view.material.get_shader_parameter("flash")
	_ok(fl == null or float(fl) == 0.0, "画面全体を赤く光らせない")
	for k in 3: b._hit_edge()
	await _frames(1)
	_ok(b._hit_times.size() == T.HIT_EDGE_MAX_PER_SEC, "画面のふちは 1 秒 %d 回まで(%d)" % [T.HIT_EDGE_MAX_PER_SEC, b._hit_times.size()])
	_ok(b.hit_edge.a <= T.HIT_EDGE_A + 0.001 and b.hit_edge.a > 0.0, "ふちの強さ %.2f 以下(%.2f)" % [T.HIT_EDGE_A, b.hit_edge.a])
	b._hit_times.clear(); b.hit_edge.a = 0.0
	Gfx.settings.reduce_motion = true
	b._hit_edge(); await _frames(2)
	_ok(b._hit_times.is_empty(), "動きを減らす設定では画面のふちを出さない")
	Gfx.settings.reduce_motion = false
	# 札の種類の印・予告の形(色だけで分けない)
	var icons := {}
	for k in T.KIND_ICON: icons[T.KIND_ICON[k]] = true
	_ok(icons.size() == 4, "札の種類ごとにちがう印(%s)" % [T.KIND_ICON.values()])
	_ok(T.INTENT_SHAPE[0] != T.INTENT_SHAPE[1], "予告の印は敵ごとにちがう形(%s)" % [T.INTENT_SHAPE])
	# 負け(大きなタロットの札)
	for p in b.state["players"]: p["hp"] = 0
	b.state["result"] = "lose"
	b._show_result("lose")
	await _wait(0.4)
	scr = "勝ち負け" + sfx; _check_controls(b.tappables()); _check_fonts(b.result_layer)
	await _shot("result" + sfx)
	# つながらない(大きな札「まって いる」)
	b.result_layer.visible = false
	b._show_wait("テスト", 47.0)
	await _frames(3)
	scr = "つながらない" + sfx; _check_controls(b.tappables()); _check_fonts(b.wait_layer)
	await _shot("wait" + sfx)
	b.queue_free()
	await _frames(2)
	Gfx.settings.text_size = "small"

func _settings() -> void:
	var sp := SettingsPanel.new(); sp.in_game = true
	add_child(sp)
	await _frames(2)
	for tab in ["gfx", "play", "sound", "keys"]:
		sp.open_tab(tab)
		await _frames(3)
		scr = "設定・" + tab
		var list := []
		for n in _all(sp):
			if (n is BaseButton) and n.is_visible_in_tree(): list.append(n)
		_check_controls(list)
		_check_fonts(sp)
		var bar: Control = sp._tabs.get_tab_bar()
		_ok(bar.size.y * _k() >= T.TAP_MIN_PT - 0.01, "タブが 44 pt 以上(%.0f pt)" % (bar.size.y * _k()))
		await _shot("settings_" + tab)
	scr = "設定の色"
	for p in [["C_TEXT", "C_PANEL"], ["C_TEXT_SUB", "C_PANEL"], ["C_TEXT", "C_BTN"], ["C_TEXT_HI", "C_BTN_HOVER"], ["C_TEXT_ACCENT", "C_PANEL"]]:
		var cm: Dictionary = (UiTheme as Script).get_script_constant_map()
		var r := T.contrast(cm[p[0]], cm[p[1]])
		_ok(r >= 4.5, "設定の %s と %s の差 %.2f:1" % [p[0], p[1], r])
	sp.queue_free()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

## 押せる物の画面の形(傾けた札も 4 すみで)
func _poly(c: Control) -> PackedVector2Array:
	var x := c.get_global_transform()
	return PackedVector2Array([x * Vector2.ZERO, x * Vector2(c.size.x, 0), x * c.size, x * Vector2(0, c.size.y)])

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))

## 2 つの形のいちばん近い所の距離(重なれば 0)
func _poly_dist(a: PackedVector2Array, b: PackedVector2Array) -> float:
	if not Geometry2D.intersect_polygons(a, b).is_empty(): return 0.0
	var d := INF
	for i in 4:
		for j in 4:
			d = minf(d, _seg_dist(a[i], b[j], b[(j + 1) % 4]))
			d = minf(d, _seg_dist(b[i], a[j], a[(j + 1) % 4]))
	return d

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
	var polys := []
	for c in list:
		var poly := _poly(c)
		var bb := Rect2(poly[0], Vector2.ZERO)
		for p in poly: bb = bb.expand(p)
		var name := "「%s」" % (c.text.replace("\n", "") if c.text != "" else c.get_class())
		var sp: Vector2 = c.size * c.get_global_transform().get_scale() * k
		_ok(sp.x >= T.TAP_MIN_PT - 0.01 and sp.y >= T.TAP_MIN_PT - 0.01, "%s が 44 pt 以上(%.0f×%.0f pt)" % [name, sp.x, sp.y])
		_ok(bb.position.x * k >= 47.0 and (W - bb.end.x) * k >= 47.0, "%s が左右の安全な場所の内(左 %.0f・右 %.0f pt)" % [name, bb.position.x * k, (W - bb.end.x) * k])
		_ok((H - bb.end.y) * k >= 21.0 and bb.position.y >= 0.0, "%s が下の安全な場所の内(下 %.0f pt)" % [name, (H - bb.end.y) * k])
		for o in polys:
			var dist := _poly_dist(poly, o[0]) * k
			_ok(dist >= T.TAP_GAP_PT - 0.3, "%s と %s が重ならない(間 8 pt 以上・%.1f pt)" % [name, o[1], dist])
		polys.append([poly, name])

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

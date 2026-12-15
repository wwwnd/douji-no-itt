# 画面の点検(部屋の画面・戦いの画面):押せる物が全部「44 pt 以上・安全な場所の内・重ならない(間 8 pt 以上)」か、
# 盤のマスが 44 pt 以上か、字が 11 pt 以上か、字と下地の差が 4.5:1 以上か を数字で見て、画面を撮る。
#   tools/test_ui.sh が 3 つの iPhone の大きさ(844×390・812×375・926×428 pt。タッチの端末として)と
#   パソコンの 5 つの大きさ(--px=1280x720 など。タッチなし:押せる物 32 px・字 12 px 以上(縦 720 の基準)・キーとマウス・縦に細い窓)で動かす。
#   godot --path game --resolution 1688x780 res://tests/ui_check.tscn -- --pt=844x390 --out=/tmp
#   godot --path game --resolution 1920x1080 res://tests/ui_check.tscn -- --px=1920x1080 --out=/tmp
# 最後に「OK n・NG m」、NG があれば終了コード 1。
extends Node

const T := preload("res://scripts/ui/battle_theme.gd")
const LocalNet := preload("res://scripts/battle/local_net.gd")
const Cfg := preload("res://boot/opening_config.gd")
const Run := preload("res://rules/run.gd")
const Data := preload("res://rules/data/battle_data.gd")

var ok := 0
var ng := 0
var pt_size := Vector2(844, 390)   # iPhone の大きさ(pt)
var out_dir := "/tmp"
var tag := ""
var scr := ""
var pc := false                    # --px=…:パソコン(大きさは px・タッチなし)

func _ready() -> void:
	Gfx.no_save = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pt="):
			var p := a.substr(5).split("x"); pt_size = Vector2(float(p[0]), float(p[1]))
		if a.begins_with("--px="):
			var p := a.substr(5).split("x"); pt_size = Vector2(float(p[0]), float(p[1])); pc = true
		if a.begins_with("--out="): out_dir = a.substr(6)
	Device.force = "pc" if pc else "touch"
	tag = ("pc%dx%d" if pc else "%dx%d") % [pt_size.x, pt_size.y]
	Gfx.ensure_loaded(); Gfx.settings.lang = "ja"; I18n.set_lang("ja")
	await _frames(3)
	print("画面 %s %s → Godot の画面 %s(1 %s = %.2f px)" % [tag, "px" if pc else "pt", get_viewport().get_visible_rect().size, "px" if pc else "pt", 1.0 / _k()])
	_contrast()
	# ---- タイトル(大きなボタン 2 つ)----
	await _title()
	# ---- 部屋の画面(タイトルの延長):あいことばを打つ・つながらない・待ち合い(見た目・秒・スタート・招待のリンク)----
	await _room()
	# ---- 戦いの画面(案 2:扇・決定・相棒の札)。字の大きさ「小」と「大」の 2 回 ----
	_seen_all()
	for ts in ["small", "large"]:
		await _battle(ts)
	# ---- 章の画面(地図・ごほうび・宝・休む・店・ふしぎ・章の終わり・全部クリア)と はじめての札の窓 ----
	for ts in ["small", "large"]:
		await _run_screens(ts)
		await _new_card(ts)
	Gfx.settings.text_size = "small"
	_seen_all()
	# ---- 設定の画面(メニュー:表示・遊びやすさ・音・操作)。字の大きさの設定はゲームの画面だけにかかる ----
	await _settings()
	if pc: await _pc_battle()
	await _narrow()
	print("OK %d・NG %d" % [ok, ng])
	get_tree().quit(1 if ng > 0 else 0)

func _battle(ts: String) -> void:
	Gfx.settings.text_size = ts
	var sfx := "" if ts == "small" else "_large"
	var net := LocalNet.new(7, 0, "c2_march")     # 2 章の戦い(秒あり・敵 3 体)
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 0, net.start_msg())
	await _frames(3)
	_ok(b.lbl_stage.text.begins_with("2 章"), "上に「2 章 n/m」(%s)" % b.lbl_stage.text)
	_ok(b.timed() and b.timer_bar.visible, "2 章は残り秒の数と棒")
	_ok(b.lbl_see.text.contains("攻撃が来るマス") and b.lbl_unknown.text.begins_with("?") and b.lbl_ask.text == "相棒に聞こう", "ランタ:見える物と「? … 相棒に聞こう」(%s / %s)" % [b.lbl_see.text, b.lbl_unknown.text])
	_ok(b.world.tag_texts.size() == 3 and b.world.tag_texts.all(func(l): return l[1] == "次 ?"), "ランタ:敵の次のダメージは「次 ?」(%s)" % [b.world.tag_texts])
	_ok(b.state["enemies"].all(func(e): return not e.has("dmg") and not e.has("aim")) and not b.state.has("fray"), "ランタの画面に数・ねらう人・ほつれが届いていない")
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
	_ok(W - b.btn_decide.get_global_rect().end.x <= T.side_px() + 1.0, "決定は右下のはし")
	_ok(b.lbl_keys.is_visible_in_tree() == pc and (b.lbl_keys.text != "") == pc, "キーの案内はパソコンだけ(%s)" % b.lbl_keys.text.replace("\n", " / "))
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
			_ok(m.x >= _tap_min() and m.y >= _tap_min(), "盤のマス %s が %.0f 以上(幅 %.1f・高さ %.1f)" % [t, _tap_min(), m.x, m.y])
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
	print("盤のマス(%s):奥 %.0f×%.0f・手前 %.0f×%.0f" % ["px" if pc else "pt", a.x, a.y, f.x, f.y])
	await _shot("battle_pick" + sfx)
	b.press_undo()
	await _wait(0.3)
	# 相棒が選んでいるとき:札もねらう先の糸も出さない。「選んでいる…」→「✓ 決めた」の字だけ
	b._handle({"t": "preview", "seat": 1, "n": 2})
	await _frames(3)
	scr = "戦い・相棒が選ぶ" + sfx
	_ok(b.lbl_mate_state.text.contains("選んでいる"), "相棒が選んでいると字で出す(%s)" % b.lbl_mate_state.text)
	_ok(b.world.partner_rects.is_empty() and b.world.threads == 0, "相棒の札と糸は出さない(札 %d・糸 %d)" % [b.world.partner_rects.size(), b.world.threads])
	b._handle({"t": "decided", "seat": 1, "turn": b.turn})
	await _frames(3)
	scr = "戦い・相棒の札" + sfx
	_ok(b.world.partner_rects.is_empty() and b.world.threads == 0, "決めたあとも相棒の札と糸は出さない")
	_ok(b.world.small_px * _k() >= T.FS_SMALL_PT - 0.01, "盤の上の字が 11 pt 以上(%.1f pt)" % (b.world.small_px * _k()))
	_ok(b.lbl_mate_state.text.contains("✓"), "相棒が決めたら ✓ の印と字(%s)" % b.lbl_mate_state.text)
	_check_controls(b.tappables())
	await _shot("battle_partner" + sfx)
	# 自分の立つマスが予告なら受けるダメージの数
	var me_pos: Vector2i = b.state["players"][0]["pos"]
	b.state["enemies"][0]["intent"] = [me_pos]
	b._refresh(); await _frames(2)
	_ok(b.world.dmg_text == "-?" and b.intent_damage_at(me_pos) < 0, "ランタ:自分のマスが予告なら「-?」(数は相棒に聞く)(%s)" % b.world.dmg_text)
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
	await _battle_hariko(sfx)
	await _battle_practice(sfx)
	Gfx.settings.text_size = "small"

## ツムギの画面:予告のマスは見えない(盤に印なし)。敵の頭に「次 n→だれ」とほつれ。相棒の札は見えない
func _battle_hariko(sfx: String) -> void:
	var net := LocalNet.new(7, 1, "c2_march")
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 1, net.start_msg())
	await _frames(3)
	scr = "戦い・ツムギ" + sfx
	_ok(b.state["enemies"].all(func(e): return e["intent"].is_empty()), "ツムギの画面に予告のマスが届いていない")
	_ok(b.world.tag_texts.size() == 3 and b.world.tag_texts.all(func(l): return l[1].begins_with("次 ") and l[1].contains("→") and not l[1].contains("?")), "ツムギ:敵の頭に次のダメージとねらう人(%s)" % [b.world.tag_texts])
	_ok(b.world.tag_texts.filter(func(l): return l.size() == 3 and l[2].begins_with("ほつれ")).size() == 1, "ツムギ:ほつれの敵が 1 体(字で)")
	_ok(b.lbl_unknown.text.begins_with("? 攻撃が来るマス") and b.lbl_see.text.contains("ダメージ"), "ツムギ:見える物と「? 攻撃が来るマス」(%s)" % b.lbl_unknown.text)
	_ok(b.world.dmg_text == "", "ツムギ:自分のマスのダメージは出さない(マスが見えない)")
	_check_controls(b.tappables()); _check_fonts(b)
	await _shot("battle_hariko" + sfx)
	b.queue_free()
	await _frames(2)

## 1 章(練習):残り秒の数と棒を出さず「練習:時間なし」。時間がたっても減らない。上に「話してみよう」
func _battle_practice(sfx: String) -> void:
	var net := LocalNet.new(7, 0, "c1_first")
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 0, net.start_msg())
	await _frames(3)
	scr = "戦い・練習" + sfx
	_ok(not b.timed() and not b.timer_bar.visible and b.lbl_timer.text == "練習:時間なし", "1 章は「練習:時間なし」(%s)" % b.lbl_timer.text)
	_ok(b.lbl_stage.text.begins_with("1 章 1/"), "上に「1 章 1/n」(%s)" % b.lbl_stage.text)
	_ok(b.lbl_talk.visible and b.lbl_talk.text.begins_with("話してみよう"), "1 章は「話してみよう」(%s)" % b.lbl_talk.text)
	await _wait(0.5)
	_ok(b.lbl_timer_note.text == "", "時間なしでは残り秒の知らせが出ない")
	_check_controls(b.tappables()); _check_fonts(b)
	await _shot("battle_practice" + sfx)
	b.queue_free()
	await _frames(2)

## 札を全部「見た」にする(はじめての札の窓を出さない)
func _seen_all() -> void:
	CardBook.forget()
	for c in Data.CARDS: CardBook.mark(c)

## 章の画面:手もとの run を場面ごとに作って、押せる物・字・撮る
func _run_screens(ts: String) -> void:
	Gfx.settings.text_size = ts
	var sfx := "" if ts == "small" else "_large"
	for ch in [1, 2]:
		var net := LocalNet.new(7, 0, "" if ch == 1 else "map2")
		var rs := RunScreen.new()
		add_child(rs)
		rs.start(net, 0, net.start_msg())
		await _frames(3)
		scr = "地図 %d 章" % ch + sfx
		_ok(rs.run["phase"] == "map" and rs.choice_buttons().size() >= 1, "地図:押せるマスがある(%d)" % rs.choice_buttons().size())
		_ok(rs.lbl_title.text.contains("%d 章" % ch), "地図の上に「%d 章」(%s)" % [ch, rs.lbl_title.text])
		_check_controls(rs.tappables()); _check_fonts(rs)
		await _shot("map%d%s" % [ch, sfx])
		# 相棒が先に選んだ:相棒の札「相棒」が出る(色だけにしない)
		var c0 = Run.choices(net.run)[0]
		Run.choose(net.run, 1, str(c0))
		rs._apply(net._run_msg()); await _frames(2)
		_ok(rs.content.get_children().any(func(n): return n is Label and n.text.contains("相棒")), "地図:相棒の選びを字「相棒」で出す")
		await _shot("map%d_mate%s" % [ch, sfx])
		net.run["picks"] = [null, null]
		var scenes := [["treasure", ""], ["rest", ""], ["rest", "up"]]
		if ch == 2: scenes += [["shop", ""], ["shop", "remove"], ["event", ""], ["event_done", ""]]
		scenes += [["reward", ""], ["chapter_clear" if ch == 1 else "clear", ""]]
		for sc in scenes:
			_make_phase(net, sc[0])
			rs._apply(net._run_msg())
			if sc[1] != "": rs.sub_mode = sc[1]; rs._rebuild()
			await _frames(3)
			scr = "%s %s %d 章%s" % [sc[0], sc[1], ch, sfx]
			_ok(rs.run["phase"] == sc[0].trim_suffix("_done"), "場面 %s(%s)" % [sc[0], rs.run["phase"]])
			_ok(rs.lbl_phase.text != "", "場面の名前を字で出す(%s)" % rs.lbl_phase.text)
			_ok(rs.choice_buttons().size() >= 1, "押せる物がある(%d)" % rs.choice_buttons().size())
			_check_controls(rs.tappables()); _check_fonts(rs)
			await _shot("run_%s%s_%d%s" % [sc[0], sc[1], ch, sfx])
		rs.queue_free()
		await _frames(2)

## 手もとの run をその場面にする(試し用)
func _make_phase(net, phase: String) -> void:
	var run: Dictionary = net.run
	run["picks"] = [null, null]
	match phase:
		"reward":
			Run.jump_to(run, "c1_second" if run["chapter"] == 1 else "c2_patrol")
			run["battle"]["result"] = "win"
			Run.finish_battle(run)
		"chapter_clear", "clear":
			run["phase"] = phase
		"event_done":
			_make_phase(net, "event")
			Run.choose(run, 0, "a"); Run.choose(run, 1, "a")
		_:
			var n: Dictionary = run["map"]["nodes"][0]
			var was := [n["kind"], n.get("event", "")]
			n["kind"] = phase
			if phase == "event": n["event"] = "two_doors"
			for p in run["players"]: p["gold"] = 200
			Run._enter(run, n["id"])
			n["kind"] = was[0]; n["event"] = was[1]

## はじめて手札に出た札の説明の窓:1 章のはじめの戦いで出る → OK で閉じる → 次の札 → 全部見たら出ない
func _new_card(ts: String) -> void:
	Gfx.settings.text_size = ts
	var sfx := "" if ts == "small" else "_large"
	CardBook.forget()
	var net := LocalNet.new(7, 0, "c1_first")
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 0, net.start_msg())
	await _wait(0.6)
	scr = "はじめての札" + sfx
	_ok(b.new_layer.visible and b.new_shown.size() == 1, "はじめての札の窓が出る(%s)" % [b.new_shown])
	_ok(not b.can_choose(), "窓のあいだは札を選べない")
	_ok(b.tappables() == [b.btn_new_ok], "窓のあいだ押せるのは OK だけ")
	_check_controls(b.tappables()); _check_fonts(b.new_layer)
	await _shot("new_card" + sfx)
	for i in 10:
		if not b.new_layer.visible: break
		b.press_new_ok(); await _frames(2)
	_ok(not b.new_layer.visible and b.can_choose(), "OK を押していくと窓が閉じて選べる")
	var kinds := {}
	for c in b.state["players"][0]["hand"]: kinds[Data.card(c)["base"]] = true
	_ok(b.new_shown.size() == kinds.size(), "手札の札の種類ごとに 1 回ずつ(%d / %d)" % [b.new_shown.size(), kinds.size()])
	b.queue_free(); await _frames(2)
	var b2 := BattleScreen.new()
	add_child(b2)
	var net2 := LocalNet.new(7, 0, "c1_first")
	b2.start(net2, 0, net2.start_msg())
	await _wait(0.4)
	_ok(not b2.new_layer.visible and b2.new_shown.is_empty(), "一度見た札は次から窓を出さない")
	b2.queue_free(); await _frames(2)

## 部屋の待ち合いの点検用:サーバーなしで、つながっている客のふり
class StubNet:
	var code := ""
	var seat := 0
	var sent := []
	func poll() -> Array: return []
	func is_open() -> bool: return true
	func is_closed() -> bool: return false
	func close() -> void: pass
	func leave() -> void: sent.append("leave")
	func send_lobby(look := -1, ts := 0) -> void: sent.append("lobby %d %d" % [look, ts])
	func send_begin() -> void: sent.append("begin")

## 部屋の画面:タイトルの「部屋に入る」→ 数字のパッド/「部屋を作る」→ つながらない → タイトルへ(知らせ)/待ち合い(サーバーなしで届いた形にする)
func _room() -> void:
	var room := RoomScreen.new()
	room.over_title = true
	room.start_as = "join"
	add_child(room)
	await _frames(3)
	_ok(room.veil.color.a < 1.0, "部屋の画面はタイトルの世界の上(下地を塗らない・幕 %.2f)" % room.veil.color.a)
	_ok(room.mode == RoomScreen.Mode.KEYPAD, "「部屋に入る」からは すぐ数字のパッド")
	_ok(not room.lbl_server.visible, "つなぐ先はつながらないときだけ出す")
	room.press_digit("0"); room.press_digit("4")
	await _frames(3)
	if pc:     # パソコン:キーボードの数字でも打てる・Backspace で消す
		await _key(KEY_2); await _key(KEY_KP_7)
		_ok(room.digits == "0427", "あいことばをキーボードの数字で打てる(%s)" % room.digits)
		await _key(KEY_BACKSPACE); await _key(KEY_BACKSPACE)
		_ok(room.digits == "04", "Backspace で 1 けたずつ消す(%s)" % room.digits)
		_ok(room.sub.text.contains("キーボード"), "パソコンでは「キーボードの数字でも打てる」と出す")
	else:
		_ok(not room.sub.text.contains("キーボード"), "タッチの端末ではキーボードの案内を出さない")
	scr = "部屋・数字"; _check_controls(room.tappables()); _check_fonts(room)
	await _shot("room_keypad")
	room.queue_free(); await _frames(2)
	# 部屋を作る:だれも待っていないポートにつなぐ → まず「サーバーを起こしています」→ 時間が過ぎたらタイトルへ(知らせつき)
	room = RoomScreen.new(); room.over_title = true; room.start_as = "create"
	var notes := []
	room.back_requested.connect(func(n): notes.append(n))
	add_child(room)
	room.url = "ws://127.0.0.1:9"; room._connect("create")
	for i in 400:
		await get_tree().process_frame
		if room.sub.text.contains("起こして"): break
	scr = "部屋・起こしている"
	_ok(room.sub.text.contains("起こして") and room.mode == RoomScreen.Mode.CONNECTING, "つながらないと「サーバーを起こしています」でつなぎ直す(「%s」)" % room.sub.text)
	_check_controls(room.tappables()); _check_fonts(room)
	await _shot("room_waking")
	room._wake_until = 0.0
	for i in 400:
		await get_tree().process_frame
		if not notes.is_empty(): break
	_ok(notes.size() == 1 and str(notes[0]) != "", "作れないときは知らせつきでタイトルへ(「%s」)" % [notes])
	room.queue_free(); await _frames(2)
	# 待ち合い(作った人):あいことばを大きく・招待のリンク・見た目の 4 枚・1 ターンの秒・スタート(2 人そろうまで押せない)
	RoomScreen.test_page = "https://wwwnd.github.io/douji-no-itt/"
	room = RoomScreen.new(); room.over_title = true; room.start_as = "create"
	add_child(room)
	await _frames(2)
	room._close()
	room.net = StubNet.new(); room.net.code = "4123"; room.net.seat = 0
	room.seat = 0
	room.on_lobby({"here": [true, false], "looks": [1, 0], "turn_seconds": 20})
	room._show_digits("4123")
	await _frames(3)
	scr = "部屋・作った"
	var bx: Vector2 = room.digit_boxes[0].size * _k()
	_ok(bx.y >= T.CODE_BOX_PT.y - 0.5, "作ったあいことばは大きく(%.0f×%.0f)" % [bx.x, bx.y])
	_ok(room.btn_start.visible and room.btn_start.disabled, "1 人のあいだはスタートを押せない")
	_ok(room.btn_link.visible and room.invite_url() == "https://wwwnd.github.io/douji-no-itt/?room=4123&server=" + room.url.uri_encode(), "招待のリンク(%s)" % room.invite_url())
	_ok(room.look_big.texture == RoomScreen.look_texture("tomoshi", 1), "自分の見た目を 1 体 大きく(選んだ物)")
	var lb: Vector2 = room.look_big.size * _k()
	_ok(lb.x >= T.LOOK_BIG_PT.x - 0.5 and lb.y >= T.LOOK_BIG_PT.y - 0.5, "見た目の絵が大きい(%.0f×%.0f)" % [lb.x, lb.y])
	_ok(room.turn_btns.size() == Data.TURN_SECONDS_CHOICES.size() and room.turn_row.is_visible_in_tree(), "作った人は 1 ターンの秒を選べる")
	for b in [room.look_prev, room.look_next]:
		_ok(b.size.y * _k() >= (T.PC_TAP_MIN_PX if pc else T.TAP_MIN_PT) - 0.5 and b.size.x * _k() >= (T.PC_TAP_MIN_PX if pc else T.TAP_MIN_PT) - 0.5, "見た目の矢印が押しやすい(%.0f×%.0f)" % [b.size.x * _k(), b.size.y * _k()])
	_check_controls(room.tappables()); _check_fonts(room)
	_check_reach([room.btn_start], "部屋")
	await _shot("room_code")
	room.on_lobby({"here": [true, true], "looks": [1, 3], "turn_seconds": 20})
	room.press_look_step(1)
	await _frames(3)
	scr = "部屋・そろった"
	_ok(not room.btn_start.disabled, "2 人そろうとスタートを押せる")
	_ok(room.net.sent.has("lobby 2 0"), "選んだ見た目を相棒に送る")
	_ok(room.looks[0] == 2 and room.look_big.texture == RoomScreen.look_texture("tomoshi", 2), "▶ で次の見た目(1 → 2)が大きく出る")
	room.press_look_step(-1); room.press_look_step(-1); room.press_look_step(-1)
	_ok(room.looks[0] == 3, "◀ で はしから ぐるっと回る(2 → 1 → 0 → 3)")
	room.press_look(2)
	await _frames(2)
	_ok(room.mate_pic.texture != null and room.mate_pic.texture == RoomScreen.look_texture("hariko", 3), "相棒の選んだ見た目が見える")
	_check_controls(room.tappables()); _check_fonts(room)
	await _shot("room_both")
	# 入った人:スタートは無く「待っている」・秒は選べない
	room.seat = 1; room.net.seat = 1
	room.on_lobby({"here": [true, true], "looks": [2, 3], "turn_seconds": 30})
	await _frames(3)
	scr = "部屋・入った"
	_ok(not room.btn_start.visible and room.wait_l.visible and not room.turn_row.visible, "入った人はスタート・秒の代わりに「待っている」")
	_ok(room.look_big.texture == RoomScreen.look_texture("hariko", 3), "入った人の大きな絵はツムギの見た目")
	var wr: Rect2 = room.wait_l.get_global_rect()
	_ok(not wr.intersects(room.look_row.get_global_rect()) and not wr.intersects(room.mate_l.get_global_rect()), "「待っている」が見た目の板に重ならない")
	_check_controls(room.tappables()); _check_fonts(room)
	await _shot("room_guest")
	room.net = null
	room.queue_free()
	RoomScreen.test_page = ""
	await _frames(2)

## タイトル:「部屋を作る」「部屋に入る」「設定」「終了」の 4 つ・大きなボタン・下の左右の親指の届く所・パソコンは Enter で押せる
func _title() -> void:
	scr = "タイトル"
	for lang in ["ja", "en"]:
		I18n.set_lang(lang)
		var tl = load("res://title.tscn").instantiate()
		add_child(tl)
		await _frames(3)
		var bs: Array = tl.tappables()
		_ok(bs.size() == 4, "タイトルの押せる物は「部屋を作る」「部屋に入る」「設定」「終了」の 4 つ(%d・%s)" % [bs.size(), lang])
		var names: Array = bs.map(func(b): return b.text)
		_ok(names.has(Cfg.ja("create")) and names.has(Cfg.ja("join")) and names.has(Cfg.ja("quit")), "4 つの字(%s)" % [names])
		_check_controls(bs); _check_fonts(tl)
		for b in bs:
			_ok(b.size.y * _k() >= (T.PC_TAP_MIN_PX if pc else T.TITLE_BTN_PT.y) - 0.5, "タイトルのボタンの高さ(%.0f)" % (b.size.y * _k()))
		_check_reach(bs, "タイトル")
		var name_c: float = tl._name_box.get_global_rect().get_center().y
		_ok(name_c < get_viewport().get_visible_rect().size.y * 0.35, "題字は上(まん中 %.0f %%)" % (name_c / get_viewport().get_visible_rect().size.y * 100.0))
		var top_btn := INF
		for b in bs: top_btn = minf(top_btn, b.get_global_rect().position.y)
		_ok(tl._name_box.get_global_rect().end.y - 40.0 < top_btn, "題字とボタンが重ならない")
		if pc: _ok(tl._play.has_focus(), "パソコン:はじめは「部屋を作る」が選ばれている(Enter・矢印でも押せる)")
		else: _ok(bs.all(func(b): return b.focus_mode == Control.FOCUS_NONE), "タッチ:キーの枠を出さない")
		if lang == "ja": await _shot("title")
		tl.queue_free()
		await _frames(2)
	I18n.set_lang("ja")

## 押す物が親指の届く所(下の左右の角から 画面の高さの 45 % の円の中に、ボタンの一部がかかる)
func _check_reach(list: Array, where: String) -> void:
	if pc: return
	var vs := get_viewport().get_visible_rect().size
	for b in list:
		var r: Rect2 = b.get_global_rect()
		var d := INF
		for corner in [Vector2(0, vs.y), vs]:
			d = minf(d, corner.distance_to(Vector2(clampf(corner.x, r.position.x, r.end.x), clampf(corner.y, r.position.y, r.end.y))))
		_ok(d <= vs.y * 0.45, "%s「%s」が親指の届く所(角から %.0f %%)" % [where, b.text, d / vs.y * 100.0])

## 設定:タブなしの 1 枚・6 つの項目だけ・どれも大きなボタンを横に並べて選ぶ
func _settings() -> void:
	var sp := SettingsPanel.new(); sp.in_game = true
	add_child(sp)
	await _frames(2)
	sp.toggle()
	await _frames(3)
	scr = "設定"
	var list := []
	for n in _all(sp):
		if (n is BaseButton) and n.is_visible_in_tree(): list.append(n)
	_check_controls(list)
	_check_fonts(sp)
	_ok(sp.find_children("*", "TabContainer", true, false).is_empty() and sp.find_children("*", "CheckButton", true, false).is_empty() and sp.find_children("*", "HSlider", true, false).is_empty(), "タブ・スイッチ・つまみが無い(大きなボタンだけ)")
	_ok(SettingsPanel.ROWS.size() == 6, "項目は 6 つ(%d)" % SettingsPanel.ROWS.size())
	for k in ["lang", "text_size", "reduce_motion", "bgm_volume", "sfx_volume", "strong_marks"]:
		_ok(sp.choice_buttons(k).size() >= 2, "「%s」を選べる" % k)
	var bgm0: Button = sp.choice_buttons("bgm_volume")[0]
	bgm0.emit_signal("pressed")
	_ok(int(Gfx.settings.bgm_volume) == 0 and bgm0.button_pressed, "BGM「なし」を押すと 0 になって選ばれた見た目")
	sp.choice_buttons("bgm_volume")[100].emit_signal("pressed")
	await _shot("settings")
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

## Godot の画面の 1 px が何 pt か(パソコンは縦 720 の基準の px のまま = 1)
func _k() -> float:
	if pc: return 1.0
	return pt_size.y / get_viewport().get_visible_rect().size.y

## 押せる物のいちばん小さい大きさ(iPhone 44 pt・パソコン 32 px)
func _tap_min() -> float:
	return T.PC_TAP_MIN_PX if pc else T.TAP_MIN_PT

## キーを 1 回押して放す(本物の入力と同じ道を通す)
func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)

func _mouse(vpos: Vector2, button := MOUSE_BUTTON_NONE) -> void:
	var pos := get_viewport().get_final_transform() * vpos     # 画面(縦 720 の基準)→ 窓の点
	var m := InputEventMouseMotion.new(); m.position = pos; m.global_position = pos
	Input.parse_input_event(m)
	await _frames(2)
	if button != MOUSE_BUTTON_NONE:
		for down in [true, false]:
			var e := InputEventMouseButton.new(); e.button_index = button; e.pressed = down; e.position = pos; e.global_position = pos
			Input.parse_input_event(e)
			await _frames(2)

## パソコン:キーボードだけで 1 ターンを決める・マウスの「乗った」・右クリックで外す・ホイールは何もしない
## 決定しても相棒が決めない「サーバーのかわり」(決定の取り消しを試す)
class HoldNet extends "res://scripts/battle/local_net.gd":
	func send_plays(turn: int, _plays: Array) -> void:
		_out.append(_wire("decided", {"seat": seat, "turn": turn}))
	func send_unselect(turn: int) -> void:
		_out.append(_wire("undecided", {"seat": seat, "turn": turn}))

func _pc_battle() -> void:
	var net := HoldNet.new(7, 0)
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 0, net.start_msg())
	await _wait(0.6)
	scr = "パソコン・キー"
	var hand: Array = b.state["players"][0]["hand"]
	var mi := -1
	for i in hand.size(): if hand[i] == "aruku": mi = i
	_ok(mi >= 0, "手札に「歩く」がある")
	await _key(T.KEYS_CARD[mi])
	_ok(not b.pending.is_empty() and b.pending["idx"] == mi, "数字キー %d で札を選ぶ" % (mi + 1))
	var before: Vector2i = b.state["players"][0]["pos"]
	var dir := Vector2i.ZERO
	for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN]:
		if b._choices().has(before + d): dir = d; break
	var key: Key = KEY_W if dir == Vector2i.UP else (KEY_D if dir == Vector2i.RIGHT else (KEY_A if dir == Vector2i.LEFT else KEY_S))
	await _key(key)
	_ok(b.cursor == before + dir, "WASD でマスの枠が動く(%s)" % b.cursor)
	await _shot("pc_cursor")
	await _key(KEY_SPACE)
	_ok(b.pending.is_empty() and b.plays.size() == 1 and b.plays[0].get("dir", Vector2i.ZERO) == dir, "Space でマスを決める")
	await _key(KEY_BACKSPACE)
	_ok(b.plays.is_empty(), "Backspace で 1 つ戻す")
	# マウス:札に乗ると上がる(乗った見た目)・右クリックで外す・ホイールは何もしない
	scr = "パソコン・マウス"
	var c0: Button = b.cards[0]
	var y0 := c0.position.y
	await _mouse(c0.get_global_rect().get_center() + Vector2(0, c0.size.y * 0.2))
	_ok(b._hover_card == 0 and c0.position.y < y0 - 1.0, "札に乗ると少し上がる(%.0f → %.0f)" % [y0, c0.position.y])
	_ok(c0.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "押せる物に乗ると指の形")
	await _shot("pc_hover")
	var gi := -1
	for i in hand.size(): if hand[i] == "tomosu": gi = i
	await _key(T.KEYS_CARD[gi])
	_ok(b.plays.size() == 1, "数字キーで「灯す」を選ぶ")
	var zoom := b.board.cam.transform
	await _mouse(get_viewport().get_visible_rect().size * 0.5, MOUSE_BUTTON_WHEEL_UP)
	_ok(b.plays.size() == 1 and b.board.cam.transform == zoom, "ホイールは何もしない")
	await _mouse(get_viewport().get_visible_rect().size * 0.5, MOUSE_BUTTON_RIGHT)
	_ok(b.plays.is_empty(), "右クリックで選びを外す")
	# Enter で決定 → Backspace で取り消す
	await _key(T.KEYS_CARD[gi])
	await _key(KEY_ENTER)
	_ok(b.decided[0], "Enter で決定")
	_ok(b.lbl_keys.text.contains("Backspace"), "決めたあとのキーの案内(%s)" % b.lbl_keys.text.replace("\n", " / "))
	await _key(KEY_BACKSPACE)
	_ok(not b.decided[0], "Backspace で決定を取り消す")
	_check_controls(b.tappables()); _check_fonts(b)
	b.queue_free()
	await _frames(2)

## 縦に細い窓:「横長にしてください」を出す(ふつうの大きさでは出さない)
func _narrow() -> void:
	scr = "縦に細い窓"
	var nn := NarrowNotice.new()
	add_child(nn)
	await _frames(2)
	_ok(not nn.visible, "横長の画面では「横長にしてください」を出さない")
	var vs := get_viewport().get_visible_rect().size
	nn.fit_to(Vector2(vs.y * 0.6, vs.y))       # 縦に細い窓(ブラウザの窓を細くした・縦持ち)の大きさで
	await _frames(2)
	_ok(nn.visible, "縦に細い窓では「横長にしてください」を出す")
	await _shot("narrow")
	nn.fit_to(vs)
	_ok(not nn.visible, "横長にもどすと消える")
	nn.queue_free()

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
		_ok(sp.x >= _tap_min() - 0.01 and sp.y >= _tap_min() - 0.01, "%s が %.0f 以上(%.0f×%.0f)" % [name, _tap_min(), sp.x, sp.y])
		var side := 0.0 if pc else 47.0
		var low := 0.0 if pc else 21.0
		_ok(bb.position.x * k >= side and (W - bb.end.x) * k >= side, "%s が左右の安全な場所の内(左 %.0f・右 %.0f)" % [name, bb.position.x * k, (W - bb.end.x) * k])
		_ok((H - bb.end.y) * k >= low and bb.position.y >= 0.0, "%s が下の安全な場所の内(下 %.0f)" % [name, (H - bb.end.y) * k])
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
	var fmin := T.PC_FS_MIN_PX if pc else T.FS_SMALL_PT
	_ok(small >= fmin - 0.01, "いちばん小さい字が %.0f 以上(%.1f)" % [fmin, small])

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

# 戦いの画面の、盤の上の UI(世界の UI)。BattleScreen.WorldUi の名前で使える
extends RefCounted

const Data := preload("res://rules/data/battle_data.gd")

## 盤の上の UI(世界の UI):敵の頭の上の HP と次のダメージ(ツムギだけ数・ねらう人・ほつれ。ランタは「?」)/
## 予告のマスの敵ごとの形の印(ランタだけ)/自分の立つマスの受けるダメージ/自分の動く先への点線。相棒の札とねらう先は出さない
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
		# 予告のマスの形の印(横 1 列の敵 = 丸・十字の敵 = 四角)。マスの右手前のすみ(立つ物の顔に重ねない)。2 体が重なるマスは横に並べる
		var mk := BattleTheme.px(BattleTheme.INTENT_MARK_PT)
		for k in es.size():
			var e: Dictionary = es[k]
			if e["hp"] <= 0: continue
			for t in e["intent"]:
				var both := false
				for k2 in es.size():
					if k2 != k and es[k2]["hp"] > 0 and es[k2]["intent"].has(t): both = true
				var p := s.board.to_screen(BoardView.tile_world(t) + BattleTheme.INTENT_MARK_AT, sz) + Vector2((mk * 1.05) * (-1 if BattleScreen.mark_of(e) == 0 else 0) if both else 0.0, 0)
				_shape(p, mk, BattleScreen.mark_of(e), BattleScreen.shape_of(e))
		# しっぽのマス(輪)・歯車のマス(矢印)— ランタだけに来る。字もそえる(色だけにしない)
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
		# 敵の頭の上の札:1 行目 形の印・HP/2 行目 次のダメージ(とねらう人)/3 行目 ほつれ(ツムギだけ)
		var fsz := BattleTheme.fs(BattleTheme.FS_SMALL_PT)
		small_px = fsz
		for k in es.size():
			var e: Dictionary = es[k]
			if e["hp"] <= 0 or k >= s.board.enemies.size(): continue
			var lines := ["HP %d" % e["hp"], s.next_text(e)]
			if s.state.get("fray", -1) == k: lines.append(tr("ほつれ ×%d") % Data.FRAY_RATE)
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
			_threads(s.board.dolls[s.seat].position, s.seat, s.picks.plays, BattleTheme.C_ME_THREAD)
			# 自分の立つマスが予告なら、受けるダメージの数(数が見えないときは「?」)
			var goal := s.picks.planned_pos(s.seat, s.picks.plays)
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
		var goal := s.picks.planned_pos(who, ps)
		if goal != s.state["players"][who]["pos"]:
			_dotted(a, s.board.to_screen(BoardView.tile_world(goal), sz), c)
		for p in ps:
			var kind: String = Data.card(p["card"])["kind"]
			if not p.has("target") or not (p["target"] is int) or p["target"] >= s.state["enemies"].size(): continue
			if kind == "attack" and p["target"] < s.board.enemies.size():
				_dotted(a, s.board.to_screen(s.board.enemies[p["target"]].position + Vector3(0, 0.5, 0), sz), c)
			elif kind == "shift":
				_dotted(a, s.board.to_screen(BoardView.tile_world(s.picks.intent_center(p["target"])), sz), c)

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

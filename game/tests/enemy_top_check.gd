# 奥の敵の頭が見切れないかの点検(作者 2026-12-14「スマホ版で敵が画面の上部で見切れてた」):
#   1・2 章の全部の戦い(chapter_data の BATTLES・ボスも)を開き、敵ごとに 3D の形の上の端(AABB の 8 すみを画面に写した いちばん上)をはかる。
#   合格:頭の上の端が画面の中(上から HEAD_MARGIN_PT 以上)で、上の帯の字に重なるなら その字に下地がある(残り秒・知らせ・「ターン n」)。
#   tools/test_ui.sh が 3 つの iPhone の大きさで動かす:
#   godot --path game --resolution 1688x780 res://tests/enemy_top_check.tscn -- --pt=844x390 --out=/tmp [--shot]
# 最後に「OK n・NG m」。--shot で戦いごとに /tmp/enemy_top_<大きさ>_<戦い>.png を撮る。
extends Node

const T := preload("res://scripts/ui/battle_theme.gd")
const LocalNet := preload("res://scripts/battle/local_net.gd")
const CD := preload("res://rules/data/chapter_data.gd")
const HEAD_MARGIN_PT := 2.0

var ok := 0
var ng := 0
var pt_size := Vector2(844, 390)
var out_dir := "/tmp"
var shot := false

func _ready() -> void:
	Gfx.no_save = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pt="):
			var p := a.substr(5).split("x"); pt_size = Vector2(float(p[0]), float(p[1]))
		if a.begins_with("--out="): out_dir = a.substr(6)
		if a == "--shot": shot = true
	Device.force = "touch"
	Gfx.ensure_loaded(); Gfx.settings.lang = "ja"; I18n.set_lang("ja")
	DirAccess.make_dir_recursive_absolute(out_dir)
	for c in BattleScreen.Data.CARDS: CardBook.mark(c)    # はじめての札の窓を出さない
	await _frames(3)
	var tag := "%dx%d" % [pt_size.x, pt_size.y]
	for stage in CD.BATTLES:
		if int(CD.BATTLES[stage].get("chapter", _chapter_of(stage))) > 2: continue
		for seat in [0]:     # 盤の置き方は席で変わらない
			await _check(stage, seat, tag)
	print("OK %d・NG %d" % [ok, ng])
	get_tree().quit(1 if ng > 0 else 0)

func _chapter_of(stage: String) -> int:
	return int(stage.substr(1, 1)) if stage.length() > 1 and stage.substr(1, 1).is_valid_int() else 1

func _check(stage: String, seat: int, tag: String) -> void:
	var net := LocalNet.new(7, seat, stage)
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, seat, net.start_msg())
	for i in 70: await get_tree().process_frame     # 盤の入り(敵が立つ)が終わるまで
	var k := pt_size.y / get_viewport().get_visible_rect().size.y
	var screen := get_viewport().get_visible_rect().size
	var band := _band(b)
	var worst := INF
	for e in b.board.enemies:
		if not is_instance_valid(e) or not e.visible: continue
		var r := _head_rect(b.board, e, screen)
		if r.size == Vector2.ZERO: continue
		var top_pt := r.position.y * k
		worst = minf(worst, top_pt)
		_ok(top_pt >= HEAD_MARGIN_PT, "%s 席 %d:敵の頭の上の端が画面の中(上から %.1f pt)" % [stage, seat, top_pt])
		for it in band:
			var c: Control = it[0]
			var cr := _rect_of(c)
			if not c.is_visible_in_tree() or cr.size.x <= 0.0 or cr.size.y <= 0.0 or not r.intersects(cr): continue
			var plate: Control = it[1]
			_ok(plate != null and plate.is_visible_in_tree(), "%s 席 %d:敵の頭が上の帯の「%s」に重なるなら字に下地(頭 %.1f pt・頭 %s・物 %s)" % [stage, seat, c.name if not (c is Label) else (c as Label).text.replace("\n", " "), top_pt, _scaled(r, k), _scaled(_rect_of(c), k)])
	var tile: Vector2 = b.board.tile_min_size(Vector2i(0, 0), screen) * k
	_ok(tile.x >= T.TAP_MIN_PT - 0.5 and tile.y >= T.TAP_MIN_PT - 0.5, "%s:奥のマスも %d pt 以上(%.1f×%.1f)" % [stage, T.TAP_MIN_PT, tile.x, tile.y])
	print("頭の上の端 %s %s 席 %d:いちばん上 %.1f pt・奥のマス %.1f×%.1f pt" % [tag, stage, seat, worst, tile.x, tile.y])
	if shot and seat == 0:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/enemy_top_%s_%s.png" % [out_dir, tag, stage])
	b.queue_free()
	for i in 3: await get_tree().process_frame

## 物の見える四角(字は字の幅だけ。箱が広い字の札で重なりを多く数えない)
static func _rect_of(c: Control) -> Rect2:
	var g := c.get_global_rect()
	if not (c is Label): return g
	var l := c as Label
	if l.text == "": return Rect2(g.position, Vector2.ZERO)
	var f := l.get_theme_font("font"); var fs := l.get_theme_font_size("font_size")
	var w := 0.0
	for line in l.text.split("\n"): w = maxf(w, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	w = minf(w, g.size.x)
	var x := g.position.x
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_RIGHT: x = g.end.x - w
		HORIZONTAL_ALIGNMENT_CENTER: x = g.position.x + (g.size.x - w) * 0.5
	return Rect2(x, g.position.y, w, g.size.y)

## 上の帯の物 [物, その字の下地(無ければ null)]
func _band(b: BattleScreen) -> Array:
	return [[b.me_face, null], [b.lbl_me, null], [b.me_hp, null], [b.lbl_me_hp, null], [b.lanterns, null], [b.lbl_energy, null],
		[b.lbl_block, null], [b.btn_menu, null], [b.mate_face, null], [b.lbl_partner, null], [b.mate_hp, null], [b.lbl_mate_hp, null],
		[b.lbl_mate_state, null], [b.lbl_stage, b.timer_plate], [b.lbl_timer, b.timer_plate], [b.timer_bar, b.timer_plate],
		[b.lbl_timer_note, b.note_plate], [b.banner, b.banner_plate]]

## 敵の 3D の形の画面での四角(形の AABB の 8 すみを写す)
static func _head_rect(board: BoardView, e: Node3D, screen: Vector2) -> Rect2:
	var r := Rect2()
	var first := true
	for n in _meshes(e):
		var vi := n as VisualInstance3D
		var bb := vi.get_aabb()
		for i in 8:
			var p := board.to_screen(vi.global_transform * bb.get_endpoint(i), screen)
			if first: r = Rect2(p, Vector2.ZERO); first = false
			else: r = r.expand(p)
	return r

static func _meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D and (n as MeshInstance3D).visible: out.append(n)
	for c in n.get_children(): out += _meshes(c)
	return out

func _ok(cond: bool, what: String) -> void:
	if cond: ok += 1
	else: ng += 1; print("NG ", what)

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

static func _scaled(r: Rect2, k: float) -> Rect2:
	return Rect2(r.position * k, r.size * k)

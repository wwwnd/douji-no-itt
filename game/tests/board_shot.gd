# 盤の見た目の撮影(前・後の比較の絵を作る):入り・待つ・攻撃・色がもどる・負けの夜・切り替わりの幕 を撮る。
#   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/board_shot.tscn -- --out=/tmp/fx
# 撮った絵:<out>/fx_<名前>.png。敵とマスの明るさの差(見直し #1:3:1 以上)も出す。
extends Node

const LocalNet := preload("res://scripts/battle/local_net.gd")
var out_dir := "/tmp/fx"

func _ready() -> void:
	Gfx.no_save = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Gfx.ensure_loaded(); Gfx.settings.lang = "ja"; I18n.set_lang("ja")
	for c in BattleScreen.Data.CARDS: CardBook.mark(c)   # はじめての札の窓を出さない(盤を撮る)
	var net := LocalNet.new(7, 0, "c1_second")   # 影ねずみ・錆びた兵隊の戦いから
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 0, net.start_msg())
	await _wait(0.35); await _shot("intro")
	await _wait(1.4); await _shot("idle")
	var bv: BoardView = b.board
	if bv.has_method("anim_attack"):
		bv.anim_attack(0, 0)
		await _wait(0.36); await _shot("attack")
	await _wait(1.0)
	_edge_contrast(bv)
	# 技の光(SKILLVFXFORGE の書き出し)を 1 つずつ
	if bv.has_method("fx_doll"):
		bv.fx_doll("light", 0); await _wait(0.25); await _shot("vfx_light"); await _wait(0.8)
		bv.fx_tiles("shine", [Vector2i(1, 3), Vector2i(2, 3)]); await _wait(0.15); await _shot("vfx_shine"); await _wait(0.8)
		bv.fx_tiles("enemy_hit", [Vector2i(2, 2), Vector2i(3, 2)]); await _wait(0.18); await _shot("vfx_enemy_hit"); await _wait(0.8)
		bv.anim_attack(1, 1, 0.0, true); await _wait(0.33); await _shot("vfx_combo"); await _wait(0.8)
	if bv.has_method("restore_colors"):
		bv.restore_colors(Vector2i(1, 0))
		await _wait(0.2); await _shot("vfx_restore")
		await _wait(0.15); await _shot("restore_mid")
		await _wait(1.2); await _shot("restore_end")
		bv.post.set_shader_parameter("restore_r", 0.0)
		bv.night_falls()
		await _wait(1.2); await _shot("night")
	# 画面の切り替わりの幕(途中)
	var w := ScreenWipe.new(); add_child(w)
	for v in [0.35, 0.7]:
		w.set_progress(v); await _wait(0.05); await _shot("wipe_%d" % int(v * 100))
	get_tree().quit()

## 敵の形の明るさと、まわりのマスの明るさの差(縁のドットを含めた敵の外まわり 2 ドット と その外のマス)
func _edge_contrast(bv: BoardView) -> void:
	var img := get_viewport().get_texture().get_image()
	var scr := Vector2(img.get_size())
	for k in bv.enemies.size():
		var e := bv.enemies[k]
		var p := bv.to_screen(e.position + Vector3(0, 0.45, 0), scr)
		var inner := _lum_at(img, p, 3)
		var outer := _lum_at(img, bv.to_screen(e.position + Vector3(0.55, 0.0, 0.3), scr), 3)
		var c := (maxf(inner, outer) + 0.05) / (minf(inner, outer) + 0.05)
		print("敵 %d の体とマスの明るさの差 %.2f:1(体 %.3f・マス %.3f)" % [k, c, inner, outer])

func _lum_at(img: Image, p: Vector2, r: int) -> float:
	var s := 0.0; var n := 0
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := Vector2i(p) + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= img.get_width() or q.y >= img.get_height(): continue
			s += BattleTheme._lum(img.get_pixelv(q)); n += 1
	return s / maxf(1.0, n)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/fx_%s.png" % [out_dir, name]
	get_viewport().get_texture().get_image().save_png(path)
	print("撮った ", path)

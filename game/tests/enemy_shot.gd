# 敵とボスの形を盤の上で撮る(HAKO の GLB が 盤の大きさ・光・縁どりで どう見えるか)。2 章のボスまでの 敵を 4 枚に。
#   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/enemy_shot.tscn -- --out=/tmp/enemy
# 撮った絵:<out>/enemy_<名前>.png
extends Node

const LocalNet := preload("res://scripts/battle/local_net.gd")
var out_dir := "/tmp/enemy"

const ROSTERS := {
	"ch1": [["shimi_moth", Vector2i(0, 1)], ["ink_hand", Vector2i(2, 1)], ["big_shadow_rat", Vector2i(4, 1)], ["kage_nezumi", Vector2i(1, 2)], ["shimi_moth", Vector2i(3, 2)]],
	"boss1": [["rat_king", Vector2i(0, 1)], ["rat_king", Vector2i(2, 1)], ["rat_king", Vector2i(4, 1)]],
	"ch2": [["wind_dog", Vector2i(0, 1)], ["music_dancer", Vector2i(2, 1)], ["tin_cannon", Vector2i(4, 1)], ["sabi_heitai", Vector2i(1, 2)], ["wind_dog", Vector2i(3, 2)]],
	"boss2": [["wind_general", Vector2i(1, 1)]],
}

func _ready() -> void:
	Gfx.no_save = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Gfx.ensure_loaded(); Gfx.settings.lang = "ja"; I18n.set_lang("ja")
	for c in BattleScreen.Data.CARDS: CardBook.mark(c)   # はじめての札の窓を出さない
	var net := LocalNet.new(7, 0, "c1_second")
	var b := BattleScreen.new()
	add_child(b)
	b.start(net, 0, net.start_msg())
	await _wait(2.0)
	var bv: BoardView = b.board
	for name in ROSTERS:
		for n in bv.dolls + bv.enemies: n.queue_free()
		bv.dolls.clear(); bv.enemies.clear()
		var s: Dictionary = b.state.duplicate(true)
		var es := []
		for r in ROSTERS[name]:
			es.append({"kind": r[0], "pos": r[1], "hp": 10, "mirror": r.size() > 2})
		s["enemies"] = es
		if name == "boss1": s["tied"] = true        # しっぽでつながった 3 体(まん中に王冠・間に結び目)
		if name == "boss2":                         # 歯車のマスと、ねじを巻くターン
			s["gears"] = []
			for c in [Vector2i(0, 3), Vector2i(2, 4), Vector2i(4, 3), Vector2i(1, 4), Vector2i(3, 4)]: s["gears"].append({"pos": c, "dir": Vector2i.RIGHT})
			es[0]["winding"] = true
		bv.set_marks({})
		bv.set_state(s)
		await _wait(0.8); await _shot(name)
		if name == "boss1":     # 王さまの 3 体重ね(横 1 列)
			bv.fx_tiles("rat_crush", [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3)])
			await _wait(0.22); await _shot("vfx_rat_crush"); await _wait(1.0)
		if name == "boss2":     # ねじ巻き中の印 → 十字 2 つ
			await _wait(0.2); await _shot("vfx_winding"); await _wait(1.6)
			var cross := []
			for c in [Vector2i(1, 3), Vector2i(3, 3)]:
				for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]: cross.append(c + d)
			bv.fx_tiles("general_cross", cross)
			await _wait(0.2); await _shot("vfx_general_cross")
	get_tree().quit()

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/enemy_%s.png" % [out_dir, name]
	get_viewport().get_texture().get_image().save_png(path)
	print("撮った ", path)

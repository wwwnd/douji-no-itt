# タイトルと部屋のほかの画面を 1 枚ずつ撮る(縦持ち・横持ちの見くらべ用。スマホ・タッチ)。
#   縦:xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 780x1688 res://tests/scene_shot.tscn -- --out=/tmp/scene
#   横:… --resolution 1688x780 …
# 撮る物(<out>/<名前>.png):章の画面(地図・ごほうび・宝・休む・店・ふしぎ・章の終わり・全部クリア)・2 人の部屋・メニュー・
#   はじめの話(会話・役の紙)・戦い(はじめての札の窓・山札・勝ち・負け)。タイトルと部屋は tools/room_shots.sh
extends Node

const LocalNet := preload("res://scripts/battle/local_net.gd")
const Run := preload("res://rules/run.gd")
const CD := preload("res://rules/data/chapter_data.gd")

var out := "/tmp/scene"

func _ready() -> void:
	ScreenShape.ensure(get_tree())
	Gfx.no_save = true
	Device.force = "touch"
	Gfx.ensure_loaded(); Gfx.settings.lang = "ja"; I18n.set_lang("ja")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	_go.call_deferred()

func _shot(name: String) -> void:
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("撮った ", name)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _go() -> void:
	# ---- 章の画面 ----
	for ph in ["map", "reward", "treasure", "rest", "shop", "event", "chapter_clear", "clear"]:
		var net := LocalNet.new(11, 0, "map2")
		var run: Dictionary = net.m.run
		match ph:
			"reward":
				for i in 2: run["offers"][i] = Run.roll_cards(run, i, CD.REWARD_CARDS, Run._rng(run))
				run["phase"] = "reward"
			"chapter_clear", "clear": run["phase"] = ph
			"map": pass
			_:
				for n in run["map"]["nodes"]:
					if n["kind"] == ph: Run._enter(run, n["id"]); break
		if run["phase"] != ph: print("NG ない ", ph); continue
		StoryBook.mark("chapter_%d" % int(run["chapter"]))
		var rs := RunScreen.new()
		add_child(rs)
		rs.start(net, 0, net.start_msg())
		await _wait(0.6)
		await _shot("run_" + ph)
		if ph == "map":
			rs.open_nest()
			await _wait(1.0)
			await _shot("nest")
		rs.queue_free()
		await _wait(0.1)
	# ---- メニュー ----
	var sp := SettingsPanel.new()
	add_child(sp)
	sp.toggle()
	await _wait(0.6)
	await _shot("menu")
	sp.queue_free()
	await _wait(0.1)
	# ---- はじめの話 ----
	StoryBook.forget()
	var p := Prologue.new()
	var ui := Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(ui)
	ui.add_child(p)
	await _wait(1.2)
	await _shot("prologue_talk")
	for i in Prologue.LINES.size() * 2: p.next(); await _wait(0.25)
	await _wait(1.0)
	for i in p.labels.size() - 1: p.next(); await _wait(0.9)
	await _shot("prologue_roles")
	ui.queue_free()
	await _wait(0.1)
	# ---- 戦い:はじめての札の窓・山札・勝ち・負け ----
	CardBook.forget()
	var bnet := LocalNet.new(11, 0, "c1_first")
	var b := BattleScreen.new()
	add_child(b)
	b.start(bnet, 0, bnet.start_msg())
	await _wait(2.0)
	await _shot("battle_newcard")
	for c in BattleScreen.Data.CARDS: CardBook.mark(c)
	if b.card_window.visible: b.card_window.visible = false
	b.btn_deck.button_pressed = true
	await _wait(0.5)
	await _shot("battle_deck")
	b.btn_deck.button_pressed = false
	b.state["result"] = "win"
	b._show_result("win")
	await _wait(2.5)
	await _shot("battle_win")
	b.queue_free()
	await _wait(0.1)
	var lnet := LocalNet.new(11, 0, "c2_march")
	var b2 := BattleScreen.new()
	add_child(b2)
	b2.start(lnet, 0, lnet.start_msg())
	await _wait(1.5)
	b2.state["result"] = "lose"
	b2._show_result("lose")
	await _wait(3.0)
	await _shot("battle_lose")
	b2._show_wait("left", 60.0)
	await _wait(0.8)
	await _shot("battle_wait")
	print("SCENE SHOT DONE")
	get_tree().quit(0)

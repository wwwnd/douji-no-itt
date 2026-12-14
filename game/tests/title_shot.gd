# タイトルと部屋の画面を撮る(前と後をくらべる絵のため)。背景の 3D の世界(BootAmbience)を作ってからタイトルへ。
#   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/title_shot.tscn -- --out=/tmp/title --tag=after [--server=ws://127.0.0.1:8910]
# 撮る物:<tag>_title.png(メニュー)・<tag>_room.png(部屋のはじめ)・<tag>_room_keypad.png(あいことばを打つ)・<tag>_room_code.png(作った:あいことば)
extends Node

var out := "/tmp/title"
var tag := "shot"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--tag="): tag = a.substr(6)
	Gfx.no_save = true
	_run.call_deferred()

func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self); tree.root.add_child(self)     # 場面が変わっても残る
	var amb = load("res://boot/ambience.gd").ensure(tree)
	await _sec(0.3)
	amb.fade_in(0.2)
	await _sec(1.0)
	tree.change_scene_to_file("res://title.tscn")
	await _sec(0.5)
	var title = tree.current_scene
	while not title._waiting_key: await tree.process_frame
	var k := InputEventKey.new(); k.keycode = KEY_SPACE; k.pressed = true
	Input.parse_input_event(k)
	await _sec(2.5)
	await _shot("title")
	if title.has_method("press_play"): title.press_play()
	else: title._start("new")
	var room = null
	for i in 600:
		await tree.process_frame
		room = _find_room(tree.root)
		if room: break
	await _sec(2.0)
	await _shot("room")
	room.press_join_menu(); room.press_digit("0"); room.press_digit("4")
	await _sec(1.0)
	await _shot("room_keypad")
	room.press_back(); room.press_create()
	for i in 600:
		await tree.process_frame
		if room.mode == RoomScreen.Mode.WAITING: break
	await _sec(1.0)
	await _shot("room_code")
	tree.quit()

func _find_room(n: Node):
	if n is RoomScreen: return n
	for c in n.get_children():
		var r = _find_room(c)
		if r: return r
	return null

func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
	print("撮った ", name)

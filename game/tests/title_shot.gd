# タイトルと部屋の画面を、背景の 3D の世界ごと撮る(作る人・招待のリンクで来た人の 2 つを別々に動かす。tools/room_shots.sh がサーバーと 2 つを立てる)。
#   作る人:  godot --path game --resolution 1688x780 res://tests/title_shot.tscn -- --role=host --out=/tmp/room --code-file=/tmp/room/code.txt --server=ws://… --auto=shot --device=touch --lang=ja --shot-battle=/tmp/room/host_battle.png
#   リンク:  godot … res://tests/title_shot.tscn -- --role=guest --room=1234 --auto=link …(コードは作る人が書いたファイルから)
# 撮る物(<out>/<role>_<名前>.png):host_title(4 つのボタン)・host_created(作った・1 人)・host_both(2 人そろった)・host_look(見た目を選んだ)・
#   guest_title(リンクで来た:タップで部屋に入る)・guest_lobby(タップだけで部屋に入った)・<role>_battle(選んだ見た目の人形。main.gd の --shot-battle)
extends Node

var out := "/tmp/room"
var role := "host"
var code_file := "/tmp/room/code.txt"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--role="): role = a.substr(7)
		if a.begins_with("--code-file="): code_file = a.substr(12)
	Gfx.no_save = true
	RoomScreen.test_page = "https://wwwnd.github.io/douji-no-itt/"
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
	if role == "guest":
		await _sec(1.0)
		await _shot("title")
	var k := InputEventKey.new(); k.keycode = KEY_SPACE; k.pressed = true
	Input.parse_input_event(k)
	var room = null
	if role == "host":
		await _sec(2.0)
		await _shot("title")
		title.press_play()
	for i in 900:
		await tree.process_frame
		room = _find(tree.root, "RoomScreen")
		if room and room.mode == RoomScreen.Mode.LOBBY: break
	if room == null or room.mode != RoomScreen.Mode.LOBBY:
		print("NG: 部屋の待ち合いに入れない"); tree.quit(1); return
	print("ROOM SHOT LOBBY seat %d code %s" % [room.seat, room.net.code])
	await _sec(1.0)
	if role == "host":
		var f := FileAccess.open(code_file, FileAccess.WRITE); f.store_string(room.net.code); f.close()
		room.press_copy_link()
		await _shot("created")
		for i in 3000:
			await tree.process_frame
			if room.here[1]: break
		await _sec(1.0)
		await _shot("both")
		room.press_look(2)
		for i in 600:      # 相棒が見た目を選ぶのを待つ(入った人は 3)
			await tree.process_frame
			if room.looks[1] == 3: break
		await _sec(0.5)
		await _shot("look")
		print("ROOM SHOT LOOKS ", room.looks)
		room.press_start()
	else:
		await _shot("lobby")
		room.press_look(3)
	for i in 3000:     # 戦いの絵(main.gd の --shot-battle)を撮ったら終わる
		await _sec(0.2)
		if FileAccess.file_exists("%s/%s_battle.png" % [out, role]) and _find(tree.root, "BattleScreen"): break
	await _sec(1.0)
	var b = _find(tree.root, "BattleScreen")
	if b: print("ROOM SHOT BATTLE looks ", b.state["players"].map(func(p): return p.get("look")))
	tree.quit()

func _find(n: Node, cls: String):
	if n.get_script() and n.get_script().get_global_name() == cls: return n
	for c in n.get_children():
		var r = _find(c, cls)
		if r: return r
	return null

func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, role, name])
	print("撮った ", role, "_", name)

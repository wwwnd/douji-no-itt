# 起動のロゴの動画を撮る(縦横の比を保って画面いっぱい = cover になっているか・ロゴが切れないか)。
#   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/logo_shot.tscn -- --out=/tmp/room/logo_phone.png [--sec=5]
# 動画の絵の大きさと置き場所も出す(LOGO RECT …)。tools/logo_shots.sh がスマホ・PC の大きさで回す。
extends Node

var out := "/tmp/logo.png"
var sec := 5.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--sec="): sec = float(a.substr(6))
	var logo: Node = load("res://logo.tscn").instantiate()
	add_child(logo)
	await get_tree().create_timer(sec).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	var v = logo.get("video")
	if v: print("LOGO RECT %s view %s" % [v.get_global_rect(), get_viewport().get_visible_rect().size])
	get_tree().quit()

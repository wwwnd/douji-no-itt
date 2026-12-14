# サーバーの起動(画面なし):godot --headless --path game -s res://server/server_main.gd -- --port 8910
# ポート:--port > 環境変数 PORT(公開の置き場所 Render が入れる・docs/設計図/公開.md)> net_data.gd の PORT
extends SceneTree

const NetData = preload("res://net/net_data.gd")
const RoomServer = preload("res://net/room_server.gd")

var server := RoomServer.new()

func _initialize() -> void:
	var port := NetData.PORT
	if OS.get_environment("PORT").is_valid_int():
		port = int(OS.get_environment("PORT"))
	var args := OS.get_cmdline_user_args()
	var k := args.find("--port")
	if k >= 0 and k + 1 < args.size():
		port = int(args[k + 1])
	var err := server.listen(port)
	if err != OK:
		printerr("[server] ポート %d を開けない(%s)" % [port, error_string(err)])
		quit(1)
		return
	print("[server] ws://127.0.0.1:%d で待つ(版 %d)" % [server.port(), NetData.VERSION])
	if OS.get_environment("PORT") != "": print("[server] 環境変数 PORT=%s" % OS.get_environment("PORT"))

func _process(_delta: float) -> bool:
	server.poll(Time.get_ticks_msec() / 1000.0)
	return false

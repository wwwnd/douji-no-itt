# 通信の客(画面もテストも使う)。毎フレーム poll() を呼び、返ったメッセージを見る。
# 使い方は docs/設計図/通信.md
extends RefCounted

const Protocol = preload("res://net/protocol.gd")

var ws := WebSocketPeer.new()
var code := ""    # あいことば(room を受けたら入る)
var seat := -1    # 自分の席(0 = ともし守り・1 = 針子)
var token := ""   # 戻るときの合いかぎ(room を受けたら入る)

func open(url: String) -> Error:
	ws = WebSocketPeer.new()
	return ws.connect_to_url(url)

func is_open() -> bool:
	return ws.get_ready_state() == WebSocketPeer.STATE_OPEN

func is_closed() -> bool:
	return ws.get_ready_state() == WebSocketPeer.STATE_CLOSED

func close() -> void:
	ws.close()

# 届いたメッセージの列(Dictionary。Vector2i は戻してある)
func poll() -> Array:
	ws.poll()
	var out := []
	while ws.get_available_packet_count() > 0:
		var msg := Protocol.decode(ws.get_packet().get_string_from_utf8())
		if msg.is_empty():
			continue
		if msg["t"] == "room":
			code = msg["code"]
			seat = msg["seat"]
			token = msg["token"]
		out.append(msg)
	return out

func send(t: String, body: Dictionary = {}) -> void:
	ws.send_text(Protocol.encode(t, body))

func create_room() -> void:
	send("create")

func join_room(c: String) -> void:
	send("join", {"code": c})

func rejoin() -> void:
	send("rejoin", {"code": code, "token": token})

# plays = resolve_turn の選択と同じ形 [{"card": "aruku", "dir": Vector2i.UP}, ...]
func send_plays(turn: int, plays: Array) -> void:
	send("select", {"turn": turn, "plays": plays})

func send_preview(plays: Array) -> void:
	send("preview", {"plays": plays})

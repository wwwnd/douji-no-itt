# 部屋のサーバー(WebSocket)。サーバーが正:ルールは rules/ の resolve_turn をここで呼ぶ。
# 使い方:var s = RoomServer.new(); s.listen(port); 毎フレーム s.poll(今の秒)。
# 時間はすべて poll に渡された秒で数える(テストで時間を進められる)。
extends RefCounted

const NetData = preload("res://net/net_data.gd")
const Protocol = preload("res://net/protocol.gd")
const Data = preload("res://rules/data/battle_data.gd")
const Setup = preload("res://rules/battle_setup.gd")
const Rules = preload("res://rules/battle_rules.gd")
const SeatView = preload("res://rules/seat_view.gd")
const Run = preload("res://rules/run.gd")

var tcp := TCPServer.new()
var peers := {}   # id → {ws, room, seat, tokens, last, opened, born, closing}
var rooms := {}   # あいことば → 部屋
var now := 0.0
var _next_id := 1
var _rng := RandomNumberGenerator.new()
var log_lines := true

func listen(port: int, bind := "*") -> Error:
	_rng.randomize()
	return tcp.listen(port, bind)

func port() -> int:
	return tcp.get_local_port()

func stop() -> void:
	for id in peers:
		peers[id]["ws"].close()
	peers.clear()
	rooms.clear()
	tcp.stop()

func poll(now_sec: float) -> void:
	now = now_sec
	while tcp.is_connection_available():
		var stream := tcp.take_connection()
		if peers.size() >= NetData.MAX_PEERS:
			stream.disconnect_from_host()
			continue
		var ws := WebSocketPeer.new()
		ws.accept_stream(stream)
		peers[_next_id] = {"ws": ws, "room": "", "seat": -1, "tokens": NetData.RATE_BURST,
			"last": now, "opened": false, "born": now, "closing": false}
		_next_id += 1
	for id in peers.keys():
		_poll_peer(id)
	for code in rooms.keys():
		_tick_room(code)

# ---- つながり ----

func _poll_peer(id: int) -> void:
	var p: Dictionary = peers[id]
	var ws: WebSocketPeer = p["ws"]
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		_gone(id)
		return
	if st == WebSocketPeer.STATE_CONNECTING:
		if now - p["born"] > NetData.HANDSHAKE_SECONDS:
			ws.close()
			_gone(id)
		return
	p["opened"] = true
	if p["closing"]:
		if now - p["kick_at"] >= NetData.KICK_DELAY and st == WebSocketPeer.STATE_OPEN:
			ws.close(1008, "kicked")
		while ws.get_available_packet_count() > 0:
			ws.get_packet()  # 切る人のメッセージは読まずに捨てる
		return
	while ws.get_available_packet_count() > 0 and not p["closing"]:
		var pkt := ws.get_packet()
		if not _spend(p):
			_kick(id, "too_many")
		elif pkt.size() > NetData.MAX_MSG_BYTES:
			_kick(id, "too_big")
		elif not ws.was_string_packet():
			_kick(id, "bad_message")
		else:
			var msg := Protocol.decode(pkt.get_string_from_utf8())
			if msg.is_empty():
				_kick(id, "bad_message")
			elif msg["t"] == "_version":
				_kick(id, "version")
			else:
				_handle(id, msg)

# 送りすぎの点検(ならし RATE_PER_SEC、まとめて RATE_BURST まで)
func _spend(p: Dictionary) -> bool:
	p["tokens"] = min(NetData.RATE_BURST, p["tokens"] + (now - p["last"]) * NetData.RATE_PER_SEC)
	p["last"] = now
	p["tokens"] -= 1.0
	return p["tokens"] >= 0.0

func _send(id: int, t: String, body: Dictionary = {}) -> void:
	if peers.has(id) and not peers[id]["closing"]:
		peers[id]["ws"].send_text(Protocol.encode(t, body))

func _kick(id: int, why: String) -> void:
	_log("切る %d:%s" % [id, why])
	_send(id, "error", {"why": why, "fatal": true})
	peers[id]["closing"] = true  # 知らせが届くよう、少し待ってから閉じる(_poll_peer)
	peers[id]["kick_at"] = now

# つながりが切れた:部屋の席は REJOIN_SECONDS のあいだ空けておく
func _gone(id: int) -> void:
	var p: Dictionary = peers[id]
	peers.erase(id)
	if p["room"] == "" or not rooms.has(p["room"]):
		return
	var room: Dictionary = rooms[p["room"]]
	var seat: Dictionary = room["seats"][p["seat"]]
	if seat["peer"] != id:
		return
	if _ended(room):   # 勝ち負けのあとに切れた = 部屋を出た
		_leave_room(room, p["seat"])
		return
	if _in_lobby(room) and p["seat"] == 1:   # 待ち合いで入った人が切れた = 席をあける(作った人は待ちつづける・ほかの人が入れる)
		_free_guest(room)
		return
	seat["peer"] = -1
	seat["gone_at"] = now
	_log("部屋 %s:席 %d が切れた" % [room["code"], p["seat"]])
	_to_room(room, "partner", {"seat": p["seat"], "status": "left"})

# ---- メッセージ ----

func _handle(id: int, msg: Dictionary) -> void:
	match msg["t"]:
		"create":
			_create(id, msg.get("turn_seconds"), msg.get("look"))
		"join":
			_join(id, msg.get("code"), msg.get("look"))
		"lobby":
			_lobby(id, msg)
		"begin":
			_begin(id)
		"rejoin":
			_rejoin(id, msg.get("code"), msg.get("token"))
		"select":
			_select(id, msg)
		"unselect":
			_unselect(id, msg)
		"preview":
			_preview(id, msg)
		"again":
			_again(id)
		"choose":
			_choose(id, msg)
		"leave":
			_leave(id)
		"pal":
			_pal(id, msg)
		"ping":
			_send(id, "pong")
		_:
			_kick(id, "bad_message")

# turn_seconds = 部屋を作る人が選んだ 1 ターンの秒(TURN_SECONDS_CHOICES のどれか。ほかは TURN_SECONDS)
func _create(id: int, turn_seconds = null, look = null) -> void:
	if peers[id]["room"] != "":
		_send(id, "error", {"why": "already_in_room"})
		return
	if rooms.size() >= 10 ** NetData.CODE_DIGITS / 2:
		_send(id, "error", {"why": "server_full"})
		return
	var code := ""
	while code == "" or rooms.has(code):
		code = str(_rng.randi_range(0, 10 ** NetData.CODE_DIGITS - 1)).pad_zeros(NetData.CODE_DIGITS)
	var ts: int = turn_seconds if turn_seconds is int and Data.TURN_SECONDS_CHOICES.has(turn_seconds) else Data.TURN_SECONDS
	var room := {"code": code, "state": {}, "run": {}, "picks": [null, null], "deadline": 0.0, "again": [false, false], "turn_seconds": ts,
		"looks": [_look(look), 0], "seats": [_new_seat(id), _empty_seat()]}
	rooms[code] = room
	_seat_peer(id, room, 0)
	_log("部屋 %s を作った(1 ターン %d 秒)" % [code, ts])
	_send_lobby(room)

func _join(id: int, code, look = null) -> void:
	if peers[id]["room"] != "":
		_send(id, "error", {"why": "already_in_room"})
		return
	if not (code is String) or not rooms.has(code):
		_send(id, "error", {"why": "no_room"})
		return
	var room: Dictionary = rooms[code]
	if room["seats"][1]["token"] != "":
		_send(id, "error", {"why": "room_full"})
		return
	room["seats"][1] = _new_seat(id)
	room["looks"][1] = _look(look)
	_seat_peer(id, room, 1)
	_log("部屋 %s:2 人そろった(作った人のスタートを待つ)" % code)
	_send_lobby(room)

func _rejoin(id: int, code, token) -> void:
	if peers[id]["room"] != "" or not (code is String) or not rooms.has(code) or not (token is String):
		_send(id, "error", {"why": "no_room"})
		return
	var room: Dictionary = rooms[code]
	for i in 2:
		var seat: Dictionary = room["seats"][i]
		if seat["token"] != "" and seat["token"] == token:
			if seat["peer"] != -1:
				_send(id, "error", {"why": "seat_taken"})
				return
			seat["peer"] = id
			seat["gone_at"] = -1.0
			peers[id]["room"] = code
			peers[id]["seat"] = i
			_send(id, "room", {"code": code, "seat": i, "token": token})
			if not room["state"].is_empty():
				_send(id, "state", _state_body(room, i))
			elif not room["run"].is_empty():
				_send(id, "run", _run_body(room, i))
			else:
				_send(id, "lobby", _lobby_body(room))
			if _ended(room) and room["again"].has(true):
				_send(id, "again", {"seat": room["again"].find(true), "ready": room["again"]})
			_to_room(room, "partner", {"seat": i, "status": "back"}, id)
			return
	_send(id, "error", {"why": "bad_token"})

func _select(id: int, msg: Dictionary) -> void:
	var plays = Protocol.check_plays(msg.get("plays"))
	if plays == null:
		_kick(id, "bad_message")
		return
	var room = _room_of(id)
	if room == null or room["state"].is_empty():
		_send(id, "error", {"why": "not_started"})
		return
	if _ended(room):
		_send(id, "error", {"why": "ended"})
		return
	var seat: int = peers[id]["seat"]
	if msg.get("turn") != room["state"]["turn"]:
		_send(id, "error", {"why": "wrong_turn"})
		return
	if room["picks"][seat] != null:
		_send(id, "error", {"why": "already_decided"})
		return
	room["picks"][seat] = plays
	_to_room(room, "decided", {"seat": seat, "turn": room["state"]["turn"]})
	if room["picks"][0] != null and room["picks"][1] != null:
		_resolve(room)

# 決定の取り消し(相棒を待っているあいだだけ。2 人そろうとすぐ解決するので、そのあとは来ない)
func _unselect(id: int, msg: Dictionary) -> void:
	var room = _room_of(id)
	if room == null or room["state"].is_empty() or _ended(room):
		_send(id, "error", {"why": "not_started"})
		return
	var seat: int = peers[id]["seat"]
	if msg.get("turn") != room["state"]["turn"] or room["picks"][seat] == null:
		_send(id, "error", {"why": "wrong_turn"})
		return
	room["picks"][seat] = null
	_to_room(room, "undecided", {"seat": seat, "turn": room["state"]["turn"]})

# 相棒が「選んでいる」ことだけ渡す(札は見せない。n = 選んでいる枚数。ルールには使わない)
func _preview(id: int, msg: Dictionary) -> void:
	var room = _room_of(id)
	var n = msg.get("n")
	if not (n is int) or n < 0 or n > NetData.MAX_PLAYS:
		_kick(id, "bad_message")
		return
	if room != null:
		_to_room(room, "preview", {"seat": peers[id]["seat"], "n": n}, id)

# 勝ち負けのあとの「次へ」(勝ち → ごほうび)/「もう一度」(負け → この章のはじめから)/全部クリアのあとの「はじめから」。
# 2 人とも押したら同じ部屋・同じ席・新しい種で始まる
func _again(id: int) -> void:
	var room = _room_of(id)
	if room == null or not (_ended(room) or room["run"].get("phase", "") == "clear"):
		_send(id, "error", {"why": "not_ended"})
		return
	var seat: int = peers[id]["seat"]
	room["again"][seat] = true
	_to_room(room, "again", {"seat": seat, "ready": room["again"]})
	if room["again"][0] and room["again"][1]:
		_after_battle(room)

# 2 人とも「次へ」/「もう一度」:戦いの結果を 1 回(ラン)に入れる(勝ち → ごほうび・負け → 章のはじめから)。全部クリアのあとは新しい 1 回
func _after_battle(room: Dictionary) -> void:
	room["again"] = [false, false]
	if room["run"].get("phase", "") == "clear":
		room["run"] = Run.new_run(_rng.randi(), 1, room["looks"])
	else:
		room["run"]["battle"] = room["state"]
		Run.finish_battle(room["run"])
	room["state"] = {}
	room["picks"] = [null, null]
	_log("部屋 %s:%s(%d 章)" % [room["code"], room["run"]["phase"], room["run"]["chapter"]])
	_send_run(room)

# 地図・ごほうび・休む・宝・店・ふしぎの選び。step がちがう(古い画面の選び)なら wrong_step
func _choose(id: int, msg: Dictionary) -> void:
	var room = _room_of(id)
	var pick = msg.get("pick")
	if not (pick is String) or pick.length() > NetData.MAX_PICK_LEN:
		_kick(id, "bad_message")
		return
	if room == null or room["run"].is_empty() or not room["state"].is_empty():
		_send(id, "error", {"why": "not_started"})
		return
	if msg.get("step") != room["run"]["step"]:
		_send(id, "error", {"why": "wrong_step"})
		return
	var why := Run.choose(room["run"], peers[id]["seat"], pick)
	if why != "":
		_send(id, "error", {"why": why})
		return
	_send_run(room)

# 2 人の部屋(scripts/nest.gd):形だけ見て、そのまま相棒へ渡す(ルールには使わない・サーバーは覚えない)
func _pal(id: int, msg: Dictionary) -> void:
	if not (msg.get("kind") in NetData.PAL_KINDS) or not (msg.get("id") is String) or str(msg["id"]).length() > 32:
		_kick(id, "bad_message")
		return
	var room = _room_of(id)
	if room == null: return
	var body := msg.duplicate()
	body.erase("t"); body.erase("v")
	_to_room(room, "pal", body, id)

# 1 回の今を 2 人に送る。戦いに入ったら戦いを始める("start")
func _send_run(room: Dictionary) -> void:
	if room["run"]["phase"] == "battle":
		_begin_battle(room)
		return
	_to_seats(room, "run", func(i): return _run_body(room, i))

func _run_body(room: Dictionary, i: int) -> Dictionary:
	return {"run": Run.view_for(room["run"], i)}

# 部屋を出る(勝ち負けのあとの「タイトルへ」)。残った人に知らせて部屋を消す
func _leave(id: int) -> void:
	var room = _room_of(id)
	if room == null:
		return
	_leave_room(room, peers[id]["seat"])

func _leave_room(room: Dictionary, seat: int) -> void:
	if _in_lobby(room) and seat == 1:   # 待ち合いで入った人が出た:部屋は残し、席をあける
		_log("部屋 %s:入った人が待ち合いから出た" % room["code"])
		if peers.has(room["seats"][1]["peer"]):
			peers[room["seats"][1]["peer"]]["room"] = ""
			peers[room["seats"][1]["peer"]]["seat"] = -1
		_free_guest(room)
		return
	_log("部屋 %s:席 %d が出た" % [room["code"], seat])
	var s: Dictionary = room["seats"][seat]
	if peers.has(s["peer"]):
		peers[s["peer"]]["room"] = ""
		peers[s["peer"]]["seat"] = -1
	s["peer"] = -1
	_close_room(room, "partner_left")

# ---- 部屋 ----

func _empty_seat() -> Dictionary:
	return {"peer": -1, "token": "", "gone_at": -1.0}

func _new_seat(id: int) -> Dictionary:
	return {"peer": id, "token": Crypto.new().generate_random_bytes(12).hex_encode(), "gone_at": -1.0}

func _seat_peer(id: int, room: Dictionary, i: int) -> void:
	peers[id]["room"] = room["code"]
	peers[id]["seat"] = i
	_send(id, "room", {"code": room["code"], "seat": i, "token": room["seats"][i]["token"]})

func _room_of(id: int):
	var code: String = peers[id]["room"]
	return rooms.get(code)

func _ended(room: Dictionary) -> bool:
	return not room["state"].is_empty() and room["state"]["result"] != ""

# ---- 待ち合い(部屋を作ってから、作った人が「スタート」を押すまで)----
# 2 人とも人形の見た目(0〜LOOK_COUNT-1)を選べる。1 ターンの秒は作った人だけ。2 人そろって作った人の begin で 1 回が始まる。

func _in_lobby(room: Dictionary) -> bool:
	return room["run"].is_empty() and room["state"].is_empty()

static func _look(v) -> int:
	return int(v) if (v is int or v is float) and int(v) >= 0 and int(v) < NetData.LOOK_COUNT else 0

func _lobby_body(room: Dictionary) -> Dictionary:
	var here := []
	for s in room["seats"]: here.append(s["token"] != "")
	return {"code": room["code"], "here": here, "looks": room["looks"].duplicate(), "turn_seconds": room["turn_seconds"]}

func _send_lobby(room: Dictionary) -> void:
	_to_room(room, "lobby", _lobby_body(room))

func _free_guest(room: Dictionary) -> void:
	room["seats"][1] = _empty_seat()
	room["looks"][1] = 0
	_send_lobby(room)

# 見た目(自分の席の分)・1 ターンの秒(作った人だけ)を変える → 2 人に "lobby"
func _lobby(id: int, msg: Dictionary) -> void:
	var room = _room_of(id)
	if room == null or not _in_lobby(room):
		_send(id, "error", {"why": "bad_phase"})
		return
	var seat: int = peers[id]["seat"]
	var look = msg.get("look")
	var ts = msg.get("turn_seconds")
	if look != null and not ((look is int or look is float) and int(look) >= 0 and int(look) < NetData.LOOK_COUNT):
		_send(id, "error", {"why": "bad_pick"})
		return
	if ts != null and (seat != 0 or not ((ts is int or ts is float) and Data.TURN_SECONDS_CHOICES.has(int(ts)))):
		_send(id, "error", {"why": "not_host" if seat != 0 else "bad_pick"})
		return
	if look != null: room["looks"][seat] = int(look)
	if ts != null: room["turn_seconds"] = int(ts)
	_send_lobby(room)

# 作った人の「スタート」:2 人そろっていれば 1 回が始まる
func _begin(id: int) -> void:
	var room = _room_of(id)
	if room == null or not _in_lobby(room):
		_send(id, "error", {"why": "bad_phase"})
		return
	if peers[id]["seat"] != 0:
		_send(id, "error", {"why": "not_host"})
		return
	if room["seats"][1]["token"] == "" or room["seats"][1]["peer"] == -1:
		_send(id, "error", {"why": "not_ready"})
		return
	_start(room)

# 2 人そろってスタート:新しい 1 回(1 章の地図から)
func _start(room: Dictionary) -> void:
	room["run"] = Run.new_run(_rng.randi(), 1, room["looks"])
	room["state"] = {}
	room["picks"] = [null, null]
	room["again"] = [false, false]
	_log("部屋 %s:1 回が始まった" % room["code"])
	_send_run(room)

func _begin_battle(room: Dictionary) -> void:
	room["state"] = room["run"]["battle"]
	room["deadline"] = _next_deadline(room)
	room["picks"] = [null, null]
	room["again"] = [false, false]
	_log("部屋 %s:戦いが始まった(%d 章 %d/%d %s)" % [room["code"], room["state"]["chapter"], room["state"]["stage"], room["state"]["stages"], room["state"].get("key", "")])
	_to_seats(room, "start", func(i): return _state_body(room, i))

# 時間なしのステージ(練習)は締め切りなし
func _next_deadline(room: Dictionary) -> float:
	return now + room["turn_seconds"] if Setup.timed(room["state"]) else INF

# 席 i に送る状態(見える物だけ)。時間なしのステージは turn_seconds = 0・seconds_left = 0
func _state_body(room: Dictionary, i: int) -> Dictionary:
	var timed := Setup.timed(room["state"])
	return {"state": Protocol.seat_view(room["state"], i), "turn": room["state"]["turn"],
		"seconds_left": max(0.0, room["deadline"] - now) if timed else 0.0, "turn_seconds": room["turn_seconds"] if timed else 0,
		"decided": room["picks"].map(func(x): return x != null)}

func _resolve(room: Dictionary) -> void:
	var turn: int = room["state"]["turn"]
	var r := Rules.resolve_turn(room["state"], room["picks"])
	room["state"] = r["state"]
	room["picks"] = [null, null]
	room["deadline"] = _next_deadline(room)
	_to_seats(room, "turn", func(i):
		var body := _state_body(room, i)
		body["resolved"] = turn
		body["events"] = SeatView.events_for(r["events"], i)
		return body)
	if room["state"]["result"] != "":   # 終わり:部屋は REMATCH_SECONDS 残す(もう一度を待つ)
		_log("部屋 %s:%s" % [room["code"], room["state"]["result"]])
		room["deadline"] = now + NetData.REMATCH_SECONDS

func _tick_room(code: String) -> void:
	var room: Dictionary = rooms[code]
	for i in 2:
		var seat: Dictionary = room["seats"][i]
		if seat["peer"] == -1 and seat["gone_at"] >= 0.0 and now - seat["gone_at"] > NetData.REJOIN_SECONDS:
			_close_room(room, "partner_timeout")
			return
	if _ended(room):
		if now >= room["deadline"]:
			_log("部屋 %s:もう一度が来なかった" % code)
			_close_room(room, "rematch_timeout")
	elif not room["state"].is_empty() and now >= room["deadline"]:
		_log("部屋 %s:時間切れ(%d 章 %d)" % [code, room["state"]["chapter"], room["state"]["stage"]])
		_resolve(room)  # 時間切れ:出していない人は「出さない」(時間なしのステージは締め切りが INF なので来ない)

func _close_room(room: Dictionary, why: String) -> void:
	if why != "":
		_to_room(room, "closed", {"why": why})
	for s in room["seats"]:
		if s["peer"] != -1 and peers.has(s["peer"]):
			peers[s["peer"]]["room"] = ""
			peers[s["peer"]]["seat"] = -1
	rooms.erase(room["code"])

# 席ごとにちがう中身を送る(make.call(席) → body)
func _to_seats(room: Dictionary, t: String, make: Callable) -> void:
	for i in 2:
		var s: Dictionary = room["seats"][i]
		if s["peer"] != -1:
			_send(s["peer"], t, make.call(i))

func _to_room(room: Dictionary, t: String, body: Dictionary, except := -1) -> void:
	for s in room["seats"]:
		if s["peer"] != -1 and s["peer"] != except:
			_send(s["peer"], t, body)

func _log(s: String) -> void:
	if log_lines:
		print("[server] ", s)

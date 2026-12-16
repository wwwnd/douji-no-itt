# 通信の客(画面もテストも使う)。毎フレーム poll() を呼び、返ったメッセージを見る。
# 使い方は docs/設計図/通信.md
extends RefCounted

const Protocol = preload("res://net/protocol.gd")

var ws := WebSocketPeer.new()
var code := ""    # あいことば(room を受けたら入る)
var seat := -1    # 自分の席(0 = ランタ・1 = ツムギ)
var token := ""   # 戻るときの合いかぎ(room を受けたら入る)
var url := ""     # つないだ先(切れたときに同じ所へ戻る)

const NetData = preload("res://net/net_data.gd")

var _last_send := 0.0

# つなぐ先:起動の引数 --server=ws://… > ブラウザ版のページの ?server=… > ブラウザ版は net_data.gd の WEB_SERVER_URL・ほかは SERVER_URL
# (https のページからは wss:// にしかつなげない。ws://127.0.0.1 は手もとの試しなので通る)
static func server_url() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--server="):
			return a.substr(9)
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('server') || ''", true)
		if q is String and q != "":
			return q
		if NetData.WEB_SERVER_URL != "":
			return NetData.WEB_SERVER_URL
	return NetData.SERVER_URL

# 招待のリンクで開いたとき(ブラウザ版のページの ?room=1234・試しは --room=1234)のあいことば。無ければ ""
static func invite_code() -> String:
	var c := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="): c = a.substr(7)
	if c == "" and OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('room') || ''", true)
		if q is String: c = q
	c = c.strip_edges()
	return c if c.length() == NetData.CODE_DIGITS and c.is_valid_int() else ""

# 招待のリンクを使ったあと、ページの URL から ?room= を消す(読みこみ直し・タイトルに戻ったときに また入らない)
static func forget_invite() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(function(){var u=new URL(location.href);u.searchParams.delete('room');history.replaceState(null,'',u.pathname+u.search+u.hash)})()", true)

# 招待のリンク:ページの URL + ?room=あいことば。つなぐ先が既定(WEB_SERVER_URL)でなければ &server= もつける
static func invite_link(page: String, code: String, server: String) -> String:
	var link := page + "?room=" + code
	if server != "" and server != NetData.WEB_SERVER_URL:
		link += "&server=" + server.uri_encode()
	return link

func open(to: String) -> Error:
	url = to
	ws = WebSocketPeer.new()
	_last_send = Time.get_ticks_msec() / 1000.0
	return ws.connect_to_url(to)

func is_open() -> bool:
	return ws.get_ready_state() == WebSocketPeer.STATE_OPEN

func is_closed() -> bool:
	return ws.get_ready_state() == WebSocketPeer.STATE_CLOSED

func close() -> void:
	ws.close()

# 届いたメッセージの列(Dictionary。Vector2i は戻してある)。しばらく何も送っていなければ ping を送る(pong は返さない)
func poll() -> Array:
	ws.poll()
	if is_open() and Time.get_ticks_msec() / 1000.0 - _last_send > NetData.PING_SECONDS:
		send("ping")
	var out := []
	while ws.get_available_packet_count() > 0:
		var msg := Protocol.decode(ws.get_packet().get_string_from_utf8())
		if msg.is_empty() or msg["t"] == "pong":
			continue
		if msg["t"] == "room":
			code = msg["code"]
			seat = msg["seat"]
			token = msg["token"]
		out.append(msg)
	return out

func send(t: String, body: Dictionary = {}) -> void:
	_last_send = Time.get_ticks_msec() / 1000.0
	ws.send_text(Protocol.encode(t, body))

# turn_seconds = 1 ターンの秒(rules/data の TURN_SECONDS_CHOICES のどれか)・look = 自分の人形の見た目(0〜3。-1 = 送らない)
# me = 端末の印(2 人のセーブの見分け。scripts/nest.gd の me。"" = 送らない)
# → "room" のあと "lobby"(待ち合い)。2 人そろっても始まらない:作った人が send_begin() で始める
func create_room(turn_seconds := 0, look := -1, me := "") -> void:
	var body := {}
	if turn_seconds > 0: body["turn_seconds"] = turn_seconds
	if look >= 0: body["look"] = look
	if me != "": body["me"] = me
	send("create", body)

func join_room(c: String, look := -1, me := "") -> void:
	var body := {"code": c}
	if look >= 0: body["look"] = look
	if me != "": body["me"] = me
	send("join", body)

# 待ち合いで:自分の見た目(look 0〜3)・1 ターンの秒(作った人だけ)を変える。-1 / 0 は送らない → 2 人に "lobby"
func send_lobby(look := -1, turn_seconds := 0) -> void:
	var body := {}
	if look >= 0: body["look"] = look
	if turn_seconds > 0: body["turn_seconds"] = turn_seconds
	send("lobby", body)

# 作った人の「スタート」(2 人そろっているとき)→ 2 人に "run"(1 章の地図)。resume = 「つづきから」(2 人のセーブの続きの場面)
func send_begin(resume := false) -> void:
	send("begin", {"resume": true} if resume else {})

# 待ち合いで:この 2 人のセーブを出す(save = rules/run_save.gd の形・marks = セーブの席ごとの印・at = しまった時)→ 2 人に "lobby"(resume)
func send_offer(save: Dictionary, marks: Array, at: int) -> void:
	send("offer", {"save": save, "marks": marks, "at": at})

func rejoin() -> void:
	send("rejoin", {"code": code, "token": token})

# plays = resolve_turn の選択と同じ形 [{"card": "aruku", "dir": Vector2i.UP}, ...]
func send_plays(turn: int, plays: Array) -> void:
	send("select", {"turn": turn, "plays": plays})

# 決定の取り消し(相棒を待っているあいだ)→ 2 人に "undecided"
func send_unselect(turn: int) -> void:
	send("unselect", {"turn": turn})

# 選んでいる途中(札は送らない。n = 選んだ枚数)→ 相棒に "preview" {seat, n}
func send_preview(n: int) -> void:
	send("preview", {"n": n})

# 勝ち負けのあと:「次へ」/「もう一度」(2 人とも送ると同じ部屋で次のステージ・負けたら 1 からの "start")
func send_again() -> void:
	send("again")

# 地図・ごほうび・休む・宝・店・ふしぎの選び(step = 届いた run の step。pick の形は rules/run.gd の choose)
func send_choose(step: int, pick: String) -> void:
	send("choose", {"step": step, "pick": pick})

# 2 人の部屋(scripts/nest.gd):body = {kind, id, …} → 相棒に "pal"(サーバーは中を見ない)
func send_pal(body: Dictionary) -> void:
	send("pal", body)

# 勝ち負けのあと:部屋を出る(相棒に "closed" partner_left)
func leave() -> void:
	send("leave")

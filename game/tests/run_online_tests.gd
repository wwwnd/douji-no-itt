# 通信の通しの試し。godot --headless --path game -s res://tests/run_online_tests.gd [-- --url ws://...]
# 手もとにサーバーを立て(テストごとに新しく)、頭なしの客 2 つ(WebSocketPeer)でつなぐ。
# --url があれば、外で動いているサーバー(server_main)にも 通しの 1 戦 をする。最後に「OK n・NG m」。
extends SceneTree

const RoomServer = preload("res://net/room_server.gd")
const NetClient = preload("res://net/net_client.gd")
const NetData = preload("res://net/net_data.gd")
const Data = preload("res://rules/data/battle_data.gd")
const Setup = preload("res://rules/battle_setup.gd")

var ok := 0
var ng := 0
var current := ""
var server = null        # 手もとのサーバー(外のときは null)
var url := ""
var offset := 0.0        # テストで進めた時間(秒)
var clients := []

class Cl:
	var net = NetClient.new()
	var inbox := []
	var name := ""

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--url")
	var ext := args[k + 1] if k >= 0 and k + 1 < args.size() else ""
	for m in get_method_list():
		if m["name"].begins_with("test_"):
			_run(m["name"], "")
	if ext != "":
		_run("test_full_battle", ext)
	print("OK %d・NG %d" % [ok, ng])
	quit(1 if ng > 0 else 0)

func _run(name: String, ext: String) -> void:
	current = name + (" (外のサーバー)" if ext != "" else "")
	offset = 0.0
	clients.clear()
	if ext == "":
		server = RoomServer.new()
		server.log_lines = false
		server.listen(0, "127.0.0.1")
		url = "ws://127.0.0.1:%d" % server.port()
	else:
		server = null
		url = ext
	call(name)
	for c in clients:
		c.net.close()
	pump_for(0.1)
	if server != null:
		server.stop()

# ---- 小道具 ----

func check(cond: bool, what: String) -> void:
	if cond:
		ok += 1
	else:
		ng += 1
		print("NG: %s — %s" % [current, what])

func same(got, want, what: String) -> void:
	check(got == want, "%s(出た %s / ほしい %s)" % [what, str(got), str(want)])

func now() -> float:
	return Time.get_ticks_msec() / 1000.0 + offset

func pump() -> void:
	if server != null:
		server.poll(now())
	for c in clients:
		c.inbox.append_array(c.net.poll())
	OS.delay_msec(2)

func pump_for(sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < end:
		pump()

func client(name: String) -> Cl:
	var c := Cl.new()
	c.name = name
	c.net.open(url)
	clients.append(c)
	var end := Time.get_ticks_msec() + 3000
	while not c.net.is_open() and Time.get_ticks_msec() < end:
		pump()
	check(c.net.is_open(), "%s がつながる" % name)
	return c

# 種類 t のメッセージが来るまで待って取り出す(来なければ {})
func wait(c: Cl, t: String, sec := 3.0) -> Dictionary:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while true:
		for i in c.inbox.size():
			if c.inbox[i]["t"] == t:
				var m: Dictionary = c.inbox[i]
				c.inbox.remove_at(i)
				return m
		if Time.get_ticks_msec() >= end:
			return {}
		pump()
	return {}

func closed_soon(c: Cl, sec := 3.0) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while not c.net.is_closed() and Time.get_ticks_msec() < end:
		pump()
	return c.net.is_closed()

# 部屋を作って 2 人入るまで。[A, B, start(A), start(B)]
func pair(turn_seconds := 0) -> Array:
	var a := client("A")
	var b := client("B")
	a.net.create_room(turn_seconds)
	var room := wait(a, "room")
	same(str(room.get("code", "")).length(), NetData.CODE_DIGITS, "あいことばは 4 けた")
	b.net.join_room(room.get("code", ""))
	var rb := wait(b, "room")
	same(rb.get("seat"), 1, "入った人は席 1")
	return [a, b, wait(a, "start"), wait(b, "start")]

# 手札から決める簡単な AI(縫う → 生きている最初の敵、歩くは上下に 1 枚)
static func pick(state: Dictionary, seat: int) -> Array:
	var p: Dictionary = state["players"][seat]
	var target := -1
	for k in state["enemies"].size():
		if state["enemies"][k]["hp"] > 0:
			target = k
			break
	var out := []
	var energy: int = p["energy"]
	if p["hand"].has("aruku"):
		out.append({"card": "aruku", "dir": Vector2i.UP if state["turn"] % 2 == 1 else Vector2i.DOWN})
		energy -= 1
	for c in p["hand"]:
		if energy > 0 and c == "nuu" and target >= 0:
			out.append({"card": "nuu", "target": target})
			energy -= 1
	return out

# ---- テスト ----

func test_full_battle() -> void:
	var r := pair()
	var a: Cl = r[0]
	var b: Cl = r[1]
	var sa: Dictionary = r[2]
	var sb: Dictionary = r[3]
	check(not sa.is_empty() and not sb.is_empty(), "2 人そろうと 2 人に start が届く")
	if sa.is_empty() or sb.is_empty():
		return
	same(_common(sa["state"]), _common(sb["state"]), "2 人に同じ結果の形(HP・場所・敵)")
	check(not sa["state"].has("rng_state") and not sa["state"].has("seed"), "乱数の種は送らない")
	check(not sa["state"]["players"][0].has("draw") and sa["state"]["players"][0].has("draw_count"), "山札の並びは送らない(枚数だけ)")
	check(sa["state"]["players"][0]["pos"] is Vector2i, "場所は Vector2i に戻る")
	same(sa["state"]["stage"], 1, "ステージ 1 から")
	same(sa["turn_seconds"], 0, "ステージ 1 は時間なし(練習)")
	same(sa["seconds_left"], 0.0, "時間なしは残り秒 0")
	var state := play_to_end(a, b, sa["state"], true)
	check(state["result"] in ["win", "lose"], "勝ち負けまで行く(%s)" % state["result"])
	if server != null:
		same(server.rooms.size(), 1, "終わった部屋は「もう一度」のために残る")

# 勝ち負けまで 2 人で出しつづける。終わりの状態を返す(届かなければ {"result": ""})
func play_to_end(a: Cl, b: Cl, state: Dictionary, careful := false) -> Dictionary:
	var turns := 0
	while state["result"] == "" and turns < 30:
		turns += 1
		a.net.send_plays(state["turn"], pick(state, 0))
		var d := wait(b, "decided")
		if careful: check(not d.is_empty(), "相棒が決めたことが届く(%d)" % turns)
		b.net.send_plays(state["turn"], pick(state, 1))
		var ta := wait(a, "turn")
		var tb := wait(b, "turn")
		if ta.is_empty() or tb.is_empty():
			check(false, "ターン %d の結果が届かない" % turns)
			return {"result": ""}
		if careful:
			same(_common(ta["state"]), _common(tb["state"]), "2 人に同じ結果(%d)" % turns)
			_check_seat_body(ta, 0, "ターン %d" % turns)
			_check_seat_body(tb, 1, "ターン %d" % turns)
			same(ta["resolved"], state["turn"], "解決したターンの番号")
			check(ta["events"].size() > 0, "できごとがある(%d)" % turns)
			if turns <= 3:
				check(ta["state"]["turn"] == state["turn"] + 1 or ta["state"]["result"] != "", "ターンが進む(%d)" % turns)
		state = ta["state"]
	if careful: check(turns >= 3, "3 ターン以上つづいた(%d)" % turns)
	for c in [a, b]: c.inbox = c.inbox.filter(func(m): return m["t"] != "decided")
	return state

# 2 人に同じに見える所(結果):HP・場所・敵の HP と場所・ターン・勝ち負け
static func _common(st: Dictionary) -> String:
	return var_to_str([st["turn"], st["result"], st.get("stage"), st["players"].map(func(p): return [p["hp"], p["pos"], p["block"]]),
		st["enemies"].map(func(e): return [e["kind"], e["hp"], e["pos"]])])

static func _deep_has(v, key: String) -> bool:
	if v is Dictionary:
		for k in v:
			if str(k) == key or _deep_has(v[k], key): return true
	elif v is Array:
		for x in v:
			if _deep_has(x, key): return true
	return false

# 席ごとに送られる物を確かめる(ともし守り = マスだけ・針子 = 数とねらう人とほつれだけ・相手の手札なし)
func _check_seat_body(m: Dictionary, seat: int, what: String) -> void:
	var st: Dictionary = m["state"]
	var evs: Array = m.get("events", [])
	check(not st["players"][1 - seat].has("hand") and st["players"][1 - seat].has("hand_count"), "%s:相手の手札は送らない(席 %d)" % [what, seat])
	check(st["players"][seat].has("hand"), "%s:自分の手札は届く(席 %d)" % [what, seat])
	if seat == 0:
		check(not _deep_has(st, "dmg") and not _deep_has(st, "aim") and not _deep_has(st, "fray"), "%s:ともし守りに dmg・aim・ほつれを送らない" % what)
		check(not _deep_has(evs, "dmg") and not _deep_has(evs, "aim"), "%s:ともし守りのできごとに dmg・aim が無い" % what)
	else:
		check(not _deep_has(st, "intent"), "%s:針子に予告のマスを送らない" % what)
		check(evs.filter(func(e): return e["type"] in ["intent", "shift"]).all(func(e): return not e.has("tiles") and not e.has("intent")), "%s:針子のできごとに予告のマスが無い" % what)
		check(st["enemies"].all(func(e): return e["hp"] <= 0 or (e.has("dmg") and e.has("aim"))), "%s:針子に次のダメージとねらう人" % what)
		check(st.has("fray"), "%s:針子にほつれ" % what)
	for e in evs:
		if e["type"] == "draw" and e["who"] != seat:
			check(not e.has("cards"), "%s:相手の引いた札は送らない" % what)

# 部屋を作って 2 人で 1 戦を終えるまで。[A, B, 終わりの状態]
func ended_pair() -> Array:
	var r := pair()
	if r[2].is_empty():
		return [r[0], r[1], {"result": ""}]
	var st := play_to_end(r[0], r[1], r[2]["state"])
	check(st["result"] in ["win", "lose"], "1 戦目が勝ち負けまで行く")
	return [r[0], r[1], st]

func test_join_bad_code() -> void:
	var a := client("A")
	a.net.join_room("12345")
	same(wait(a, "error").get("why"), "no_room", "ない部屋には入れない")
	a.net.join_room("0000" if server.rooms.is_empty() else "x")
	same(wait(a, "error").get("why"), "no_room", "ない部屋には入れない(2)")

func test_room_full() -> void:
	var r := pair()
	var c := client("C")
	c.net.join_room(r[0].net.code)
	same(wait(c, "error").get("why"), "room_full", "3 人目は入れない")

func test_wrong_turn() -> void:
	var r := pair()
	r[0].net.send_plays(99, [])
	same(wait(r[0], "error").get("why"), "wrong_turn", "ちがうターンの選択は受けない")
	r[0].net.send_plays(1, [])
	r[0].net.send_plays(1, [])
	same(wait(r[0], "error").get("why"), "already_decided", "2 回目の決定は受けない")

# 手もとのサーバーの部屋をステージ n にする(時間ありのステージの試し)
func to_stage(code: String, n: int) -> void:
	var room: Dictionary = server.rooms[code]
	room["state"] = Setup.new_stage(5, n)
	room["deadline"] = now() + room["turn_seconds"]

func test_timeout_is_pass() -> void:
	var r := pair()
	var a: Cl = r[0]
	to_stage(a.net.code, 3)
	a.net.send_plays(1, [])
	wait(r[1], "decided")
	offset += Data.TURN_SECONDS + 1
	var t := wait(a, "turn")
	check(not t.is_empty(), "%d 秒で時間切れ → ターンが進む" % Data.TURN_SECONDS)
	same(t.get("turn_seconds"), Data.TURN_SECONDS, "ステージ 3 は秒あり")
	var passed: Array = t.get("events", []).filter(func(e): return e["type"] == "pass" and e["who"] == 1)
	same(passed.size(), 1, "出さなかった人は「何もしない」")

# 部屋を作る人が 1 ターンの秒(20・30・45)を選ぶ。ステージ 3 から 2 人に同じ秒が届き、その秒で時間切れ
func test_turn_seconds_choice() -> void:
	var r := pair(45)
	same(r[2].get("turn_seconds"), 0, "ステージ 1 は時間なし(選んだ秒は使わない)")
	to_stage(r[0].net.code, 3)
	r[0].net.send_plays(1, [])
	wait(r[1], "decided")
	r[0].net.send_unselect(1)
	wait(r[1], "undecided")
	offset += 31
	check(wait(r[0], "turn", 0.3).is_empty(), "31 秒ではまだ時間切れにならない")
	offset += 15
	var t := wait(r[0], "turn")
	check(not t.is_empty(), "46 秒で時間切れ → ターンが進む")
	same(t.get("turn_seconds"), 45, "部屋を作る人が選んだ 1 ターンの秒が届く(作った人)")
	same(wait(r[1], "turn").get("turn_seconds"), 45, "部屋を作る人が選んだ 1 ターンの秒が届く(入った人)")
	for c in clients: c.net.close()
	var r2 := pair(7)
	to_stage(r2[0].net.code, 3)
	r2[0].net.send_plays(1, [])
	r2[1].net.send_plays(1, [])
	same(wait(r2[0], "turn").get("turn_seconds"), Data.TURN_SECONDS, "選べない秒(7)ははじめの %d 秒" % Data.TURN_SECONDS)

# 練習のステージ(1・2)は時間切れが起きない
func test_untimed_stage_never_times_out() -> void:
	var r := pair()
	offset += 1000
	check(wait(r[0], "turn", 0.5).is_empty(), "ステージ 1 は 1000 秒たっても時間切れにならない")
	to_stage(r[0].net.code, 2)
	server.rooms[r[0].net.code]["deadline"] = INF
	offset += 1000
	check(wait(r[0], "turn", 0.5).is_empty(), "ステージ 2 も時間切れにならない")
	r[0].net.send_plays(1, [])
	r[1].net.send_plays(1, [])
	var t := wait(r[0], "turn")
	same(t.get("turn_seconds"), 0, "ステージ 2 も時間なし")

# 勝つと次のステージへ:1 → 2 → 3(3 から秒あり)。HP は少しもどり、山札の枚数はそのまま
func test_stages_progress() -> void:
	var r := pair()
	var a: Cl = r[0]
	var b: Cl = r[1]
	var code: String = a.net.code
	var state: Dictionary = r[2]["state"]
	for n in [1, 2]:
		same(state.get("stage"), n, "ステージ %d が始まる" % n)
		for e in server.rooms[code]["state"]["enemies"]: e["hp"] = 1   # 早く勝つ
		server.rooms[code]["state"]["players"][0]["hp"] = 15
		var end := play_to_end(a, b, state)
		same(end["result"], "win", "ステージ %d に勝つ" % n)
		a.net.send_again()
		b.net.send_again()
		var sa := wait(a, "start")
		var sb := wait(b, "start")
		check(not sa.is_empty() and not sb.is_empty(), "2 人とも「次へ」で次のステージ")
		if sa.is_empty(): return
		same(sa["state"]["stage"], n + 1, "次はステージ %d" % (n + 1))
		check(sa["state"]["players"][0]["hp"] >= end["players"][0]["hp"], "HP は減らない(少しもどる)")
		same(sa["state"]["players"][0]["hp"], mini(30, end["players"][0]["hp"] + Data.STAGE_HEAL), "HP は STAGE_HEAL もどる")
		_check_seat_body(sa, 0, "ステージ %d の始まり" % (n + 1))
		_check_seat_body(sb, 1, "ステージ %d の始まり" % (n + 1))
		state = sa["state"]
	same(wait(a, "start", 0.1), {}, "start はもう無い")
	var st: Dictionary = server.rooms[code]["state"]
	same(st["stage"], 3, "サーバーもステージ 3")
	same(server.rooms[code]["deadline"] > now(), true, "ステージ 3 は締め切りがある")
	check(server.rooms[code]["deadline"] < now() + Data.TURN_SECONDS + 1, "ステージ 3 の締め切りは選んだ秒")

# 負けたら「もう一度」でステージ 1 から。全部クリアのあとも 1 から
func test_lose_restarts_from_one() -> void:
	var r := pair()
	var a: Cl = r[0]
	var b: Cl = r[1]
	var code: String = a.net.code
	for case in [[3, "lose"], [5, "win"]]:
		var room: Dictionary = server.rooms[code]
		room["state"] = Setup.new_stage(3, case[0])
		room["state"]["result"] = case[1]
		room["deadline"] = now() + NetData.REMATCH_SECONDS
		a.net.send_again()
		b.net.send_again()
		var sa := wait(a, "start")
		same(sa.get("state", {}).get("stage"), 1, "ステージ %d で %s → 1 から" % case)
		wait(b, "start")
		same(sa.get("state", {}).get("players", [{}])[0].get("hp"), 30, "HP も最大から")

# 決定の取り消し(相棒を待つあいだ):2 人に undecided → もう一度決められる
func test_unselect() -> void:
	var r := pair()
	var a: Cl = r[0]
	var b: Cl = r[1]
	a.net.send_plays(1, [])
	wait(b, "decided")
	a.net.send_unselect(1)
	var u := wait(b, "undecided")
	same(u.get("seat"), 0, "取り消しが相棒に届く")
	b.net.send_plays(1, [])
	check(wait(a, "turn", 0.3).is_empty(), "取り消したので、相棒だけ決めてもターンは進まない")
	a.net.send_plays(1, [])
	check(not wait(a, "turn").is_empty(), "決め直すとターンが進む")
	a.net.send_unselect(1)
	same(wait(a, "error").get("why"), "wrong_turn", "終わったターンの取り消しは受けない")

func test_preview_relayed() -> void:
	var r := pair()
	r[0].net.send_preview(2)
	var p := wait(r[1], "preview")
	same(p.get("n"), 2, "選んでいる枚数が相棒に届く")
	check(not p.has("plays"), "選んでいる札は送らない")
	r[0].net.send("preview", {"plays": [{"card": "nuu", "target": 0}]})
	check(closed_soon(r[0]), "札を送る古い preview は切る")

# 席ごとに送る物(始まり):ともし守り = マス・針子 = 数とねらう人とほつれ
func test_seat_views_at_start() -> void:
	var r := pair()
	to_stage(r[0].net.code, 2)
	server.rooms[r[0].net.code]["deadline"] = INF
	r[1].net.close()
	wait(r[0], "partner")
	var c := client("B2")
	c.net.code = r[1].net.code
	c.net.token = r[1].net.token
	c.net.rejoin()
	wait(c, "room")
	var st := wait(c, "state")
	_check_seat_body(st, 1, "戻ったときの状態")
	_check_seat_body(r[3], 1, "始まり")
	_check_seat_body(r[2], 0, "始まり")
	check(r[2]["state"]["enemies"].all(func(e): return e["intent"].size() > 0), "ともし守りに予告のマス")

func test_rejoin_within_time() -> void:
	var r := pair()
	var a: Cl = r[0]
	var b: Cl = r[1]
	var code: String = b.net.code
	var token: String = b.net.token
	b.net.close()
	same(wait(a, "partner").get("status"), "left", "相棒が切れたと知らせる")
	offset += NetData.REJOIN_SECONDS - 5
	var c := client("B2")
	c.net.code = code
	c.net.token = "wrong"
	c.net.rejoin()
	same(wait(c, "error").get("why"), "bad_token", "合いかぎがちがえば戻れない")
	c.net.token = token
	c.net.rejoin()
	same(wait(c, "room").get("seat"), 1, "同じ席に戻る")
	var st := wait(c, "state")
	check(st.has("state") and st["state"]["players"].size() == 2, "戻ったら今の状態が届く")
	same(wait(a, "partner").get("status"), "back", "相棒が戻ったと知らせる")

func test_rejoin_too_late() -> void:
	var r := pair()
	var b: Cl = r[1]
	var code: String = b.net.code
	var token: String = b.net.token
	b.net.close()
	wait(r[0], "partner")
	offset += NetData.REJOIN_SECONDS + 1
	same(wait(r[0], "closed").get("why"), "partner_timeout", "60 秒を過ぎたら部屋を閉じる")
	var c := client("B2")
	c.net.code = code
	c.net.token = token
	c.net.rejoin()
	same(wait(c, "error").get("why"), "no_room", "閉じた部屋には戻れない")

func test_broken_message_kicked() -> void:
	var a := client("A")
	a.net.ws.send_text("{こわれた")
	same(wait(a, "error").get("why"), "bad_message", "こわれたメッセージ")
	check(closed_soon(a), "こわれたメッセージで切る")
	var b := client("B")
	b.net.ws.send_text(JSON.stringify({"v": NetData.VERSION, "t": "select", "turn": 1, "plays": "x"}))
	check(closed_soon(b), "形のおかしい選択で切る")
	var c := client("C")
	c.net.ws.send_text(JSON.stringify({"v": NetData.VERSION, "t": "dance"}))
	check(closed_soon(c), "知らない種類で切る")

func test_version_kicked() -> void:
	var a := client("A")
	a.net.ws.send_text(JSON.stringify({"v": NetData.VERSION + 1, "t": "create"}))
	same(wait(a, "error").get("why"), "version", "版がちがう")
	check(closed_soon(a), "版がちがえば切る")

func test_flood_kicked() -> void:
	var a := client("A")
	for i in int(NetData.RATE_BURST) + 10:
		a.net.send("ping")
	same(wait(a, "error").get("why"), "too_many", "送りすぎ")
	check(closed_soon(a), "送りすぎで切る")
	var b := client("B")
	b.net.ws.send_text("x".repeat(NetData.MAX_MSG_BYTES + 10))
	same(wait(b, "error").get("why"), "too_big", "大きすぎ")
	check(closed_soon(b), "大きすぎで切る")

# ---- もう一度(同じ相棒ともう 1 戦) ----

func test_rematch_both_press() -> void:
	var r := ended_pair()
	var a: Cl = r[0]
	var b: Cl = r[1]
	var code: String = a.net.code
	var old_seed = server.rooms[code]["state"]["seed"] if server.rooms.has(code) else null
	a.net.send_again()
	var ga := wait(a, "again")
	var gb := wait(b, "again")
	same(gb.get("seat"), 0, "相棒が「もう一度」を押したと届く")
	same(ga.get("ready"), [true, false], "押した人がわかる(自分にも届く)")
	check(wait(a, "start", 0.3).is_empty(), "片方だけでは始まらない")
	b.net.send_again()
	var sa := wait(a, "start")
	var sb := wait(b, "start")
	check(not sa.is_empty() and not sb.is_empty(), "2 人とも押すと 2 人に start が届く")
	if sa.is_empty() or sb.is_empty():
		return
	same(_common(sa["state"]), _common(sb["state"]), "2 戦目も 2 人に同じ結果の形")
	same(sa["state"]["turn"], 1, "2 戦目はターン 1 から")
	same(sa["state"]["result"], "", "2 戦目はまだ勝ち負けなし")
	same(server.rooms.size(), 1, "同じ部屋のまま")
	check(server.rooms.has(code) and server.rooms[code]["state"]["seed"] != old_seed, "新しい種で始まる")
	same(a.net.seat, 0, "席はそのまま")
	a.net.send_plays(1, pick(sa["state"], 0))
	b.net.send_plays(1, pick(sb["state"], 1))
	same(wait(a, "turn").get("resolved"), 1, "2 戦目のターンが進む")

func test_rematch_partner_leaves() -> void:
	var r := ended_pair()
	var a: Cl = r[0]
	var b: Cl = r[1]
	a.net.send_again()
	wait(b, "again")
	b.net.leave()
	same(wait(a, "closed").get("why"), "partner_left", "相棒が「タイトルへ」で出たと知らせる")
	same(server.rooms.size(), 0, "相棒が出たら部屋は消える")

func test_rematch_partner_disconnects() -> void:
	var r := ended_pair()
	r[1].net.close()
	same(wait(r[0], "closed").get("why"), "partner_left", "終わったあとに相棒が切れても知らせる")

func test_rematch_room_expires() -> void:
	var r := ended_pair()
	var a: Cl = r[0]
	offset += NetData.REMATCH_SECONDS - 5
	pump_for(0.1)
	same(server.rooms.size(), 1, "%d 秒までは部屋が残る" % int(NetData.REMATCH_SECONDS))
	a.net.send_again()
	offset += 10
	same(wait(a, "closed").get("why"), "rematch_timeout", "%d 秒で部屋が消えると知らせる" % int(NetData.REMATCH_SECONDS))
	same(server.rooms.size(), 0, "%d 秒で部屋が消える" % int(NetData.REMATCH_SECONDS))

func test_again_only_after_end() -> void:
	var r := pair()
	r[0].net.send_again()
	same(wait(r[0], "error").get("why"), "not_ended", "戦いの途中の「もう一度」は受けない")

func test_select_after_end() -> void:
	var r := ended_pair()
	r[0].net.send_plays(r[2].get("turn", 1), [])
	same(wait(r[0], "error").get("why"), "ended", "終わったあとの決定は受けない")

func test_old_version_refused() -> void:
	var a := client("A")
	a.net.ws.send_text(JSON.stringify({"v": NetData.VERSION - 1, "t": "create"}))
	same(wait(a, "error").get("why"), "version", "古い版の客は断る")
	check(closed_soon(a), "古い版の客は切る")

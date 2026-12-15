# 通信の通しの試し。godot --headless --path game -s res://tests/run_online_tests.gd [-- --url ws://...]
# 手もとにサーバーを立て(テストごとに新しく)、頭なしの客 2 つ(WebSocketPeer)でつなぐ。
# --url があれば、外で動いているサーバー(server_main)にも 通しの 1 戦 をする。最後に「OK n・NG m」。
extends SceneTree

const RoomServer = preload("res://net/room_server.gd")
const NetClient = preload("res://net/net_client.gd")
const NetData = preload("res://net/net_data.gd")
const Data = preload("res://rules/data/battle_data.gd")
const Setup = preload("res://rules/battle_setup.gd")
const Run = preload("res://rules/run.gd")
const LocalNet = preload("res://scripts/battle/local_net.gd")

var ok := 0
var ng := 0
var current := ""
var server = null        # 手もとのサーバー(外のときは null)
var url := ""
var offset := 0.0        # テストで進めた時間(秒)
var clients := []
var runs := [{}, {}]      # pair() で 2 人に届いた最初の "run"(1 章の地図)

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

# 部屋を作って 2 人入るまで → 待ち合い("lobby")→ 作った人の「スタート」→ 2 人に 1 章の地図("run")→ 2 人で同じマスを押す → 戦い。
# [A, B, start(A), start(B)]。looks = 2 人の人形の見た目(作る・入るときに送る)
func pair(turn_seconds := 0, looks := [-1, -1]) -> Array:
	var a := client("A")
	var b := client("B")
	a.net.create_room(turn_seconds, looks[0])
	var room := wait(a, "room")
	same(str(room.get("code", "")).length(), NetData.CODE_DIGITS, "あいことばは 4 けた")
	same(wait(a, "lobby").get("here"), [true, false], "作ったら待ち合い(1 人)")
	b.net.join_room(room.get("code", ""), looks[1])
	var rb := wait(b, "room")
	same(rb.get("seat"), 1, "入った人は席 1")
	same(wait(a, "lobby").get("here"), [true, true], "入ると作った人に待ち合い(2 人)")
	same(wait(b, "lobby").get("here"), [true, true], "入った人にも待ち合い(2 人)")
	a.net.send_begin()
	var ra := wait(a, "run")
	var rb2 := wait(b, "run")
	runs = [ra.get("run", {}), rb2.get("run", {})]
	check(runs[0].get("phase") == "map" and runs[1].get("phase") == "map", "スタートで 2 人に 1 章の地図が届く")
	if runs[0].is_empty() or runs[1].is_empty(): return [a, b, {}, {}]
	var st := advance(a, b, runs[0], runs[1])
	return [a, b, st[0], st[1]]

# 2 人が自動の手(LocalNet.auto_pick)で今の場面を選ぶ → 次の場面が来るまで。[A に来た物, B に来た物](run か start)
func advance(a: Cl, b: Cl, va: Dictionary, vb: Dictionary) -> Array:
	var pa := LocalNet.auto_pick(va, 0)
	var pb := LocalNet.auto_pick(vb, 1, pa)
	if pa != "": a.net.send_choose(int(va["step"]), pa)
	if pb != "": b.net.send_choose(int(vb["step"]), pb)
	return [next_scene(a, int(va["step"])), next_scene(b, int(vb["step"]))]

# step が進んだ "run" か "start" が来るまで待つ(途中の "run" = 相棒の選びが見える、は読み捨てる)
func next_scene(c: Cl, step: int, sec := 3.0) -> Dictionary:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < end:
		for i in c.inbox.size():
			var m: Dictionary = c.inbox[i]
			if m["t"] == "start" or (m["t"] == "run" and int(m["run"]["step"]) != step):
				c.inbox = c.inbox.slice(i + 1)
				return m
		pump()
	return {}

# 部屋の戦いを勝ち/負けにする → 2 人とも「次へ」→ 次の "run"
func end_battle(a: Cl, b: Cl, result: String) -> Array:
	var room: Dictionary = server.rooms[a.net.code]
	room["state"]["result"] = result
	a.net.send_again(); b.net.send_again()
	return [wait(a, "run"), wait(b, "run")]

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
	if not p.has("hand"): return out
	if p["hand"].has("aruku"):
		out.append({"card": "aruku", "dir": Vector2i.UP if state["turn"] % 2 == 1 else Vector2i.DOWN})
		energy -= 1
	for c in p["hand"]:
		if energy > 0 and c == "nuu" and target >= 0:
			out.append({"card": "nuu", "target": target})
			energy -= 1
	return out

# ---- テスト ----

# 待ち合い:2 人そろってもすぐには始まらない。作った人の「スタート」だけで始まる。見た目は相手にも届き、1 回と盤の players[i].look に入る
func test_lobby_start_and_looks() -> void:
	var a := client("A")
	var b := client("B")
	a.net.create_room(0, 2)
	wait(a, "room")
	same(wait(a, "lobby").get("looks"), [2, 0], "作った人の見た目が待ち合いに入る")
	a.net.send_begin()
	same(wait(a, "error").get("why"), "not_ready", "1 人ではスタートできない")
	b.net.join_room(a.net.code, 3)
	wait(b, "room")
	same(wait(a, "lobby").get("looks"), [2, 3], "入った人の見た目が作った人に届く")
	same(wait(b, "lobby").get("looks"), [2, 3], "作った人の見た目が入った人に届く")
	check(wait(a, "run", 0.5).is_empty() and wait(b, "run", 0.1).is_empty(), "2 人そろってもスタートを押すまで始まらない")
	b.net.send_lobby(1)
	same(wait(a, "lobby").get("looks"), [2, 1], "選びなおした見た目が相手に届く")
	wait(b, "lobby")
	b.net.send_lobby(-1, 45)
	same(wait(b, "error").get("why"), "not_host", "1 ターンの秒は作った人だけ")
	b.net.send_begin()
	same(wait(b, "error").get("why"), "not_host", "入った人はスタートを押せない")
	a.net.send_lobby(-1, 45)
	same(wait(b, "lobby").get("turn_seconds"), 45, "作った人が選んだ 1 ターンの秒が入った人に見える")
	wait(a, "lobby")
	a.net.send_lobby(7)
	same(wait(a, "error").get("why"), "bad_pick", "見た目は 0〜%d だけ" % (NetData.LOOK_COUNT - 1))
	a.net.send_begin()
	var ra := wait(a, "run")
	var rb := wait(b, "run")
	check(not ra.is_empty() and not rb.is_empty(), "作った人のスタートで 2 人に 1 章の地図")
	if ra.is_empty(): return
	same(ra["run"]["players"].map(func(p): return p.get("look")), [2, 1], "1 回の 2 人に見た目が入る")
	same(server.rooms[a.net.code]["turn_seconds"], 45, "部屋の 1 ターンの秒は待ち合いで選んだ物")
	var st := advance(a, b, ra["run"], rb["run"])
	var looks: Array = st[0].get("state", {}).get("players", []).map(func(p): return p.get("look"))
	same(looks, [2, 1], "戦いの盤の players[i].look に見た目が入る(作った人)")
	same(st[1].get("state", {}).get("players", []).map(func(p): return p.get("look")), [2, 1], "戦いの盤の players[i].look に見た目が入る(入った人)")
	a.net.send_lobby(0)
	same(wait(a, "error").get("why"), "bad_phase", "始まったあとは見た目を変えられない")

# 待ち合いで入った人が出た・切れた:部屋は残り、作った人に 1 人の待ち合い。ほかの人が入れる
func test_lobby_guest_leaves() -> void:
	var a := client("A")
	var b := client("B")
	a.net.create_room()
	wait(a, "room"); wait(a, "lobby")
	b.net.join_room(a.net.code, 1)
	wait(b, "room"); wait(a, "lobby")
	b.net.leave()
	same(wait(a, "lobby").get("here"), [true, false], "入った人が「やめる」→ 作った人に 1 人の待ち合い")
	var c := client("C")
	c.net.join_room(a.net.code)
	same(wait(c, "room").get("seat"), 1, "あいた席にほかの人が入れる")
	same(wait(a, "lobby").get("here"), [true, true], "また 2 人")
	c.net.close()
	same(wait(a, "lobby").get("here"), [true, false], "入った人が切れた → 席があく")
	check(server.rooms.has(a.net.code), "部屋は残る")
	a.net.leave()
	pump_for(0.2)
	check(not server.rooms.has(a.net.code), "作った人が「やめる」→ 部屋は消える")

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
	same([sa["state"]["chapter"], sa["state"]["stage"]], [1, 1], "1 章の 1 つ目のマスから")
	same(sa["turn_seconds"], 0, "1 章は時間なし(練習)")
	check(not sa["state"].has("script"), "筋書きは送らない")
	same(sa["state"]["talk"].size(), 2, "「話してみよう」が 2 人分")
	same(sa["seconds_left"], 0.0, "時間なしは残り秒 0")
	var state := play_to_end(a, b, sa["state"], true, sb["state"])
	check(state["result"] in ["win", "lose"], "勝ち負けまで行く(%s)" % state["result"])
	if server != null:
		same(server.rooms.size(), 1, "終わった部屋は「もう一度」のために残る")

# 勝ち負けまで 2 人で出しつづける。終わりの状態を返す(届かなければ {"result": ""})
func play_to_end(a: Cl, b: Cl, state: Dictionary, careful := false, sb := {}) -> Dictionary:
	var turns := 0
	var state_b: Dictionary = sb if not sb.is_empty() else state
	while state["result"] == "" and turns < 30:
		turns += 1
		a.net.send_plays(state["turn"], pick(state, 0))
		var d := wait(b, "decided")
		if careful: check(not d.is_empty(), "相棒が決めたことが届く(%d)" % turns)
		b.net.send_plays(state["turn"], pick(state_b, 1))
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
		state_b = tb["state"]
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

# 席ごとに送られる物を確かめる(ランタ = マスだけ・ツムギ = 数とねらう人とほつれだけ・相手の手札なし)
func _check_seat_body(m: Dictionary, seat: int, what: String) -> void:
	var st: Dictionary = m["state"]
	var evs: Array = m.get("events", [])
	check(not st["players"][1 - seat].has("hand") and st["players"][1 - seat].has("hand_count"), "%s:相手の手札は送らない(席 %d)" % [what, seat])
	check(st["players"][seat].has("hand"), "%s:自分の手札は届く(席 %d)" % [what, seat])
	if seat == 0:
		check(not _deep_has(st, "dmg") and not _deep_has(st, "aim") and not _deep_has(st, "fray"), "%s:ランタに dmg・aim・ほつれを送らない" % what)
		check(not _deep_has(evs, "dmg") and not _deep_has(evs, "aim"), "%s:ランタのできごとに dmg・aim が無い" % what)
	else:
		check(not _deep_has(st, "intent"), "%s:ツムギに予告のマスを送らない" % what)
		check(evs.filter(func(e): return e["type"] in ["intent", "shift"]).all(func(e): return not e.has("tiles") and not e.has("intent")), "%s:ツムギのできごとに予告のマスが無い" % what)
		check(st["enemies"].all(func(e): return e["hp"] <= 0 or (e.has("dmg") and e.has("aim"))), "%s:ツムギに次のダメージとねらう人" % what)
		check(st.has("fray"), "%s:ツムギにほつれ" % what)
	for e in evs:
		if e["type"] == "draw" and e["who"] != seat:
			check(not e.has("cards"), "%s:相手の引いた札は送らない" % what)

# 部屋を作って 2 人で 1 戦を終えるまで。[A, B, 終わりの状態]
func ended_pair() -> Array:
	var r := pair()
	if r[2].is_empty():
		return [r[0], r[1], {"result": ""}]
	var st := play_to_end(r[0], r[1], r[2]["state"], false, r[3]["state"])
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

# 手もとのサーバーの部屋をその戦いにする(c2_ = 2 章の 1 回・時間あり)
func to_battle(code: String, key: String) -> void:
	var room: Dictionary = server.rooms[code]
	if key.begins_with("c2_"): room["run"] = Run.new_run(5, 2)
	Run.jump_to(room["run"], key)
	room["state"] = room["run"]["battle"]
	room["picks"] = [null, null]
	room["deadline"] = now() + room["turn_seconds"] if Setup.timed(room["state"]) else INF
func test_timeout_is_pass() -> void:
	var r := pair()
	var a: Cl = r[0]
	to_battle(a.net.code, "c2_patrol")
	a.net.send_plays(1, [])
	wait(r[1], "decided")
	offset += Data.TURN_SECONDS + 1
	var t := wait(a, "turn")
	check(not t.is_empty(), "%d 秒で時間切れ → ターンが進む" % Data.TURN_SECONDS)
	same(t.get("turn_seconds"), Data.TURN_SECONDS, "2 章は秒あり")
	var passed: Array = t.get("events", []).filter(func(e): return e["type"] == "pass" and e["who"] == 1)
	same(passed.size(), 1, "出さなかった人は「何もしない」")

# 部屋を作る人が 1 ターンの秒(20・30・45)を選ぶ。2 章から 2 人に同じ秒が届き、その秒で時間切れ
func test_turn_seconds_choice() -> void:
	var r := pair(45)
	same(r[2].get("turn_seconds"), 0, "1 章は時間なし(選んだ秒は使わない)")
	to_battle(r[0].net.code, "c2_patrol")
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
	to_battle(r2[0].net.code, "c2_patrol")
	r2[0].net.send_plays(1, [])
	r2[1].net.send_plays(1, [])
	same(wait(r2[0], "turn").get("turn_seconds"), Data.TURN_SECONDS, "選べない秒(7)ははじめの %d 秒" % Data.TURN_SECONDS)

# 1 章(練習)は時間切れが起きない
func test_untimed_stage_never_times_out() -> void:
	var r := pair()
	offset += 1000
	check(wait(r[0], "turn", 0.5).is_empty(), "1 章のはじめの戦いは 1000 秒たっても時間切れにならない")
	to_battle(r[0].net.code, "c1_second")
	server.rooms[r[0].net.code]["deadline"] = INF
	offset += 1000
	check(wait(r[0], "turn", 0.5).is_empty(), "1 章の 2 つ目の戦いも時間切れにならない")
	r[0].net.send_plays(1, [])
	r[1].net.send_plays(1, [])
	var t := wait(r[0], "turn")
	same(t.get("turn_seconds"), 0, "1 章の 2 つ目も時間なし")

# 1 章を通す:地図 → 戦い → ごほうび → … → 宝 → 強い敵 → 休む → ボス → 章の終わり → 2 章の地図。席ごとの形・wrong_step も
func test_chapter_one_flow() -> void:
	var r := pair(45)
	var a: Cl = r[0]
	var b: Cl = r[1]
	var code: String = a.net.code
	var va: Dictionary = runs[0]
	check(not va.has("seed") and not va.has("checkpoint") and not va.has("battle"), "run の種・チェックポイントは送らない")
	check(va["players"][0].has("deck") and not va["players"][1].has("deck") and va["players"][1].has("deck_count"), "相棒の山札は数だけ")
	same(va["choices"].size(), 1, "1 章は 1 本道(選べるマスは 1 つ)")
	var seen := []
	var m := [r[2], r[3]]
	for k in 40:
		offset += 2.0     # 人が選ぶあいだの時間(送りすぎの見張りは時間で戻る)
		if m[0].is_empty() or m[1].is_empty():
			check(false, "次の場面が届かない(%s / %s)" % [seen, a.inbox.map(func(x): return [x["t"], x.get("why", "")])]); return
		if m[0]["t"] == "start":
			var st: Dictionary = m[0]["state"]
			seen.append(st["kind"])
			same(m[0]["turn_seconds"], 0, "1 章の戦いは時間なし(%s)" % st["kind"])
			same(server.rooms[code]["deadline"], INF, "1 章の戦いは締め切りなし(%s)" % st["kind"])
			if st["kind"] == "boss":
				check(st.has("tails") and not m[1]["state"].has("tails") and m[1]["state"].get("tail_count", 0) > 0, "ボス:しっぽのマスはランタだけ・ツムギは数だけ")
				same(m[0]["state"]["enemies"].size(), 3, "ねずみの王さまは 3 体")
			m = end_battle(a, b, "win")
			continue
		var v0: Dictionary = m[0]["run"]
		var v1: Dictionary = m[1]["run"]
		same(v0["step"], v1["step"], "2 人に同じ step(%s)" % v0["phase"])
		if v0["phase"] == "reward":
			check(v0["offers"][0] is Array and v0["offers"][1] is int, "ごほうびの札は自分の分だけ(相棒は数)")
			check(v0["offers"][0].all(func(c): return Data.has_card(c)), "ごほうびは本当にある札")
			if seen.size() == 1:
				a.net.send_choose(int(v0["step"]) - 1, "skip")
				same(wait(a, "error").get("why"), "wrong_step", "古い step の選びは受けない")
		if v0["phase"] == "chapter_clear":
			seen.append("chapter_clear")
			m = advance(a, b, v0, v1)
			var n2: Dictionary = m[0].get("run", {})
			same([n2.get("chapter"), n2.get("phase")], [2, "map"], "章の終わり → 2 章の地図")
			if not n2.is_empty():
				same(n2["players"][0]["hp"], n2["players"][0]["max_hp"], "2 章のはじめは HP がもどる")
				check(n2["choices"].size() >= 1, "2 章の地図に選べるマス")
			break
		if v0["phase"] in ["treasure", "rest"]: seen.append(v0["phase"])
		m = advance(a, b, v0, v1)
	same(seen, ["battle", "battle", "treasure", "battle", "elite", "rest", "boss", "chapter_clear"], "1 章の順(%s)" % [seen])

# 負けたら「もう一度」でこの章のはじめから(HP・山札は章のはじめの形)。全部クリアのあとは 1 章から
func test_lose_restarts_chapter() -> void:
	var r := pair()
	var a: Cl = r[0]
	var b: Cl = r[1]
	var code: String = a.net.code
	var cp_hp: int = server.rooms[code]["run"]["checkpoint"]["players"][0]["hp"]
	server.rooms[code]["state"]["players"][0]["hp"] = 3
	var m := end_battle(a, b, "lose")
	var v: Dictionary = m[0].get("run", {})
	same([v.get("phase"), v.get("chapter"), v.get("retries")], ["map", 1, 1], "負け → 1 章の地図から(やり直し 1)")
	same(v.get("players", [{}])[0].get("hp"), cp_hp, "HP は章のはじめの数")
	same(v.get("visited"), [], "通ったマスも消える")
	var room: Dictionary = server.rooms[code]
	room["run"]["phase"] = "clear"
	room["state"] = {}
	a.net.send_again(); b.net.send_again()
	var n: Dictionary = wait(a, "run").get("run", {})
	same([n.get("phase"), n.get("chapter"), n.get("battles_won")], ["map", 1, 0], "全部クリアのあと「はじめから」で 1 章の地図")
	wait(b, "run")
	same(n.get("players", [{}])[0].get("hp"), Data.DOLLS["tomoshi"]["hp"], "HP も最大から")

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

# 席ごとに送る物(始まり):ランタ = マス・ツムギ = 数とねらう人とほつれ
func test_seat_views_at_start() -> void:
	var r := pair()
	to_battle(r[0].net.code, "c1_second")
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
	check(r[2]["state"]["enemies"].all(func(e): return e["intent"].size() > 0), "ランタに予告のマス")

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
	same(gb.get("seat"), 0, "相棒が「次へ」を押したと届く")
	same(ga.get("ready"), [true, false], "押した人がわかる(自分にも届く)")
	check(wait(a, "run", 0.3).is_empty(), "片方だけでは進まない")
	b.net.send_again()
	var m := [wait(a, "run"), wait(b, "run")]
	check(not m[0].is_empty() and not m[1].is_empty(), "2 人とも押すと 2 人に run(ごほうびか地図)")
	for k in 6:
		if m[0].is_empty() or m[0]["t"] == "start": break
		m = advance(a, b, m[0]["run"], m[1]["run"])
	var sa: Dictionary = m[0]; var sb: Dictionary = m[1]
	check(sa.get("t") == "start" and sb.get("t") == "start", "地図を進むと次の戦い")
	if sa.get("t") != "start" or sb.get("t") != "start": return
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

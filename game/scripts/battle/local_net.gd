extends RefCounted
## 通信なしの試し用の「サーバーのかわり」。net/net_client.gd と同じ形(poll・send_plays・send_preview・send_choose・send_again・seat)で、
## ルール(rules/run.gd・rules/battle_rules.gd)を手もとで回し、相棒は自動の手(auto_player.gd)。メッセージは本物と同じく JSON を通す。
## 送る状態は本物と同じく席ごとにふるい分ける(rules/seat_view.gd・Run.view_for)。相棒の自動の手は全部見える状態で決める。
## 画面の点検のテスト(tests/ui_check.gd)と、作者が通信なしで画面だけ試すときに使う。
## start:"" = 1 章の地図から/戦いの名前(chapter_data の BATTLES。"c2_" で始まれば 2 章)= その戦いから/"map2" = 2 章の地図から

const Setup := preload("res://rules/battle_setup.gd")
const Rules := preload("res://rules/battle_rules.gd")
const Run := preload("res://rules/run.gd")
const Protocol := preload("res://net/protocol.gd")
const Data := preload("res://rules/data/battle_data.gd")
const AutoPlayer := preload("res://scripts/battle/auto_player.gd")
const SeatView := preload("res://rules/seat_view.gd")

var seat := 0
var code := "0000"
var url := ""
var run := {}           # 1 回の本当の状態
var full := {}          # 戦いの本当の状態(戦いの間)
var picks := [null, null]
var turn_seconds := Data.TURN_SECONDS   # 1 ターンの秒(設定の「ターンの時間」)
var lose := false       # 相棒の自動の手も「わざと負ける」(--lose の試し)
var _seed := 7
var _out := []

var looks: Array = []     # 2 人の人形の見た目(0〜3。部屋の画面で選んだ物)

func _init(seed_value := 7, my_seat := 0, start := "", look_pair: Array = []) -> void:
	seat = my_seat
	_seed = seed_value
	looks = look_pair
	var key := str(start)
	run = Run.new_run(seed_value, 2 if key.begins_with("c2_") or key == "map2" else 1, looks)
	if key != "" and key != "map2":
		Run.jump_to(run, key)
		full = run["battle"]

func start_msg() -> Dictionary:
	return _wire("start", _body()) if run["phase"] == "battle" else _run_msg()

func poll() -> Array:
	var o := _out; _out = []
	return o

func is_open() -> bool: return true
func is_closed() -> bool: return false

func send_preview(_n: int) -> void:
	pass

func send_plays(turn: int, plays: Array) -> void:
	if full.is_empty() or turn != full["turn"]: return
	picks[seat] = Protocol.check_plays(Protocol.from_wire(Protocol.to_wire(plays)))
	_out.append(_wire("decided", {"seat": seat, "turn": turn}))
	picks[1 - seat] = AutoPlayer.plan(Protocol.public_view(full), 1 - seat, lose)
	_out.append(_wire("decided", {"seat": 1 - seat, "turn": turn}))
	var r := Rules.resolve_turn(full, picks)
	full = r["state"]; picks = [null, null]
	var b := _body(); b["resolved"] = turn; b["events"] = SeatView.events_for(r["events"], seat)
	_out.append(_wire("turn", b))

# 次へ/もう一度:相棒(自動)もすぐ押す → 勝ちはごほうび・負けは章のはじめから・全部クリアは新しい 1 回
func send_again() -> void:
	if run["phase"] == "clear":
		_out.append(_wire("again", {"seat": seat, "ready": [true, true]}))
		_seed += 1
		run = Run.new_run(_seed, 1, looks)
		_out.append(_run_msg())
		return
	if full.is_empty() or full["result"] == "": return
	_out.append(_wire("again", {"seat": seat, "ready": [true, true]}))
	run["battle"] = full
	Run.finish_battle(run)
	full = {}
	_out.append(_run_msg())

# 地図などの選び:相棒(自動)は同じマス・ごほうびは 1 枚目・休むは HP・店は出る・ふしぎは同じ物
func send_choose(step: int, pick: String) -> void:
	if step != run["step"]: return
	var why := Run.choose(run, seat, pick)
	if why != "":
		_out.append(_wire("error", {"why": why}))
		return
	var p := auto_pick(Run.view_for(run, 1 - seat), 1 - seat, pick)
	if p != "": Run.choose(run, 1 - seat, p)
	if run["phase"] == "battle":
		full = run["battle"]
		_out.append(start_msg())
	else:
		_out.append(_run_msg())

## 自動の相棒(と試しの自動の手)の選び。mine = 相棒の選び(地図・ふしぎは合わせる)
static func auto_pick(v: Dictionary, me: int, mine := "") -> String:
	if v["picks"][me] != null and not (v["phase"] == "map"): return ""
	match v["phase"]:
		"map":
			if mine != "" and mine.is_valid_int(): return mine
			return str(v["choices"][0]) if not v["choices"].is_empty() else ""
		"reward": return "card:0" if v["offers"][me] is Array and not v["offers"][me].is_empty() else "skip"
		"treasure", "chapter_clear": return "ok"
		"rest":
			var p: Dictionary = v["players"][me]
			if p["hp"] * 2 < p["max_hp"] or not p.has("deck"): return "heal"
			for c in p["deck"]:
				if Data.has_card(c + Data.UP_MARK) and not c.ends_with(Data.UP_MARK): return "up:" + c
			return "heal"
		"shop": return "done"
		"event":
			if v.get("event", {}).get("done", false): return "ok"
			return mine if mine in ["a", "b"] else "a"
	return ""

func send_pal(_body: Dictionary) -> void:
	pass      # 自動の相棒に部屋は無い

func leave() -> void:
	pass

func close() -> void:
	pass

func _run_msg() -> Dictionary:
	return _wire("run", {"run": Run.view_for(run, seat)})

func _body() -> Dictionary:
	var ts: int = turn_seconds if Setup.timed(full) else 0
	return {"state": Protocol.seat_view(full, seat), "turn": full["turn"], "seconds_left": float(ts), "turn_seconds": ts,
		"decided": [false, false]}

static func _wire(t: String, body: Dictionary) -> Dictionary:
	return Protocol.decode(Protocol.encode(t, body))

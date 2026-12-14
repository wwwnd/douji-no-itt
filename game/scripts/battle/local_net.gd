extends RefCounted
## 通信なしの試し用の「サーバーのかわり」。net/net_client.gd と同じ形(poll・send_plays・send_preview・seat)で、
## ルール(rules/battle_rules.gd)を手もとで回し、相棒は自動の手(auto_player.gd)。メッセージは本物と同じく JSON を通す。
## 画面の点検のテスト(tests/ui_check.gd)と、作者が通信なしで画面だけ試すときに使う。

const Setup := preload("res://rules/battle_setup.gd")
const Rules := preload("res://rules/battle_rules.gd")
const Protocol := preload("res://net/protocol.gd")
const Data := preload("res://rules/data/battle_data.gd")
const AutoPlayer := preload("res://scripts/battle/auto_player.gd")

var seat := 0
var code := "0000"
var url := ""
var full := {}          # ルールの本当の状態
var picks := [null, null]
var turn_seconds := Data.TURN_SECONDS   # 1 ターンの秒(設定の「ターンの時間」)
var lose := false       # 相棒の自動の手も「わざと負ける」(--lose の試し)
var _seed := 7
var _out := []

func _init(seed_value := 7, my_seat := 0) -> void:
	seat = my_seat
	_seed = seed_value
	full = Setup.new_battle(seed_value)

func start_msg() -> Dictionary:
	return _wire("start", _body())

func poll() -> Array:
	var o := _out; _out = []
	return o

func is_open() -> bool: return true
func is_closed() -> bool: return false

func send_preview(_plays: Array) -> void:
	pass

func send_plays(turn: int, plays: Array) -> void:
	if turn != full["turn"]: return
	picks[seat] = Protocol.check_plays(Protocol.from_wire(Protocol.to_wire(plays)))
	_out.append(_wire("decided", {"seat": seat, "turn": turn}))
	picks[1 - seat] = AutoPlayer.plan(Protocol.public_view(full), 1 - seat, lose)
	_out.append(_wire("decided", {"seat": 1 - seat, "turn": turn}))
	var r := Rules.resolve_turn(full, picks)
	full = r["state"]; picks = [null, null]
	var b := _body(); b["resolved"] = turn; b["events"] = r["events"]
	_out.append(_wire("turn", b))

# もう一度:相棒(自動)もすぐ押す → 新しい種の 2 戦目
func send_again() -> void:
	if full["result"] == "": return
	_out.append(_wire("again", {"seat": seat, "ready": [true, true]}))
	_seed += 1
	full = Setup.new_battle(_seed)
	_out.append(start_msg())

func leave() -> void:
	pass

func close() -> void:
	pass

func _body() -> Dictionary:
	return {"state": Protocol.public_view(full), "turn": full["turn"], "seconds_left": float(turn_seconds), "turn_seconds": turn_seconds,
		"decided": [false, false]}

static func _wire(t: String, body: Dictionary) -> Dictionary:
	return Protocol.decode(Protocol.encode(t, body))

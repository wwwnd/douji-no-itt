extends RefCounted
## 通信なしの試し用の「サーバーのかわり」。net/net_client.gd と同じ形(poll・send_plays・send_preview・send_choose・send_again・seat)で、
## 進み方は本物のサーバーと同じ rules/match.gd を手もとで回し、相棒は自動の手(auto_player.gd)。メッセージは本物と同じく JSON を通す。
## 送る状態は本物と同じく席ごとにふるい分ける(rules/seat_view.gd・Run.view_for)。相棒の自動の手は全部見える状態で決める。
## 画面の点検のテスト(tests/ui_check.gd)と、作者が通信なしで画面だけ試すときに使う。
## start:"" = 1 章の地図から/戦いの名前(chapter_data の BATTLES。"c2_" で始まれば 2 章)= その戦いから/"map2" = 2 章の地図から

const Match := preload("res://rules/match.gd")
const Protocol := preload("res://net/protocol.gd")
const Data := preload("res://rules/data/battle_data.gd")
const AutoPlayer := preload("res://scripts/battle/auto_player.gd")

var seat := 0
var code := "0000"
var url := ""
var m := Match.new()    # 2 人の 1 回の進み(サーバーの部屋と同じ物)
var run: Dictionary:    # 1 回の本当の状態(試しが中を見る・書きかえる)
	get: return m.run
var full: Dictionary:   # 戦いの本当の状態(戦いの間)
	get: return m.state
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
	m.start(seed_value, looks, 2 if key.begins_with("c2_") or key == "map2" else 1)
	if key != "" and key != "map2":
		m.jump_to(key)

func start_msg() -> Dictionary:
	return _wire("start", _body()) if m.in_battle() else _run_msg()

func poll() -> Array:
	var o := _out; _out = []
	return o

func is_open() -> bool: return true
func is_closed() -> bool: return false

func send_preview(_n: int) -> void:
	pass

func send_plays(turn: int, plays: Array) -> void:
	var mine = Protocol.check_plays(Protocol.from_wire(Protocol.to_wire(plays)))    # 本物と同じく JSON を通して点検する
	if m.select(seat, turn, mine if mine != null else []) != "": return
	_out.append(_wire("decided", {"seat": seat, "turn": turn}))
	m.select(1 - seat, turn, AutoPlayer.plan(Protocol.public_view(m.state), 1 - seat, lose))
	_out.append(_wire("decided", {"seat": 1 - seat, "turn": turn}))
	var events := m.resolve()
	_out.append(_wire("turn", Protocol.turn_body(m, seat, turn_seconds, turn_seconds, turn, events)))

# 次へ/もう一度:相棒(自動)もすぐ押す → 勝ちはごほうび・負けは章のはじめから・全部クリアは新しい 1 回
func send_again() -> void:
	if m.press_again(seat) != "": return
	m.press_again(1 - seat)
	_out.append(_wire("again", {"seat": seat, "ready": [true, true]}))
	if m.cleared(): _seed += 1
	m.after_battle(_seed)
	_out.append(start_msg())

# 地図などの選び:相棒(自動)は同じマス・ごほうびは 1 枚目・休むは HP・店は出る・ふしぎは同じ物
func send_choose(step: int, pick: String) -> void:
	if m.in_battle() or step != m.run["step"]: return
	var why := m.choose(seat, step, pick)
	if why != "":
		_out.append(_wire("error", {"why": why}))
		return
	var p := AutoPlayer.pick_step(Protocol.run_body(m, 1 - seat)["run"], 1 - seat, pick)
	if p != "": m.choose(1 - seat, m.run["step"], p)
	_out.append(start_msg())

func send_pal(_body: Dictionary) -> void:
	pass      # 自動の相棒に部屋は無い

func leave() -> void:
	pass

func close() -> void:
	pass

func _run_msg() -> Dictionary:
	return _wire("run", Protocol.run_body(m, seat))

func _body() -> Dictionary:
	return Protocol.state_body(m, seat, turn_seconds, turn_seconds)

static func _wire(t: String, body: Dictionary) -> Dictionary:
	return Protocol.decode(Protocol.encode(t, body))

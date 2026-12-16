# 2 人の 1 回の進み(待ち合い → 地図など → 戦い → 次へ/もう一度 → …)。本物のサーバー(net/room_server.gd)も
# 通信なしの試し(scripts/battle/local_net.gd)も、進み方はここだけを使う。時間・送る・つながりは持たない(呼ぶ側の仕事)。
# 関数が返す文字 = 断るわけ(""= 受けた)。わけの名前はサーバーが "error" でそのまま送る(docs/設計図/通信.md)。
extends RefCounted

const Rules = preload("res://rules/battle_rules.gd")
const Run = preload("res://rules/run.gd")

var run := {}              # 1 回の本当の状態(rules/run.gd)。{} = まだ始まっていない(待ち合い)
var state := {}            # 戦いの本当の状態(戦いの間だけ)
var picks: Array = [null, null]    # このターンに決めた札(決めていない席は null)
var again: Array = [false, false]  # 勝ち負けのあとに「次へ」「もう一度」を押した席

func in_lobby() -> bool:
	return run.is_empty() and state.is_empty()

func in_battle() -> bool:
	return not state.is_empty()

## 戦いの勝ち負けが出た
func ended() -> bool:
	return in_battle() and state["result"] != ""

## 全部の章をクリアした(次へで新しい 1 回)
func cleared() -> bool:
	return run.get("phase", "") == "clear"

func both_decided() -> bool:
	return picks[0] != null and picks[1] != null

func both_again() -> bool:
	return again[0] and again[1]

## 新しい 1 回(1 章の地図から。chapter = 2 は試し・釣り合い)
func start(seed_value: int, looks: Array, chapter := 1) -> void:
	run = Run.new_run(seed_value, chapter, looks)
	state = {}
	_reset_turn()
	_enter_battle()

## 2 人のセーブから続ける(run = rules/run_save.gd の unpack で確かめた物)
func resume(saved: Dictionary) -> void:
	run = saved
	state = {}
	_reset_turn()
	_enter_battle()

## 試し用:その戦いへ飛ぶ(Run.jump_to)
func jump_to(key: String) -> void:
	Run.jump_to(run, key)
	_enter_battle()

## 地図・ごほうび・休む・宝・店・ふしぎの選び。step がちがう(古い画面の選び)なら wrong_step
func choose(seat: int, step, pick: String) -> String:
	if run.is_empty() or in_battle(): return "not_started"
	if step != run["step"]: return "wrong_step"
	var why := Run.choose(run, seat, pick)
	if why == "": _enter_battle()
	return why

## このターンの札を決める
func select(seat: int, turn, plays: Array) -> String:
	if not in_battle(): return "not_started"
	if ended(): return "ended"
	if turn != state["turn"]: return "wrong_turn"
	if picks[seat] != null: return "already_decided"
	picks[seat] = plays
	return ""

## 決定の取り消し(相棒を待っているあいだだけ)
func unselect(seat: int, turn) -> String:
	if not in_battle() or ended(): return "not_started"
	if turn != state["turn"] or picks[seat] == null: return "wrong_turn"
	picks[seat] = null
	return ""

## 1 ターンを解決する(2 人そろった・時間切れ)。返す物 = Rules.resolve_turn の events
func resolve() -> Array:
	var r := Rules.resolve_turn(state, picks)
	state = r["state"]
	picks = [null, null]
	return r["events"]

## 勝ち負けのあと(全部クリアのあとも)の「次へ」「もう一度」
func press_again(seat: int) -> String:
	if not (ended() or cleared()): return "not_ended"
	again[seat] = true
	return ""

## 2 人とも押した:戦いの結果を 1 回に入れる(勝ち → ごほうび・負け → 章のはじめから)。全部クリアのあとは新しい 1 回(seed_value)
func after_battle(seed_value: int) -> void:
	if cleared():
		start(seed_value, _looks())
		return
	run["battle"] = state
	Run.finish_battle(run)
	state = {}
	_reset_turn()
	_enter_battle()

# 1 回が戦いのマスに入ったら、その戦いを始める
func _enter_battle() -> void:
	if state.is_empty() and run.get("phase", "") == "battle":
		state = run["battle"]
		_reset_turn()

func _reset_turn() -> void:
	picks = [null, null]
	again = [false, false]

func _looks() -> Array:
	return run["players"].map(func(p): return int(p.get("look", 0)))

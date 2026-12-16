extends Node
## 戦いの画面の自動の手(作者の手もとの試し --local・撮る道具 --auto)。本物の画面の外の部品で、遊ぶ人の画面には入らない。
## 人と同じく、札 → マス → 決定 の順に画面の関数を呼ぶ。札の選びは auto_player.gd(lose = わざと負ける。--lose)。
## 使い方:main.gd が戦いの画面の子にする(BattleBot.new(screen, lose))。

const AutoPlayer := preload("res://scripts/battle/auto_player.gd")
const DELAY := 0.25     # 1 つ押すごとに待つ秒(動きが見えるように)

var screen: BattleScreen
var lose := false
var _busy := false

func _init(bs: BattleScreen, lose_on_purpose := false) -> void:
	screen = bs
	lose = lose_on_purpose

func _process(_dt: float) -> void:
	if _busy or screen.net == null or screen.busy: return
	if screen.card_window.visible: _close_window()
	elif screen.can_choose(): _play()

func _wait() -> void:
	await get_tree().create_timer(DELAY).timeout

## はじめての札の窓:「わかった」
func _close_window() -> void:
	_busy = true
	await _wait()
	if screen.card_window.visible: screen.press_new_ok()
	_busy = false

## 1 ターン:札を順に選び、要るマスを押し、決定
func _play() -> void:
	_busy = true
	var bs := screen
	for p in AutoPlayer.plan(bs.state, bs.seat, lose):
		await _wait()
		if not bs.can_choose(): break
		var hand: Array = bs._me()["hand"]
		var idx := -1
		for i in hand.size():
			if hand[i] == p["card"] and not bs.picks.used(i): idx = i; break
		if idx < 0: continue
		bs.tap_card(idx)
		var need := func() -> String: return "" if bs.picks.pending.is_empty() else str(bs.picks.pending["need"])
		if need.call() == "target": _tap(bs.state["enemies"][p["target"]]["pos"])
		if need.call() == "dir": _tap(bs.picks.planned_pos(bs.seat, bs.picks.plays) + p["dir"])
		if need.call() == "shift_dir": _tap(bs.picks.intent_center(bs.picks.pending["target"]) + p.get("dir", Vector2i.UP))
		if need.call() != "": bs.press_undo()
	await _wait()
	if bs.can_choose(): bs.press_decide()
	_busy = false

## 盤のマスをタップする(本物のタップと同じ道を通す)
func _tap(t: Vector2i) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true
	ev.position = screen.tile_center(t)
	screen._on_view_input(ev)

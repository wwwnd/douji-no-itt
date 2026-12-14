# 戦いの画面:自動の手(試し)。人と同じく、カード → マス → 決定 の順にタップする(--auto-input で タッチ/キーを送る)。bs = 戦いの画面(BattleScreen)
extends RefCounted

const T := preload("res://scripts/ui/battle_theme.gd")
const AutoPlayer := preload("res://scripts/battle/auto_player.gd")

# ---- 自動の手(試し):人と同じく、カード → マス → 決定 の順にタップする ----
static func _auto_step(bs: BattleScreen) -> void:
	if bs.new_layer.visible:
		bs._auto_busy = true
		await bs.get_tree().create_timer(bs.auto_delay).timeout
		if bs.auto_input == "touch" and bs.new_layer.visible: await _send_touch(bs, bs.btn_new_ok.get_global_rect().get_center())
		elif bs.auto_input == "keys" and bs.new_layer.visible: await _send_key(bs, KEY_ENTER)
		if bs.new_layer.visible: bs.press_new_ok()
		bs._auto_busy = false
		return
	if not bs.can_choose(): return
	bs._auto_busy = true
	var plan := AutoPlayer.plan(bs.state, bs.seat, bs.auto_lose)
	for p in plan:
		await bs.get_tree().create_timer(bs.auto_delay).timeout
		if not bs.can_choose(): break
		var hand: Array = bs._me()["hand"]
		var idx := -1
		for i in hand.size():
			if hand[i] == p["card"] and not bs._used(i): idx = i; break
		if idx < 0: continue
		await _auto_card(bs, idx)
		if not bs.pending.is_empty() and bs.pending["need"] == "target":
			await _auto_tile(bs, bs.state["enemies"][p["target"]]["pos"])
		if not bs.pending.is_empty() and bs.pending["need"] == "dir":
			await _auto_tile(bs, bs._planned_pos(bs.seat, bs.plays) + p["dir"])
		if not bs.pending.is_empty() and bs.pending["need"] == "shift_dir":
			await _auto_tile(bs, bs._intent_center(bs.pending["target"]) + p.get("dir", Vector2i.UP))
		if not bs.pending.is_empty(): bs.press_undo()
	await bs.get_tree().create_timer(bs.auto_delay).timeout
	if bs.can_choose():
		if bs.auto_input == "": bs.press_decide()
		else:
			if bs.auto_input == "touch": await _send_touch(bs, bs.btn_decide.get_global_rect().get_center())
			else: await _send_key(bs, KEY_ENTER)
			if bs.can_choose(): bs.auto_fallbacks += 1; bs.press_decide()
	bs._auto_busy = false

## 自動の手:札を選ぶ(タッチ = 札のまん中をタッチ・キー = 1〜5)。効かなければ関数で代わりに(数える)
static func _auto_card(bs: BattleScreen, idx: int) -> void:
	if bs.auto_input == "": bs.tap_card(idx); return
	var before := bs._order().size() + (0 if bs.pending.is_empty() else 100)
	if bs.auto_input == "touch": await _send_touch(bs, bs.cards[idx].get_global_rect().get_center())
	else: await _send_key(bs, T.KEYS_CARD[idx])
	if bs._order().size() + (0 if bs.pending.is_empty() else 100) == before and bs.can_choose():
		bs.auto_fallbacks += 1; bs.tap_card(idx)

## 自動の手:マスを決める(タッチ = マスのまん中・キー = 矢印/WASD で枠を動かして Space)
static func _auto_tile(bs: BattleScreen, t: Vector2i) -> void:
	if bs.auto_input == "": _auto_tap(bs, t); return
	var was := bs.pending.duplicate()
	if bs.auto_input == "touch":
		await _send_touch(bs, bs.tile_center(t))
	else:
		var ch := bs._choices()
		for k in ch.size() + 1:
			if bs.cursor == t: break
			if bs.pending["need"] == "target":
				await _send_key(bs, KEY_D)
			else:
				var o := bs._planned_pos(bs.seat, bs.plays) if bs.pending["need"] == "dir" else bs._intent_center(bs.pending["target"])
				var d := t - o
				await _send_key(bs, {Vector2i.UP: KEY_W, Vector2i.DOWN: KEY_S, Vector2i.LEFT: KEY_A, Vector2i.RIGHT: KEY_D}.get(d, KEY_W))
				break
		await _send_key(bs, KEY_SPACE)
	if bs.pending == was and not bs.pending.is_empty():
		bs.auto_fallbacks += 1; _auto_tap(bs, t)

## 画面にタッチを 1 回(指を置いて離す)。マウスのまねでボタンと盤に届く(本物のタッチと同じ道)
static func _send_touch(bs: BattleScreen, p: Vector2) -> void:
	var wp := bs.get_viewport().get_final_transform() * p
	for down in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = 0; e.position = wp; e.pressed = down
		Input.parse_input_event(e)
		await bs.get_tree().process_frame; await bs.get_tree().process_frame
	bs.auto_inputs += 1

static func _send_key(bs: BattleScreen, k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e)
		await bs.get_tree().process_frame; await bs.get_tree().process_frame
	bs.auto_inputs += 1

## 画面の点で盤をタップする(本物のタップと同じ道を通す)
static func _auto_tap(bs: BattleScreen, t: Vector2i) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true
	ev.position = bs.tile_center(t)
	bs._on_view_input(ev)

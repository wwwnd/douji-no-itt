# 戦いの画面:勝ち負けの窓・次へ/もう一度・タイトルへ・相棒を待つ窓・つなぎ直す。bs = 戦いの画面(BattleScreen)
extends RefCounted

const T := preload("res://scripts/ui/battle_theme.gd")
const NetData := preload("res://net/net_data.gd")
const BC := preload("res://scripts/battle/board_config.gd")

# ---- 勝ち負け・切れた(大きなタロットの札) ----
static func _show_result(bs: BattleScreen, r: String) -> void:
	var first := bs.result_action == ""
	bs.result_action = r
	if first and bs.auto_input != "": print("[battle %d] AUTO INPUT %s sent=%d fallback=%d" % [bs.seat, bs.auto_input, bs.auto_inputs, bs.auto_fallbacks])
	var show_after := 0.0
	if first: Bgm.stop(bs, 0.8)
	if first: show_after = bs.board.restore_colors() if r == "win" else (bs.board.night_falls() if r == "lose" else 0.0)
	if show_after > 0.0: await bs.get_tree().create_timer(show_after).timeout   # 色がもどる所を窓で隠さない
	if not bs.is_inside_tree(): return
	if first and r in ["win", "lose"]: Bgm.play(bs, r)
	if first and r == "win" and not Bgm.audible(): Sfx.play(bs, "reward")     # BGM があるときは勝ちの曲が代わり
	bs.result_window.visible = true
	bs.wait_window.visible = false
	bs.deck_card.visible = false
	match r:
		"win":
			bs.result_window.card.top.text = "― %s ―" % bs._stage_text()
			bs.result_window.card.band.text = bs.tr("勝ち")
			bs.result_window.card.body.text = bs.tr("色が少しだけ もどった") + "\n" + _down_text(bs) + "\n" + bs.tr("次へ:ごほうびの札を選ぶ")
		"lose":
			bs.result_window.card.top.text = "― %s ―" % bs._stage_text()
			bs.result_window.card.band.text = bs.tr("夜が きた")
			bs.result_window.card.body.text = bs.tr("2 人とも倒れた。\nランタンの火は まだ小さく残っている") + "\n" + _down_text(bs) + "\n" + bs.tr("もう一度:この章のはじめから")
			var m: ShaderMaterial = bs.board.post     # 色があせて夜に(盤の描き方の数字は変えず、明るさの段だけ下げる)
			if bs.reduce_motion(): m.set_shader_parameter("saturation", 0.2)
			else: bs.create_tween().tween_method(func(v): m.set_shader_parameter("saturation", v), BC.SATURATION, 0.2, 0.8)
		_:
			bs.result_window.card.top.text = bs.tr("― 糸が きれた ―")
			bs.result_window.card.band.text = bs.tr("おしまい")
			bs.result_window.card.body.text = bs.tr("相棒がもどらなかった") if bs._closed_why == "partner_timeout" else bs.tr("サーバーとの通信が切れた")
	bs.result_window.card.band.add_theme_color_override("font_color", T.C_INK_BAD if r == "lose" else T.C_INK)
	bs.result_window.btn_go.text = bs.tr(bs._again_word())
	if not bs.reduce_motion():
		bs.result_window.card.scale = Vector2(0.9, 0.9); bs.result_window.card.modulate.a = 0.0
		var tw := bs.result_window.card.create_tween().set_parallel()
		tw.tween_property(bs.result_window.card, "scale", Vector2.ONE, 0.25)
		tw.tween_property(bs.result_window.card, "modulate:a", 1.0, 0.25)
	print("[battle %d] RESULT %s" % [bs.seat, r])
	bs._refresh()

static func _down_text(bs: BattleScreen) -> String:
	var n := 0
	for e in bs.state["enemies"]: if e["hp"] <= 0: n += 1
	return bs.tr("たおした敵 %d / %d") % [n, bs.state["enemies"].size()]

## 待つ窓(大きな札「まって いる」):わけ + 待つ秒。やめて戻る/まつ
static func _show_wait(bs: BattleScreen, why: String, sec: float) -> void:
	bs._wait_until = Time.get_ticks_msec() / 1000.0 + sec
	bs.wait_window.card.set_meta("why", why)
	bs.wait_window.card.body.text = _wait_text(bs)
	bs.wait_window.visible = true

static func _wait_text(bs: BattleScreen) -> String:
	var left := maxi(0, ceili(bs._wait_until - Time.get_ticks_msec() / 1000.0))
	return str(bs.wait_window.card.get_meta("why", "")) + "\n" + bs.tr("あと %d 秒 待ちます。") % left

## 勝ち負けのあと:次へ/もう一度(相棒も押すと同じ部屋で次の "run":ごほうび か 章のはじめの地図)
static func press_again(bs: BattleScreen) -> void:
	if bs.again_sent: return
	if bs.net == null or not bs.net.has_method("send_again") or bs._closed_why != "":
		bs.finished.emit("room"); return
	bs.again_sent = true
	Sfx.play(bs, "ui_tap")
	bs.net.send_again()
	bs.result_window.btn_go.disabled = true
	bs.result_window.card.body.text = bs.tr("相棒を待っている")
	bs._log("%sを押した" % bs._again_word())

static func press_title(bs: BattleScreen) -> void:
	if bs.net != null and bs.net.has_method("leave") and bs.net.is_open():
		bs.net.leave(); bs.net.close()
	bs.net = null
	bs.finished.emit("title")

## 勝ち負けのあとに相棒が出た・部屋が閉じた → 知らせて部屋の画面へ
static func _partner_gone(bs: BattleScreen) -> void:
	bs.leave_note = bs.tr("相棒がタイトルへもどった") if bs._closed_why == "partner_left" else bs.tr("時間が過ぎて部屋が閉じた")
	bs.result_window.card.body.text = bs.leave_note
	bs.result_window.btn_go.disabled = true
	bs._log(bs.leave_note)
	if bs.net: bs.net.close()
	bs.net = null
	await bs.get_tree().create_timer(T.NOTE_SEC).timeout
	if bs.is_inside_tree(): bs.finished.emit("room")


static func _lost_connection(bs: BattleScreen) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if bs._reconnect_until < 0.0:
		bs._reconnect_until = now + NetData.REJOIN_SECONDS
		_show_wait(bs, bs.tr("サーバーとの つながりが切れました。\nつなぎ直しています…"), NetData.REJOIN_SECONDS)
	if now > bs._reconnect_until:
		bs._closed_why = "lost"; _show_result(bs, "closed"); return
	if now >= bs._reconnect_at and bs.net.has_method("open"):
		bs._reconnect_at = now + 2.0
		bs.net.open(bs.net.url)
		_wait_open_rejoin(bs)

static func _wait_open_rejoin(bs: BattleScreen) -> void:
	for k in 40:
		await bs.get_tree().create_timer(0.05).timeout
		bs.net.poll()
		if bs.net.is_open():
			bs.net.rejoin(); bs._reconnect_until = -1.0
			bs.wait_window.visible = false; bs._wait_until = -1.0
			bs._log("つなぎ直した")
			return

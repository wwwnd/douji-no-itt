extends CanvasLayer
class_name SettingsPanel
## メニューの窓。Esc で開く・閉じる。タブ:表示/遊びやすさ(字の大きさ・動きを減らす・ターンの時間)/操作。下に「ゲームに戻る」「タイトルに戻る」「ゲームを終わる」。
## 「タイトルに戻る」「ゲームを終わる」は 1 回確認してから。どちらも中断セーブしてから動く(保存は main.gd が受け持つ)。
## タイトル画面から開いたとき(in_game = false)は、表示と操作のタブ・「閉じる」だけ。
## 操作の項目:割り当てを変える(押したキーで決まる・ぶつかったら入れかえ)。色と字は UiTheme(ui_theme.gd)から。
## 自分のゲームの項目(カメラ・音量など)は、タブを足して入れる。

signal title_requested
signal quit_requested
signal closed

var in_game := false          # false = タイトル画面から開いた(「タイトルに戻る」「ゲームを終わる」を出さない)
var extra_buttons: Array = []  # 自分のゲームのボタン [[字, Callable], …]。add_child の前に入れると、「ゲームに戻る」の右に並ぶ(例:報告を送る)
var _root: Control
var _tabs: TabContainer
var _tier_btns := {}         # 段 → Button
var _lang_btns := {}         # 言語 → Button
var _tier_note: Label
var _full: CheckButton
var _vsync: CheckButton
var _text_btns := {}         # 字の大きさ → Button
var _turn_btns := {}         # ターンの秒 → Button
var _motion: CheckButton
var _marks: CheckButton
var _vol_btns := {}          # 効果音の大きさ(%) → Button
var _bgm_btns := {}          # BGM の大きさ(%) → Button
var _mute: CheckButton
var _key_btns := {}          # 操作 → Button
var _msg: Label
var _bottom: HBoxContainer
var _confirm: HBoxContainer
var _confirm_text: Label
var _confirm_yes: Button
var _confirm_no: Button
var _confirm_action := ""
var _was_captured := false
var _waiting := ""           # 新しいキーを待っている操作
var _wait_frames := 0

func _ready() -> void:
	layer = 10
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new(); dim.color = UiTheme.C_DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var panel := PanelContainer.new()
	var pb := UiTheme.panel_box()
	if in_game:     # ゲームの中のメニューは大きなタロットの札の形(太い枠・上に小さな題)
		pb.set_border_width_all(4); pb.border_color = UiTheme.C_PANEL_BORDER; pb.content_margin_top = 10
	var sk := UiSkin.box("ui_panel", "normal", Vector2(pb.content_margin_left, pb.content_margin_bottom))   # HAKO の窓の枠の絵
	if sk != null: sk.content_margin_top = pb.content_margin_top
	panel.add_theme_stylebox_override("panel", sk if sk != null else pb)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)    # 上に寄せる(下の安全な場所 21 pt に下のボタンを入れない)
	panel.custom_minimum_size = Vector2(700, 0)
	panel.offset_top = 12
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var head := UiTheme.label("― メニュー ―" if in_game else "設定", UiTheme.FS_HEAD, UiTheme.C_TEXT_ACCENT)
	if in_game: head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	_tabs = TabContainer.new()
	UiTheme.style_tabs(_tabs)
	v.add_child(_tabs)
	_tabs.add_child(_gfx_tab())
	_tabs.add_child(_play_tab())
	_tabs.add_child(_sound_tab())
	_tabs.add_child(_keys_tab())
	for i in _tabs.get_tab_count():
		_tabs.set_tab_title(i, {"gfx": "表示", "play": "遊びやすさ", "sound": "音", "keys": "操作"}[str(_tabs.get_child(i).name)])
	_msg = UiTheme.label("", UiTheme.FS_BODY, UiTheme.C_TEXT_ACCENT)
	_msg.custom_minimum_size.y = UiTheme.FS_BODY + 6
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_msg)
	v.add_child(UiTheme.separator())
	# 下のボタン:左に「戻る」、右に「タイトルに戻る」「ゲームを終わる」(取り消せない物ほど右・赤い字)
	_bottom = HBoxContainer.new(); _bottom.add_theme_constant_override("separation", UiTheme.GAP)
	v.add_child(_bottom)
	var back := UiTheme.button("ゲームに戻る(Esc)" if in_game else "閉じる(Esc)")
	back.custom_minimum_size.x = 220
	back.pressed.connect(toggle)
	_bottom.add_child(back)
	for eb in extra_buttons:
		var xb := UiTheme.button(str(eb[0]))
		xb.pressed.connect(eb[1])
		_bottom.add_child(xb)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom.add_child(sp)
	if in_game:
		var to_title := UiTheme.button("タイトルに戻る")
		to_title.pressed.connect(_ask.bind("title"))
		_bottom.add_child(to_title)
		if not OS.has_feature("web"):    # ブラウザのタブはゲームから閉じられないので出さない
			var quit := UiTheme.button("ゲームを終わる", true)
			quit.pressed.connect(_ask.bind("quit"))
			_bottom.add_child(quit)
	# 確認(下のボタンと入れかわる)
	_confirm = HBoxContainer.new(); _confirm.add_theme_constant_override("separation", UiTheme.GAP)
	_confirm_text = UiTheme.label("", UiTheme.FS_BODY)
	_confirm_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm.add_child(_confirm_text)
	_confirm_yes = UiTheme.button("はい"); _confirm_yes.custom_minimum_size.x = 120   # どちらも自動で保存するので赤くしない
	_confirm_yes.pressed.connect(_confirm_ok)
	_confirm.add_child(_confirm_yes)
	_confirm_no = UiTheme.button("いいえ"); _confirm_no.custom_minimum_size.x = 120
	_confirm_no.pressed.connect(_confirm_cancel)
	_confirm.add_child(_confirm_no)
	_confirm.visible = false
	v.add_child(_confirm)
	_root.visible = false
	Keys.i.changed.connect(_refresh_keys)

## 言葉が変わったら、自分で組み立てた字(キーの名前・段の説明)を作り直す
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _tier_note:
		_refresh_keys(); _refresh_gfx()

## ---- 確認 ----
func _ask(action: String) -> void:
	_confirm_action = action
	_confirm_text.text = "タイトルに戻りますか?\nいまの場所を自動で保存します。" if action == "title" else "ゲームを終わりますか?\nいまの場所を保存し、次はここから。"
	_bottom.visible = false; _confirm.visible = true
	_confirm_no.grab_focus()      # まちがえて Enter を押しても終わらないように

func _confirm_cancel() -> void:
	_confirm_action = ""
	_confirm.visible = false; _bottom.visible = true

func _confirm_ok() -> void:
	var a := _confirm_action
	_confirm_cancel()
	if a == "title": title_requested.emit()
	elif a == "quit": quit_requested.emit()

## ---- 画質のタブ ----
func _gfx_tab() -> Control:
	Gfx.ensure_loaded()
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", UiTheme.GAP)
	v.name = "gfx"
	# 言語(いちばん上。はじめは English)
	var lrow := HBoxContainer.new(); lrow.add_theme_constant_override("separation", UiTheme.GAP)
	var ll := UiTheme.label("言語", UiTheme.FS_CONTROL); ll.custom_minimum_size.x = 200
	lrow.add_child(ll)
	var lgroup := ButtonGroup.new()
	for lang in I18n.LANGS:
		var lb := UiTheme.choice(I18n.LANG_NAMES[lang])
		lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # 言語の名前は訳さない
		lb.custom_minimum_size.x = 120
		lb.button_group = lgroup
		lb.pressed.connect(func(): Gfx.set_value("lang", lang, get_tree()); _refresh_gfx())
		lrow.add_child(lb)
		_lang_btns[lang] = lb
	v.add_child(lrow)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", UiTheme.GAP)
	var l := UiTheme.label("画質", UiTheme.FS_CONTROL); l.custom_minimum_size.x = 200
	row.add_child(l)
	var group := ButtonGroup.new()
	for t in Gfx.TIER_ORDER:
		var b := UiTheme.choice(Gfx.TIER_NAMES[t])
		b.button_group = group
		b.pressed.connect(func(): _set_tier(t))
		row.add_child(b)
		_tier_btns[t] = b
	v.add_child(row)
	_tier_note = UiTheme.label("", UiTheme.FS_SMALL, UiTheme.C_TEXT_SUB)
	_tier_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tier_note.custom_minimum_size = Vector2(600, 22)
	v.add_child(_tier_note)
	var frow := HBoxContainer.new(); frow.add_theme_constant_override("separation", UiTheme.GAP * 2)
	_full = UiTheme.check("全画面"); frow.add_child(_full)
	_vsync = UiTheme.check("垂直同期"); frow.add_child(_vsync)
	v.add_child(frow)
	_full.toggled.connect(func(b): Gfx.set_value("fullscreen", b, get_tree()))
	_vsync.toggled.connect(func(b): Gfx.set_value("vsync", b, get_tree()))
	if OS.has_feature("web"):
		frow.visible = false
	_refresh_gfx()
	return v

## ---- 遊びやすさのタブ:字の大きさ・動きを減らす・ターンの時間(どれも user://graphics.json に覚える) ----
func _play_tab() -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", UiTheme.GAP)
	v.name = "play"
	var BT := preload("res://scripts/ui/battle_theme.gd")
	var Data := preload("res://rules/data/battle_data.gd")
	v.add_child(_choice_row("字の大きさ", BT.TEXT_SIZE_ORDER, BT.TEXT_SIZE_NAMES, "text_size", _text_btns))
	var crow := HBoxContainer.new(); crow.add_theme_constant_override("separation", UiTheme.GAP * 2)
	_motion = UiTheme.check("動きを減らす")
	_motion.tooltip_text = tr("ゆれ・画面のふちの赤・数の動きを止める")
	_motion.toggled.connect(func(b): Gfx.set_value("reduce_motion", b, get_tree()))
	crow.add_child(_motion)
	_marks = UiTheme.check("予告の模様を濃く")
	_marks.tooltip_text = tr("敵の予告のしま・格子をはっきり")
	_marks.toggled.connect(func(b): Gfx.set_value("strong_marks", b, get_tree()))
	crow.add_child(_marks)
	v.add_child(crow)
	var names := {}
	for t in Data.TURN_SECONDS_CHOICES: names[t] = tr("%d 秒") % t
	v.add_child(_choice_row("ターンの時間", Data.TURN_SECONDS_CHOICES, names, "turn_seconds", _turn_btns))
	v.add_child(_note("ターンの時間は、部屋を作る人の設定を 2 人で使います(2 章から。1 章は練習で時間なし)。"))
	_refresh_play()
	return v

## ---- 音のタブ:効果音の大きさ・BGM の大きさ・音を消す(user://graphics.json に覚える。音が無くても全部が目で分かる) ----
func _sound_tab() -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", UiTheme.GAP)
	v.name = "sound"
	var names := {}
	for p in Gfx.SFX_VOLUMES: names[p] = "%d %%" % p
	v.add_child(_choice_row("効果音の大きさ", Gfx.SFX_VOLUMES, names, "sfx_volume", _vol_btns))
	for k in _vol_btns: _vol_btns[k].pressed.connect(func(): Sfx.play(self, "ui_tap"))     # 押すと その大きさで鳴る
	var bgm_names := {}
	for p in Gfx.BGM_VOLUMES: bgm_names[p] = "なし" if p == 0 else "%d %%" % p
	v.add_child(_choice_row("BGM の大きさ", Gfx.BGM_VOLUMES, bgm_names, "bgm_volume", _bgm_btns))
	_mute = UiTheme.check("音を消す")
	_mute.toggled.connect(func(b): Gfx.set_value("sfx_mute", b, get_tree()); Sfx.play(self, "ui_tap"))
	v.add_child(_mute)
	v.add_child(_note("音を消しても、決めた・相棒が決めた・ダメージ・残り秒・つながり は全部 画面の字と印で分かります。"))
	_refresh_play()
	return v

func _choice_row(title: String, keys: Array, names: Dictionary, setting: String, store: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", UiTheme.GAP)
	var l := UiTheme.label(title, UiTheme.FS_CONTROL); l.custom_minimum_size.x = 200
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var group := ButtonGroup.new()
	for k in keys:
		var b := UiTheme.choice(str(names[k]))
		b.custom_minimum_size.x = 120
		b.button_group = group
		b.pressed.connect(func(): Gfx.set_value(setting, k, get_tree()); _refresh_play())
		row.add_child(b)
		store[k] = b
	return row

func _refresh_play() -> void:
	if _motion == null: return
	for k in _text_btns.keys(): _text_btns[k].set_pressed_no_signal(k == str(Gfx.settings.get("text_size", "small")))
	for k in _turn_btns.keys(): _turn_btns[k].set_pressed_no_signal(k == RoomScreen.turn_seconds())
	_motion.set_pressed_no_signal(bool(Gfx.settings.get("reduce_motion", false)))
	_marks.set_pressed_no_signal(bool(Gfx.settings.get("strong_marks", false)))
	for k in _vol_btns.keys(): _vol_btns[k].set_pressed_no_signal(k == int(Gfx.settings.get("sfx_volume", 100)))
	for k in _bgm_btns.keys(): _bgm_btns[k].set_pressed_no_signal(k == int(Gfx.settings.get("bgm_volume", 100)))
	if _mute: _mute.set_pressed_no_signal(bool(Gfx.settings.get("sfx_mute", false)))

func _set_tier(t: String) -> void:
	Gfx.set_value("tier", t, get_tree())
	_refresh_gfx()
	_say(tr("画質を「%s」にしました") % tr(Gfx.TIER_NAMES[t]))

func _refresh_gfx() -> void:
	var t: String = Gfx.settings.tier
	for k in _tier_btns.keys(): _tier_btns[k].set_pressed_no_signal(k == t)
	for k in _lang_btns.keys(): _lang_btns[k].set_pressed_no_signal(k == str(Gfx.settings.lang))
	_tier_note.text = Gfx.TIER_NOTES[t]
	_full.set_pressed_no_signal(Gfx.settings.fullscreen)
	_vsync.set_pressed_no_signal(Gfx.settings.vsync)

## ---- 操作のタブ ----
func _keys_tab() -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", UiTheme.GAP)
	v.name = "keys"
	var grid := GridContainer.new(); grid.columns = 6
	grid.add_theme_constant_override("h_separation", UiTheme.GAP); grid.add_theme_constant_override("v_separation", UiTheme.GAP)
	for a in Keys.ACTIONS:
		var l := UiTheme.label(a[1], UiTheme.FS_BODY); l.custom_minimum_size.x = 120
		grid.add_child(l)
		var b := UiTheme.button(""); b.custom_minimum_size = Vector2(160, UiTheme.TAP_H)
		b.pressed.connect(_start_wait.bind(a[0]))
		grid.add_child(b)
		_key_btns[a[0]] = b
	v.add_child(grid)
	var reset := UiTheme.button("はじめの割り当てに戻す")
	reset.pressed.connect(func(): Keys.i.reset_defaults(); _say("はじめの割り当てに戻しました"))
	v.add_child(reset)
	_refresh_keys()
	return v

func _refresh_keys() -> void:
	for a in _key_btns.keys():
		if a != _waiting: _key_btns[a].text = Keys.i.names_of(a)

func _start_wait(action: String) -> void:
	_cancel_wait()
	_waiting = action
	_wait_frames = 2     # ボタンを押したクリックそのものは拾わない
	_key_btns[action].text = tr("キーを押す…")
	_say(tr("「%s」:キーかマウスのボタンを押す(Esc でやめる)") % Keys.i.label_of(action))

func _cancel_wait() -> void:
	if _waiting != "":
		var a := _waiting; _waiting = ""
		_key_btns[a].text = Keys.i.names_of(a)

func _process(_dt: float) -> void:
	if _wait_frames > 0: _wait_frames -= 1

func _input(e: InputEvent) -> void:
	if _waiting == "" or not _root.visible: return
	if _wait_frames > 0 and e is InputEventMouseButton: return
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		_cancel_wait(); _say("やめました")
		get_viewport().set_input_as_handled()
		return
	var spec := Keys.i.spec_from_event(e)
	if spec == "": return
	get_viewport().set_input_as_handled()
	var a := _waiting; _waiting = ""
	var other := Keys.i.rebind(a, spec)
	if other != "":
		_say(tr("「%s」を %s に。「%s」は %s に") % [Keys.i.label_of(a), Keys.i.spec_name(spec), Keys.i.label_of(other), Keys.i.names_of(other)])
	else:
		_say(tr("「%s」を %s に") % [Keys.i.label_of(a), Keys.i.spec_name(spec)])
	_refresh_keys()

func _say(t: String) -> void:
	_msg.text = t

## ---- 部品(UiTheme の部品を並べるだけ) ----
func _slider_row(title: String, lo: float, hi: float, st: float) -> Array:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12)
	var l := UiTheme.label(title, UiTheme.FS_CONTROL); l.custom_minimum_size.x = 200
	row.add_child(l)
	var sl := UiTheme.slider(lo, hi, st)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(240, 32)
	row.add_child(sl)
	var val := UiTheme.label("", UiTheme.FS_CONTROL); val.custom_minimum_size.x = 40
	row.add_child(val)
	return [row, sl, val]

func _note(t: String) -> Label:
	var l := UiTheme.label(t, UiTheme.FS_SMALL, UiTheme.C_TEXT_SUB)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 600
	return l

func is_open() -> bool:
	return _root.visible

func is_waiting_key() -> bool:
	return _waiting != ""

## タブを名前で開く(gfx / keys)。自動の試し用
func open_tab(tab_name: String) -> void:
	if not _root.visible: toggle()
	for i in _tabs.get_tab_count():
		if str(_tabs.get_child(i).name) == tab_name: _tabs.current_tab = i

func toggle() -> void:
	if not _root.visible:
		_refresh_keys()
		_refresh_gfx()
		_refresh_play()
		_confirm_cancel()
		_say("")
		_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE      # 窓を開いたときだけカーソルを出す
		_root.visible = true
		_tabs.get_tab_bar().grab_focus()
	else:
		_cancel_wait()
		_confirm_cancel()
		_root.visible = false
		closed.emit()       # カーソルを消すのは持ち主(main.gd)が決める

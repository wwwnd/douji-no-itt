extends CanvasLayer
class_name SettingsPanel
## メニューの窓。Esc で開く・閉じる。タブ:表示/操作。下に「ゲームに戻る」「タイトルに戻る」「ゲームを終わる」。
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
	panel.add_theme_stylebox_override("panel", UiTheme.panel_box())
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(700, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(UiTheme.label("メニュー" if in_game else "設定", UiTheme.FS_HEAD, UiTheme.C_TEXT_ACCENT))
	_tabs = TabContainer.new()
	UiTheme.style_tabs(_tabs)
	v.add_child(_tabs)
	_tabs.add_child(_gfx_tab())
	_tabs.add_child(_keys_tab())
	for i in _tabs.get_tab_count():
		_tabs.set_tab_title(i, {"gfx": "表示", "keys": "操作"}[str(_tabs.get_child(i).name)])
	_msg = UiTheme.label("", UiTheme.FS_BODY, UiTheme.C_TEXT_ACCENT)
	_msg.custom_minimum_size.y = 24
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_msg)
	v.add_child(UiTheme.separator())
	# 下のボタン:左に「戻る」、右に「タイトルに戻る」「ゲームを終わる」(取り消せない物ほど右・赤い字)
	_bottom = HBoxContainer.new(); _bottom.add_theme_constant_override("separation", UiTheme.GAP)
	v.add_child(_bottom)
	var back := UiTheme.button("ゲームに戻る(Esc)" if in_game else "閉じる(Esc)")
	back.custom_minimum_size.x = 190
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
	_confirm_yes = UiTheme.button("はい"); _confirm_yes.custom_minimum_size.x = 96   # どちらも自動で保存するので赤くしない
	_confirm_yes.pressed.connect(_confirm_ok)
	_confirm.add_child(_confirm_yes)
	_confirm_no = UiTheme.button("いいえ"); _confirm_no.custom_minimum_size.x = 96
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
	var lrow := HBoxContainer.new(); lrow.add_theme_constant_override("separation", 8)
	var ll := UiTheme.label("言語", UiTheme.FS_CONTROL); ll.custom_minimum_size.x = 170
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
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
	var l := UiTheme.label("画質", UiTheme.FS_CONTROL); l.custom_minimum_size.x = 170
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
	_full = UiTheme.check("全画面"); v.add_child(_full)
	_vsync = UiTheme.check("垂直同期"); v.add_child(_vsync)
	_full.toggled.connect(func(b): Gfx.set_value("fullscreen", b, get_tree()))
	_vsync.toggled.connect(func(b): Gfx.set_value("vsync", b, get_tree()))
	if OS.has_feature("web"):
		_full.visible = false; _vsync.visible = false
	_refresh_gfx()
	return v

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
	var grid := GridContainer.new(); grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12); grid.add_theme_constant_override("v_separation", 4)
	for a in Keys.ACTIONS:
		var l := UiTheme.label(a[1], UiTheme.FS_BODY); l.custom_minimum_size.x = 120
		grid.add_child(l)
		var b := UiTheme.button(""); b.custom_minimum_size = Vector2(160, 38)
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
	var l := UiTheme.label(title, UiTheme.FS_CONTROL); l.custom_minimum_size.x = 170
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

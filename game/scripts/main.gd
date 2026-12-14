extends Control
## サンプルのゲーム画面(ここを自分のゲームに置きかえる)。タイトルの「つづきから」「はじめから」で来る。
## オープニングとのつなぎで、自分のゲームでも同じことをする所は 4 つ:
##  1. Keys.ensure() を最初に呼ぶ(操作の割り当て)。
##  2. Loading・タイトルの背景と環境音(/root/BootAmbience)を stop_now() で止める。
##  3. SaveGame.start_mode("new" / "continue")を見て、始め方を決める。
##  4. メニュー(SettingsPanel・in_game = true)の「タイトルに戻る」で res://title.tscn へ、「ゲームを終わる」で保存して終わる。

var settings: SettingsPanel
var _fade: ColorRect

func _ready() -> void:
	Keys.ensure()
	var amb := get_node_or_null("/root/BootAmbience")   # Loading・タイトルの背景と環境音は、ゲームの中では出さない
	if amb and amb.has_method("stop_now"): amb.call("stop_now")
	Gfx.ensure_loaded(); I18n.set_lang(str(Gfx.settings.lang))   # 画面の字を作る前に言葉を決める
	Gfx.apply(get_tree())                                         # 画質はゲームに入るときに当てる(タイトルでは当てない)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new(); bg.color = UiTheme.C_TITLE_BG_BOTTOM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", UiTheme.GAP)
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH; col.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(col)
	var how := "はじめから始めました" if SaveGame.start_mode == "new" else "つづきから始めました"
	if SaveGame.start_mode == "new": SaveGame.erase()
	SaveGame.start_mode = "auto"
	for t in [["ここからゲームが始まります", UiTheme.FS_TITLE, UiTheme.C_TEXT_ACCENT], [how, UiTheme.FS_BODY, UiTheme.C_TEXT],
			["(サンプルの場面です。Esc でメニュー)", UiTheme.FS_SMALL, UiTheme.C_TEXT_SUB]]:
		var l := UiTheme.label(t[0], t[1], t[2]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	settings = SettingsPanel.new(); settings.in_game = true; add_child(settings)
	settings.title_requested.connect(_to_title)
	settings.quit_requested.connect(_quit)
	settings.closed.connect(func(): Input.mouse_mode = Input.MOUSE_MODE_HIDDEN)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().auto_accept_quit = false       # 窓の×・Alt+F4 でも保存してから終わる
	_fade = ColorRect.new(); _fade.color = UiTheme.C_FADE     # 暗い所から明ける
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT); _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 0.8)
	for arg in OS.get_cmdline_user_args():     # 試し用:--game-menu=秒 でメニューを開く/--game-title=秒 でタイトルに戻る
		if arg.begins_with("--game-menu="):
			get_tree().create_timer(float(arg.substr(12))).timeout.connect(settings.toggle)
		if arg.begins_with("--game-title="):
			get_tree().create_timer(float(arg.substr(13))).timeout.connect(_to_title)

func _save() -> void:
	SaveGame.write({"sample": true})     # 自分のゲームでは、いまの場所と状態を入れる

func _to_title() -> void:
	_save()
	get_tree().auto_accept_quit = true
	get_tree().change_scene_to_file("res://title.tscn")

func _quit() -> void:
	_save()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: _quit()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		settings.toggle()
		get_viewport().set_input_as_handled()

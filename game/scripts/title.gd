extends Control
## タイトル画面。起動したとき(ロゴ・Loading のあと)と、メニューの「タイトルに戻る」で来る。
## 背景が暗くなる → 題名が波紋とともに浮かぶ → Press Any Key → 右下に大きなボタン 2 つ →「あそぶ」で部屋の画面(タイトルの延長)。
## 作者の決定(2026-12-14「スマホで選択するなら押しやすいボタン形式に・無駄な選択肢は省く」):
##   テンプレートの字だけのメニュー(つづきから/はじめから/設定/ゲームを終わる)をやめ、「あそぶ」「設定」の 2 つだけの大きなボタン
##   (BattleTheme.ROOM_BTN_PT・右下の親指の届く所・安全な場所の内)。続きは 2 人の部屋から始まるので「つづきから」は要らない。
##   終わるのはネイティブの PC 版だけ:窓の × か Esc(丸い幕の終わる確認)。パソコンは矢印と Enter でも押せる。
##   部屋の画面は別の画面にせず、この背景(3D の世界・題字・曲)を止めずに上に出す(main.gd・room_screen.gd)。
##   部屋から「もどる」で来たとき(skip_intro)は、題名の出る動きを飛ばしてすぐボタンを出す。
## 題名・字は boot/opening_config.gd(GAME_TITLE・TEXT)。ボタンの色と大きさは BattleTheme から。動きの秒数はこのファイルの中(変えない)。

const Cfg := preload("res://boot/opening_config.gd")
const T := preload("res://scripts/ui/battle_theme.gd")

## 部屋の画面から「もどる」で来た:題名はもう出ているので、出る動きを飛ばす(main.gd が立てる)
static var skip_intro := false

var _list: VBoxContainer     # 右下の大きなボタン(あそぶ・設定)
var _play: Button
var _settings: SettingsPanel   # はじめて開くときに作る(部品が多く、タイトルの始まりで作ると一瞬止まる)
var _amb: Node             # Loading から続く背景と環境音(入口の boot/ambience.gd。無いこともある)
var _starting := false

var _dim: ColorRect
var _name_box: SubViewportContainer
var _name_mat: ShaderMaterial
var _press: Label
var _press_t := -1.0        # Press Any Key のぽやぽや(-1 = 出ていない)
var _waiting_key := false
var _col: VBoxContainer
var _quit_layer: Control      # 終わる確認(終了/戻る)。ESC か Quit Game で出る(作者 2026-12-04)
var _quit_veil: ColorRect
var _quit_box: HBoxContainer
var _quit_back: Button
var _quit_return_focus: Control
const GAME_TITLE := Cfg.GAME_TITLE     # ゲームの題名
const NAME_FS := Cfg.TITLE_FONT_SIZE   # 題名の大きさ
const NAME_W := Cfg.TITLE_BOX_W
const NAME_H := Cfg.TITLE_BOX_H
const FADE_DIM := 2.4      # Loading のあと、背景が少しずつ暗くなる(作者 2026-12-03「タイトル画面がゆっくりフェードインするように」)

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Keys.ensure()
	Updater.mark_boot_ok()   # 本体が動くところまで来た(新しい版は大丈夫)
	Gfx.apply_light(get_tree())   # 画質はゲームに入るとき(main.gd)に当てる。ここで当てると切りかわりで一瞬止まる
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# 背景:Loading 画面から続く背景と環境音があれば、そのまま使う(2026-12-03 作者「タイトル画面までずっと背景と音が続いていてほしい」)。
	# 無いとき(自動の試し・エディタから直接)は、前の暗い下地。入口の部品なので、名前で探して call する。
	_amb = get_node_or_null("/root/BootAmbience")
	_start_bgm()
	if _amb and _amb.has_method("fade_in"):
		_amb.call("fade_in", 0.8)
		var dim := ColorRect.new()      # 動く絵の上でも字とボタンが読めるように、字のあるまん中だけ少し暗くする
		# 前は画面全体に同じ暗さ(C_TITLE_DIM)。四隅が暗すぎた(作者 2026-12-04)ので、まん中が濃く外へうすくなる形に
		var dm := ShaderMaterial.new(); dm.shader = load("res://shaders/quit_veil.gdshader")
		dm.set_shader_parameter("strength", UiTheme.C_TITLE_DIM.a * 1.25)
		dm.set_shader_parameter("size", 0.62)
		dm.set_shader_parameter("aspect", get_viewport_rect().size.aspect())
		dim.material = dm
		dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dim)
		_dim = dim
	else:
		_amb = null
		var bg := TextureRect.new()
		var g := Gradient.new(); g.colors = PackedColorArray([UiTheme.C_TITLE_BG_TOP, UiTheme.C_TITLE_BG_BOTTOM])
		var gt := GradientTexture2D.new(); gt.gradient = g
		gt.fill_from = Vector2(0.5, 0.0); gt.fill_to = Vector2(0.5, 1.0); gt.width = 4; gt.height = 256
		bg.texture = gt; bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	var col := VBoxContainer.new(); _col = col; col.add_theme_constant_override("separation", UiTheme.GAP)
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.custom_minimum_size = Vector2(360, 0)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH; col.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(col)
	var name_l := UiTheme.display(GAME_TITLE, NAME_FS, UiTheme.C_TEXT_ACCENT)   # 大きな英字
	# 名前は SubViewport に描いて、波紋といっしょに浮かび上がらせる(shaders/title_reveal)
	_name_box = SubViewportContainer.new(); _name_box.stretch = true
	_name_box.custom_minimum_size = Vector2(NAME_W, NAME_H)
	_name_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_name_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new(); vp.transparent_bg = true; vp.size = Vector2i(NAME_W, NAME_H)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_name_box.add_child(vp)
	name_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp.add_child(name_l)
	_name_mat = ShaderMaterial.new(); _name_mat.shader = load("res://shaders/title_reveal.gdshader")
	_name_mat.set_shader_parameter("aspect", float(NAME_W) / NAME_H)
	_name_mat.set_shader_parameter("prog", 1.0)
	_name_box.material = _name_mat
	col.add_child(_name_box)
	if _amb and _amb.has_method("has_world_title") and _amb.call("has_world_title"):
		name_l.modulate.a = 0.0     # 題名は背景の 3D の世界に HAKO の字で出る(並びと動きはそのまま・作者 2026-12-14)
	var sub := UiTheme.label("", UiTheme.FS_SMALL, UiTheme.C_TEXT_SUB)     # 題名の下の小さな字の場所(いまは使わない。並びと動きをそろえるために残す)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	sub.visible = false
	var gap := Control.new(); gap.custom_minimum_size.y = 36; col.add_child(gap)
	# Press Any Key(小さく・少しうすい白・ぽやぽや)。押すとメニューが出る(作者 2026-12-03)
	_press = UiTheme.label(Cfg.PRESS_ANY_KEY, UiTheme.FS_BODY, Cfg.C_PRESS)
	_press.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press.visible = false   # 背景が無いとき(自動の試し)は出さない。あるときは _intro で並びに入れて、見えないままにしておく
	col.add_child(_press)
	# 右下(右の親指):上に「設定」、いちばん下(親指のいちばん近く)に「あそぶ」
	_list = VBoxContainer.new(); _list.add_theme_constant_override("separation", int(T.px(T.ROOM_BTN_GAP_PT)))
	add_child(_list)
	var set_b := T.keyable(T.button(Cfg.ja("settings"), T.ROOM_BTN_PT)); set_b.pressed.connect(_open_settings)
	_play = T.keyable(T.button(Cfg.ja("play"), T.ROOM_BTN_PT, true)); _play.pressed.connect(press_play)
	_list.add_child(set_b); _list.add_child(_play)
	get_viewport().size_changed.connect(_layout)
	_layout()
	# 言葉の切りかえは設定の中だけ(作者 2026-12-04「右下の EN JA は消していい。Settings の中だけで」)
	_build_quit()
	if _amb and not skip_intro: _intro(sub)
	else: _show_now()
	skip_intro = false
	for s in OS.get_cmdline_user_args():     # 試し用:--titleshot=ファイル で撮って終わる
		if s.begins_with("--titleshot="):
			await get_tree().create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(s.trim_prefix("--titleshot="))
			get_tree().quit()

## Loading のあと(作者 2026-12-03):背景がゆっくり暗くなる → 背景に大きな波紋が広がり、名前がその輪の内側から浮かび上がる
## → 下に「Press Any Key」がぽやぽや → なにか押すとメニューが出る。出きるまでは押しても何も起きない。
func _intro(sub: Control) -> void:
	_dim.modulate.a = 0.0
	_name_mat.set_shader_parameter("prog", 0.0)
	for c in [sub, _list]: c.modulate.a = 0.0
	_list.visible = false
	_press.visible = true; _press.modulate.a = 0.0     # はじめから並びに入れておく(出たときに題名がカクッと上へ動かないように・作者 2026-12-04)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 1.0, FADE_DIM).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if _amb and _amb.has_method("big_ripple"): _amb.call("big_ripple", _name_uv())).set_delay(0.7)
	tw.tween_method(func(v): _name_mat.set_shader_parameter("prog", v), 0.0, 1.0, 4.2).set_delay(0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(sub, "modulate:a", 1.0, 1.6).set_delay(2.8)
	tw.chain().tween_callback(func():
		_press_t = 0.0; _waiting_key = true)
	for arg in OS.get_cmdline_user_args():     # 試し用:--title-press=秒 で、その秒数のあとにキーを押したことにする
		if arg.begins_with("--title-press="):
			while not _waiting_key: await get_tree().process_frame      # Press Any Key が出てから数える
			await get_tree().create_timer(float(arg.substr(14))).timeout
			var k := InputEventKey.new(); k.keycode = KEY_SPACE; k.pressed = true
			Input.parse_input_event(k)
	for arg in OS.get_cmdline_user_args():     # 試し用:--title-start=秒 で、メニューが出てからその秒数のあとに、選ばれている項目(あそぶ)を押したことにする
		if arg.begins_with("--title-start="):
			while not _list.visible: await get_tree().process_frame
			await get_tree().create_timer(float(arg.substr(14))).timeout
			if not _play.has_focus(): press_play(); continue     # タッチの端末はキーの枠が無いので、指で押したことにする
			var k3 := InputEventKey.new(); k3.keycode = KEY_ENTER; k3.physical_keycode = KEY_ENTER; k3.pressed = true
			Input.parse_input_event(k3)
			await get_tree().create_timer(0.1).timeout      # ボタンは「はなしたとき」に押されたことになる
			var k4 := InputEventKey.new(); k4.keycode = KEY_ENTER; k4.physical_keycode = KEY_ENTER; k4.pressed = false
			Input.parse_input_event(k4)
	for arg in OS.get_cmdline_user_args():     # 試し用:--title-esc=秒 で、メニューが出てからその秒数のあとに ESC を押したことにする
		if arg.begins_with("--title-esc="):
			while not _list.visible: await get_tree().process_frame
			await get_tree().create_timer(float(arg.substr(12))).timeout
			var k2 := InputEventAction.new(); k2.action = "menu"; k2.pressed = true
			Input.parse_input_event(k2)

## 名前のまん中が画面のどこか(0〜1)
func _name_uv() -> Vector2:
	var r := _name_box.get_global_rect()
	var vs := get_viewport_rect().size
	return (r.position + r.size * 0.5) / vs if r.size.x > 0.0 else Vector2(0.5, 0.35)

func _process(dt: float) -> void:
	if _press_t < 0.0: return
	_press_t += dt
	# ぽやぽや:0.18〜0.55 のあいだを、ゆっくり息をするように(出はじめは 0 から)
	var a := 0.365 + 0.185 * sin(_press_t * TAU / 2.6 - PI * 0.5)
	_press.modulate.a = a * smoothstep(0.0, 1.2, _press_t)

func _input(e: InputEvent) -> void:
	if not _waiting_key or _quit_layer.visible: return
	var pressed := (e is InputEventKey or e is InputEventMouseButton) and e.is_pressed() and not e.is_echo()
	if not pressed: return
	if e.is_action_pressed("menu") and not OS.has_feature("web"):    # Press Any Key の間の ESC は、終わる確認
		get_viewport().set_input_as_handled(); _ask_quit(); return
	get_viewport().set_input_as_handled()
	_waiting_key = false
	_press_t = -1.0
	var tw := create_tween()
	tw.tween_property(_press, "modulate:a", 0.0, 0.35)
	tw.tween_callback(_show_menu)

## Press Any Key を消してボタンを出す。ボタンは題名の並びの外(右下)なので、題名は動かない
## (Press Any Key は見えないまま並びに残す:消すと題名がカクッと動く・作者 2026-12-04)
func _show_menu() -> void:
	_list.visible = true
	if _play.focus_mode != Control.FOCUS_NONE: _play.grab_focus()
	create_tween().tween_property(_list, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)

## 部屋から戻ったとき・背景が無いとき(自動の試し):動きなしで、すぐボタン
func _show_now() -> void:
	if _dim: _dim.modulate.a = 1.0
	_list.visible = true; _list.modulate.a = 1.0
	if _play.focus_mode != Control.FOCUS_NONE: _play.grab_focus()

## 右下(安全な場所の内)にボタンを置く
func _layout() -> void:
	var vs := get_viewport_rect().size
	_list.reset_size()
	var ls := _list.get_combined_minimum_size()
	_list.size = ls
	_list.position = Vector2(vs.x - T.side_px() - ls.x, vs.y - T.bottom_px() - ls.y)

## 押せる物の一覧(点検のテストが使う)
func tappables() -> Array:
	return _list.get_children() if _list.visible else []

## ---- 終わる確認(終了/戻る) ----
## 字のうしろに、まん中が黒く外へ広がる幕(shaders/quit_veil)。はじめに選ばれているのは「戻る」。ESC でも戻る。
func _build_quit() -> void:
	_quit_layer = Control.new(); _quit_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quit_layer.mouse_filter = Control.MOUSE_FILTER_STOP      # うしろのメニューを押せないように
	_quit_layer.visible = false
	add_child(_quit_layer)
	_quit_veil = ColorRect.new(); _quit_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quit_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/quit_veil.gdshader")
	_quit_veil.material = m
	_quit_layer.add_child(_quit_veil)
	_quit_box = HBoxContainer.new(); _quit_box.add_theme_constant_override("separation", 40)   # 横並び(作者 2026-12-04)
	_quit_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_quit_box.set_anchors_preset(Control.PRESET_CENTER)
	_quit_box.grow_horizontal = Control.GROW_DIRECTION_BOTH; _quit_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_quit_box.custom_minimum_size = Vector2(420, 0)
	_quit_layer.add_child(_quit_box)
	var q := UiTheme.menu_item(Cfg.ja("quit"), true); q.pressed.connect(func(): get_tree().quit())
	_quit_back = UiTheme.menu_item(Cfg.ja("return")); _quit_back.pressed.connect(_close_quit)
	for b in [q, _quit_back]: b.custom_minimum_size.x = 170      # 左右の細い線が入る幅
	_quit_box.add_child(q); _quit_box.add_child(_quit_back)

func _open_settings() -> void:
	if _settings == null:
		_settings = SettingsPanel.new()     # cam なし = 画質と操作だけ
		add_child(_settings)
	_settings.toggle()

func _ask_quit() -> void:
	if _quit_layer.visible or _starting: return
	_quit_return_focus = get_viewport().gui_get_focus_owner()
	_quit_layer.visible = true
	var mat: ShaderMaterial = _quit_veil.material
	mat.set_shader_parameter("aspect", get_viewport_rect().size.aspect())
	mat.set_shader_parameter("spread", 0.0)
	_quit_box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): mat.set_shader_parameter("spread", v), 0.0, 1.0, 0.7)
	tw.tween_property(_quit_box, "modulate:a", 1.0, 0.45).set_delay(0.2)
	tw.tween_property(_list, "modulate:a", 0.0, 0.3)        # うしろのメニューは消す(重なって見えないように)
	tw.tween_property(_press, "modulate:a", 0.0, 0.3)
	_press_t = -1.0 if _waiting_key else _press_t
	_quit_back.grab_focus()

func _close_quit() -> void:
	if not _quit_layer.visible: return
	var mat: ShaderMaterial = _quit_veil.material
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(_quit_box, "modulate:a", 0.0, 0.2)
	tw.tween_method(func(v): mat.set_shader_parameter("spread", v), 1.0, 0.0, 0.4)
	if _list.visible: tw.tween_property(_list, "modulate:a", 1.0, 0.4).set_delay(0.1)
	tw.chain().tween_callback(func():
		if _waiting_key: _press_t = 0.0             # Press Any Key のぽやぽやに戻る
		_quit_layer.visible = false
		if is_instance_valid(_quit_return_focus) and _quit_return_focus.is_visible_in_tree(): _quit_return_focus.grab_focus())

## タイトルの曲。Loading の環境音は曲と重なるとにごるので、別の音の道に移して小さくする(画面の脈は環境音の位置に合わせているので、止めない)
func _start_bgm() -> void:
	Bgm.play(self, "title", 2.4)
	if _amb == null: return
	var bus := AudioServer.get_bus_index("Ambience")
	if bus < 0:
		bus = AudioServer.bus_count; AudioServer.add_bus(bus); AudioServer.set_bus_name(bus, "Ambience")
	for c in _amb.get_children():
		if c is AudioStreamPlayer: c.bus = "Ambience"
	create_tween().tween_method(func(v): AudioServer.set_bus_volume_db(bus, v), AudioServer.get_bus_volume_db(bus), -80.0, 2.4)

## 「あそぶ」:部屋の画面へ。背景(3D の世界・題字)と曲は止めない(部屋の画面はタイトルの延長・作者 2026-12-14)
func press_play() -> void:
	if _starting: return
	_starting = true
	SaveGame.start_mode = "new"
	Sfx.play(self, "ui_tap")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_list, "modulate:a", 0.0, 0.25)
	if _dim: tw.tween_property(_dim, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(func(): get_tree().change_scene_to_file("res://main.tscn"))

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		if _quit_layer.visible: _close_quit()
		elif _settings and _settings.is_open(): _settings.toggle()
		elif not OS.has_feature("web"): _ask_quit()
		get_viewport().set_input_as_handled()

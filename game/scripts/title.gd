extends Control
## タイトル画面。起動したとき(ロゴ・Loading のあと)と、メニューの「タイトルに戻る」で来る。
## 背景が暗くなる → 題名が波紋とともに浮かぶ → Press Any Key → 大きなボタン 4 つ → 部屋の画面(タイトルの延長)。
## 作者の決定(2026-12-14「押しやすいボタン形式に・無駄な選択肢は省く」・2026-12-15「ルーム作成、ルームに参加、設定、終了」):
##   右下(右の親指)に「部屋に入る」「部屋を作る」(ランタンの色・いちばん下)、左下(左の親指)に「設定」「終了」(BattleTheme.TITLE_BTN_PT)。
##   題字は上(TITLE_NAME_Y)。「終了」はアプリ版は終わる確認(丸い幕)、ブラウザ版は小さく「タブを閉じて終わります」と出すだけ。
##   招待のリンク(?room=1234)で開いたとき:ボタンを出さず、Press Any Key の下に「タップで部屋に入る」→ タップでそのまま部屋に入る。
##   部屋に入れなかったとき(部屋が無い・満員・古い)は Handoff.title_notice の知らせと、ふつうのボタン。パソコンは矢印と Enter でも押せる。
##   部屋の画面は別の画面にせず、この背景(3D の世界・題字・曲)を止めずに上に出す(main.gd・room_screen.gd)。
##   部屋から「もどる」で来たとき(Handoff.title_skip_intro)は、題名の出る動きを飛ばしてすぐボタンを出す。
## 題名・字は boot/opening_config.gd(GAME_TITLE・TEXT)。ボタンの色と大きさは BattleTheme から。動きの秒数はこのファイルの中(変えない)。

const Cfg := preload("res://boot/opening_config.gd")
const T := preload("res://scripts/ui/battle_theme.gd")
const NetClient := preload("res://net/net_client.gd")
const NetData := preload("res://net/net_data.gd")

const Handoff := preload("res://scripts/handoff.gd")    # main.gd から来た知らせ・題名を飛ばすか/部屋の画面へ渡す物
## 招待のリンクはもう使った(タイトルに戻ってきたとき また入らない)
static var _invite_used := false

var _list: VBoxContainer     # 右下の大きなボタン(部屋に入る・部屋を作る)
var _list_l: VBoxContainer   # 左下(設定・終了)
var _play: Button            # 部屋を作る(はじめに選ばれている)
var _join: Button
var _quit_b: Button
var _note: Label             # 知らせ(ブラウザ版の終了・部屋に入れなかった)
var _sub: Label              # 招待のリンクで来たとき「タップで部屋 n に入る」
var _build: Label            # 版の印(下のまん中)
var invite := ""             # 招待のリンクのあいことば(無ければ "")
var _settings: SettingsPanel   # はじめて開くときに作る(部品が多く、タイトルの始まりで作ると一瞬止まる)
var _amb: Node             # Loading から続く背景と環境音(入口の boot/ambience.gd。無いこともある)
var _starting := false

var _dim: Control             # 字のうしろの うすい暗さ(濃さは modulate.a。背景の仕上げ set_title_dim があれば そこへ渡し、自分では描かない)
var _dim_last := -1.0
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
	ScreenShape.ensure(get_tree())     # 縦持ちなら基準を 720 × 1280 に
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Keys.ensure()
	Updater.mark_boot_ok()   # 本体が動くところまで来た(新しい版は大丈夫)
	WebBusy.show(false)      # ページを開いたときからの「通信中…」を消す
	Gfx.apply_light(get_tree())   # 画質はゲームに入るとき(main.gd)に当てる。ここで当てると切りかわりで一瞬止まる
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# 背景:Loading 画面から続く背景と環境音があれば、そのまま使う(2026-12-03 作者「タイトル画面までずっと背景と音が続いていてほしい」)。
	# 無いとき(自動の試し・エディタから直接)は、前の暗い下地。入口の部品なので、名前で探して call する。
	_amb = get_node_or_null("/root/BootAmbience")
	_start_bgm()
	if _amb and _amb.has_method("fade_in"):
		_amb.call("fade_in", 0.8)
		# 動く絵の上でも字とボタンが読めるように、字のあるまん中だけ少し暗くする
		# 前は画面全体に同じ暗さ(C_TITLE_DIM)。四隅が暗すぎた(作者 2026-12-04)ので、まん中が濃く外へうすくなる形に
		# 背景の仕上げ(ドットの大きさで描く)の中でかけられるなら そちらで(画面の大きさの幕を 1 枚へらす:作者 2026-12-15「タイトルがラグい」)
		var dim: Control = Control.new() if _amb.has_method("set_title_dim") else ColorRect.new()
		var dm := ShaderMaterial.new(); dm.shader = load("res://shaders/quit_veil.gdshader")
		dm.set_shader_parameter("strength", UiTheme.C_TITLE_DIM.a * 1.25)
		dm.set_shader_parameter("size", 0.62)
		dm.set_shader_parameter("aspect", get_viewport_rect().size.aspect())
		if dim is ColorRect: dim.material = dm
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
	col.custom_minimum_size = Vector2(360, 0)
	add_child(col)     # 置き場所は _layout(題字のまん中が TITLE_NAME_Y)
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
		# 見えない字に 浮かび上がりの仕上げ(うしろの画面を毎フレーム写す・重い)をかけない。場所だけ残す
		_name_box.material = null; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var sub := UiTheme.label("", UiTheme.FS_SMALL, UiTheme.C_TEXT_SUB)     # 題名の下の小さな字の場所(いまは使わない。並びと動きをそろえるために残す)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	sub.visible = false
	if not _invite_used: invite = NetClient.invite_code()
	var gap := Control.new(); gap.custom_minimum_size.y = 36; col.add_child(gap)
	# Press Any Key(小さく・少しうすい白・ぽやぽや)。押すとメニューが出る(作者 2026-12-03)
	_press = UiTheme.label(Cfg.PRESS_ANY_KEY, UiTheme.FS_BODY, Cfg.C_PRESS)
	_press.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press.visible = false   # 背景が無いとき(自動の試し)は出さない。あるときは _intro で並びに入れて、見えないままにしておく
	col.add_child(_press)
	_sub = T.label("", T.FS_BODY_PT, T.C_TEXT)        # 招待のリンク:「画面をタップすると 部屋 n に入る」
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.visible = invite != ""
	if invite != "": _sub.text = tr("画面をタップすると、部屋 %s に入る") % invite
	col.add_child(_sub)
	# 右下(右の親指):上に「部屋に入る」、いちばん下(親指のいちばん近く)に「部屋を作る」/左下(左の親指):「設定」「終了」
	_list = VBoxContainer.new(); _list.add_theme_constant_override("separation", int(T.px(T.ROOM_BTN_GAP_PT)))
	add_child(_list)
	_join = T.keyable(T.button(Cfg.ja("join"), T.TITLE_BTN_PT)); _join.pressed.connect(press_join)
	_play = T.keyable(T.button(Cfg.ja("create"), T.TITLE_BTN_PT, true)); _play.pressed.connect(press_play)
	T.add_caption(_join, Cfg.en("join")); T.add_caption(_play, Cfg.en("create"), true)    # 日本語の上に小さな英字(作者 2026-12-17)
	_list.add_child(_join); _list.add_child(_play)
	_list_l = VBoxContainer.new(); _list_l.add_theme_constant_override("separation", int(T.px(T.ROOM_BTN_GAP_PT)))
	add_child(_list_l)
	var set_b := T.keyable(T.button(Cfg.ja("settings"), T.TITLE_BTN_PT)); set_b.pressed.connect(_open_settings)
	_quit_b = T.keyable(T.button(Cfg.ja("quit"), T.TITLE_BTN_PT)); _quit_b.pressed.connect(press_quit)
	T.add_caption(set_b, Cfg.en("settings")); T.add_caption(_quit_b, Cfg.en("quit"))
	_list_l.add_child(set_b); _list_l.add_child(_quit_b)
	# キー:左右の 2 つのかたまりを矢印で行き来できるように
	_play.focus_neighbor_left = _play.get_path_to(_quit_b); _join.focus_neighbor_left = _join.get_path_to(set_b)
	_quit_b.focus_neighbor_right = _quit_b.get_path_to(_play); set_b.focus_neighbor_right = set_b.get_path_to(_join)
	_build = T.label(tr("版 %s") % NetData.BUILD, T.FS_SMALL_PT, T.C_TEXT_SUB)    # 版の印(古いページ・キャッシュを見分ける)
	_build.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_build)
	_note = T.label(Handoff.title_notice, T.FS_BODY_PT, T.C_TEXT_BAD)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)
	Handoff.title_notice = ""
	get_viewport().size_changed.connect(_layout)
	_layout()
	# 言葉の切りかえは設定の中だけ(作者 2026-12-04「右下の EN JA は消していい。Settings の中だけで」)
	_build_quit()
	if _amb and not Handoff.title_skip_intro: _intro(sub)
	elif invite != "": _wait_tap_now()
	else: _show_now()
	Handoff.title_skip_intro = false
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
	for c in [sub, _list, _list_l, _sub]: c.modulate.a = 0.0
	_list.visible = false; _list_l.visible = false; _note.visible = false
	_press.visible = true; _press.modulate.a = 0.0     # はじめから並びに入れておく(出たときに題名がカクッと上へ動かないように・作者 2026-12-04)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 1.0, FADE_DIM).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if _amb and _amb.has_method("big_ripple"): _amb.call("big_ripple", _name_uv())).set_delay(0.7)
	tw.tween_method(func(v): _name_mat.set_shader_parameter("prog", v), 0.0, 1.0, 4.2).set_delay(0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(sub, "modulate:a", 1.0, 1.6).set_delay(2.8)
	tw.tween_property(_sub, "modulate:a", 1.0, 1.6).set_delay(3.2)
	tw.chain().tween_callback(func():
		_press_t = 0.0; _waiting_key = true; print("[title] ready"))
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
			if _auto_join(): press_join(); continue                 # 入る側の試し(--auto=join)は「部屋に入る」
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
	if _dim and not (_dim is ColorRect) and _dim.modulate.a != _dim_last:     # うすい暗さを背景の仕上げへ
		_dim_last = _dim.modulate.a; _amb.call("set_title_dim", _dim_last)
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
	if invite != "":     # 招待のリンク:ボタンを出さず、そのまま部屋へ(この押した手で音も始まる)
		press_link(); return
	var tw := create_tween()
	tw.tween_property(_press, "modulate:a", 0.0, 0.35)
	tw.tween_callback(_show_menu)

## Press Any Key を消してボタンを出す。ボタンは題名の並びの外(右下)なので、題名は動かない
## (Press Any Key は見えないまま並びに残す:消すと題名がカクッと動く・作者 2026-12-04)
func _show_menu() -> void:
	_list.visible = true; _list_l.visible = true; _note.visible = true
	if _play.focus_mode != Control.FOCUS_NONE: _play.grab_focus()
	var tw := create_tween().set_parallel(true)
	for c in [_list, _list_l, _note]: tw.tween_property(c, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)

## 部屋から戻ったとき・背景が無いとき(自動の試し):動きなしで、すぐボタン
func _show_now() -> void:
	if _dim: _dim.modulate.a = 1.0
	for c in [_list, _list_l, _note]: c.visible = true; c.modulate.a = 1.0
	if _play.focus_mode != Control.FOCUS_NONE: _play.grab_focus()

## 背景が無いとき(自動の試し)の招待のリンク:動きなしで「タップで部屋に入る」を出して待つ
func _wait_tap_now() -> void:
	if _dim: _dim.modulate.a = 1.0
	_list.visible = false; _list_l.visible = false
	_press.visible = true; _press.modulate.a = 1.0
	_waiting_key = true

## 題字は上(TITLE_NAME_Y)・ボタンは下の左右の角(安全な場所の内)・知らせは左のかたまりの上
func _layout() -> void:
	var vs := get_viewport_rect().size
	_col.reset_size()
	_col.size = Vector2(maxf(_col.get_combined_minimum_size().x, 360), _col.get_combined_minimum_size().y)
	_col.position = Vector2((vs.x - _col.size.x) * 0.5, vs.y * T.TITLE_NAME_Y - NAME_H * 0.5)
	for l in [_list, _list_l]:
		l.reset_size()
		l.size = l.get_combined_minimum_size()
	_list.position = Vector2(vs.x - T.side_px() - _list.size.x, vs.y - T.bottom_px() - _list.size.y)
	_list_l.position = Vector2(T.side_px(), vs.y - T.bottom_px() - _list_l.size.y)
	var nw := _list.position.x - T.side_px() - T.px(T.ROOM_GAP_PT)
	_note.size = Vector2(nw, T.px(T.FS_BODY_PT * 3.2))
	_note.position = Vector2(T.side_px(), _list_l.position.y - _note.size.y - T.px(T.ROOM_GAP_PT))
	_note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_build.size = Vector2(T.px(120), T.px(T.FS_SMALL_PT * 1.6))
	_build.position = Vector2((vs.x - _build.size.x) * 0.5, vs.y - T.bottom_px() - _build.size.y)
	if _amb and _amb.has_method("title_home"): _amb.call("title_home", Vector2(0.5, T.TITLE_NAME_Y))   # 向きが変わったら 3D の題字も置き直す

## 押せる物の一覧(点検のテストが使う)
func tappables() -> Array:
	var out := []
	if _list.visible: out.append_array(_list.get_children())
	if _list_l.visible: out.append_array(_list_l.get_children())
	return out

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
	tw.tween_property(_list_l, "modulate:a", 0.0, 0.3)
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
	if _list_l.visible: tw.tween_property(_list_l, "modulate:a", 1.0, 0.4).set_delay(0.1)
	tw.chain().tween_callback(func():
		if _waiting_key: _press_t = 0.0             # Press Any Key のぽやぽやに戻る
		_quit_layer.visible = false
		if is_instance_valid(_quit_return_focus) and _quit_return_focus.is_visible_in_tree(): _quit_return_focus.grab_focus())

## タイトルの曲(Loading の環境音は AMBIENCE_DB で無音。前は音の道(バス)を足して下げていたが、無音になったので要らない)
func _start_bgm() -> void:
	Bgm.play(self, "title", 2.4)

## 「部屋を作る」「部屋に入る」・招待のリンク:部屋の画面へ。背景(3D の世界・題字)と曲は止めない(部屋の画面はタイトルの延長)
func press_play() -> void: _go_room("create")
func press_join() -> void: _go_room("join")
func press_link() -> void:
	_invite_used = true
	Handoff.invite_code = invite
	NetClient.forget_invite()
	_go_room("link")

func _go_room(how: String) -> void:
	if _starting: return
	_starting = true
	Handoff.join_how = how
	Sfx.play(self, "ui_tap")
	WebBusy.show(true)       # 次の画面を作って温める間(ボタンが消えてから 部屋が浮かぶまで)、右下で回る。作者 2026-12-16「部屋を作るを押した瞬間もラグい」
	var tw := create_tween().set_parallel(true)
	for c in [_list, _list_l, _note, _sub, _press]: tw.tween_property(c, "modulate:a", 0.0, 0.25)
	if _dim: tw.tween_property(_dim, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(func(): get_tree().change_scene_to_file("res://main.tscn"))

## 「終了」:アプリ版は終わる確認(丸い幕)。ブラウザ版はページを閉じられないので、小さく知らせるだけ(作者 2026-12-15)
func press_quit() -> void:
	if OS.has_feature("web"):
		Sfx.play(self, "ui_tap")
		_note.add_theme_color_override("font_color", T.C_TEXT)
		_note.text = tr("ブラウザ版では、タブを閉じて終わります")
		return
	_ask_quit()

## 試し:--auto=join(入る側)
func _auto_join() -> bool:
	return OS.get_cmdline_user_args().has("--auto=join")

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		if _quit_layer.visible: _close_quit()
		elif _settings and _settings.is_open(): _settings.toggle()
		elif not OS.has_feature("web"): _ask_quit()
		get_viewport().set_input_as_handled()

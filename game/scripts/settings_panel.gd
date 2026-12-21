extends CanvasLayer
class_name SettingsPanel
## メニューの窓(設定)。Esc・右上の「メニュー」・タイトルの「設定」で開く・閉じる。
## 作者の決定(2026-12-14「スマホで選択するなら押しやすいボタン形式に・無駄な選択肢は省く」):
##   タブをやめて 1 枚に、いま本当に要る物だけ。どれも 押しやすい大きなボタンを横に並べて 1 つ選ぶ(スイッチ・つまみ は使わない)。
##   言葉/字の大きさ/BGM/効果音/動きを減らす/予告の模様を濃く/フレームレートを表示(2026-12-16 足した)。値は user://graphics.json(Gfx)に覚える。
##   画質・全画面・垂直同期・キーの割り当て・ターンの時間 は窓から外した(画質は「高」・キーは決まり・ターンの時間は部屋を作るときに選ぶ)。
## 下:「ゲームに戻る」「タイトルに戻る」(「ゲームを終わる」はネイティブの PC 版だけ)。どちらも 1 回確認してから。続きは 2 人のセーブ(scripts/pair_save.gd)が地図などに来るたびに残す。
## タイトル画面から開いたとき(in_game = false)は「閉じる」だけ。色と字は UiTheme(ui_theme.gd)から。

signal title_requested
signal quit_requested
signal closed

const BT := preload("res://scripts/ui/battle_theme.gd")

## 項目:[設定の名前, 見出し, [値…], {値: 字}]。はじめの 4 つは 2 列 × 2 段(左の列が上から 1・2、右の列が 3・4)、
## 残りの「切/入」の 3 つは その下に横 1 列に並ぶ
const ROWS := [
	["lang", "言語", ["ja", "en"], {"ja": "日本語", "en": "English"}],
	["text_size", "字の大きさ", ["small", "mid", "large"], {"small": "小", "mid": "中", "large": "大"}],
	["bgm_volume", "BGM", [0, 50, 100], {0: "なし", 50: "小", 100: "ふつう"}],
	["sfx_volume", "効果音", [0, 50, 100], {0: "なし", 50: "小", 100: "ふつう"}],
	["reduce_motion", "動きを減らす", [false, true], {false: "切", true: "入"}],
	["strong_marks", "予告の模様を濃く", [false, true], {false: "切", true: "入"}],
	["show_fps", "フレームレートを表示", [false, true], {false: "切", true: "入"}],
]
const CHOICE_W := 128          # 選ぶボタン 1 つの幅(px・縦 720 の基準。スマホで約 66 pt)
const COL_GAP := 56            # 2 つの列のあいだ

var in_game := false          # false = タイトル画面から開いた(「タイトルに戻る」「ゲームを終わる」を出さない)
var _root: Control
var _btns := {}               # 設定の名前 → {値: Button}
var _bottom: HBoxContainer
var _confirm: HBoxContainer
var _confirm_text: Label
var _confirm_yes: Button
var _confirm_no: Button
var _confirm_action := ""
var _first: Button
var _panel: PanelContainer
var _flip: Array[BoxContainer] = []   # 縦持ちでは縦に積む箱(2 列・切/入 の列)

func _ready() -> void:
	layer = 10
	Gfx.ensure_loaded()
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new(); dim.color = UiTheme.C_DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var panel := PanelContainer.new(); _panel = panel
	var pb := UiTheme.panel_box()
	pb.set_border_width_all(4); pb.border_color = UiTheme.C_PANEL_BORDER; pb.content_margin_top = 10   # 大きなタロットの札の形(太い枠・上に小さな題)
	pb.content_margin_left = 28; pb.content_margin_right = 28
	var sk := UiSkin.box("ui_panel", "normal", Vector2(pb.content_margin_left, pb.content_margin_bottom))   # HAKO の窓の枠の絵
	if sk != null: sk.content_margin_top = pb.content_margin_top
	panel.add_theme_stylebox_override("panel", sk if sk != null else pb)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)    # 上に寄せる(下の安全な場所 21 pt に下のボタンを入れない)
	panel.offset_top = 12
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", UiTheme.GAP)
	panel.add_child(v)
	var head := UiTheme.label("― メニュー ―" if in_game else "― 設定 ―", UiTheme.FS_HEAD, UiTheme.C_TEXT_ACCENT)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var cols := BoxContainer.new(); cols.add_theme_constant_override("separation", COL_GAP)
	v.add_child(cols); _flip.append(cols)
	for c in 2:
		var col := VBoxContainer.new(); col.add_theme_constant_override("separation", UiTheme.GAP)
		cols.add_child(col)
		for r in 2: col.add_child(_row(ROWS[c * 2 + r]))
	var flags := BoxContainer.new(); flags.add_theme_constant_override("separation", COL_GAP)
	v.add_child(flags); _flip.append(flags)
	for i in range(4, ROWS.size()): flags.add_child(_row(ROWS[i]))
	v.add_child(UiTheme.separator())
	# 下のボタン:左に「戻る」、右に「タイトルに戻る」「ゲームを終わる」(取り消せない物ほど右・赤い枠)
	_bottom = HBoxContainer.new(); _bottom.add_theme_constant_override("separation", UiTheme.GAP)
	v.add_child(_bottom)
	var back := UiTheme.button("ゲームに戻る" if in_game else "閉じる")
	back.custom_minimum_size = Vector2(240, UiTheme.TAP_H)
	back.pressed.connect(toggle)
	_bottom.add_child(back)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom.add_child(sp)
	if in_game:
		var to_title := UiTheme.button("タイトルに戻る")
		to_title.custom_minimum_size = Vector2(220, UiTheme.TAP_H)
		to_title.pressed.connect(_ask.bind("title"))
		_bottom.add_child(to_title)
		if not OS.has_feature("web") and not OS.has_feature("mobile"):    # ブラウザのタブ・スマホのアプリはゲームから閉じない
			var quit := UiTheme.button("ゲームを終わる", true)
			quit.custom_minimum_size = Vector2(220, UiTheme.TAP_H)
			quit.pressed.connect(_ask.bind("quit"))
			_bottom.add_child(quit)
	# 確認(下のボタンと入れかわる)
	_confirm = HBoxContainer.new(); _confirm.add_theme_constant_override("separation", UiTheme.GAP)
	_confirm_text = UiTheme.label("", UiTheme.FS_BODY)
	_confirm_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm.add_child(_confirm_text)
	_confirm_yes = UiTheme.button("はい"); _confirm_yes.custom_minimum_size = Vector2(150, UiTheme.TAP_H)   # どちらも戻れない操作ではないので赤くしない
	_confirm_yes.pressed.connect(_confirm_ok)
	_confirm.add_child(_confirm_yes)
	_confirm_no = UiTheme.button("いいえ"); _confirm_no.custom_minimum_size = Vector2(150, UiTheme.TAP_H)
	_confirm_no.pressed.connect(_confirm_cancel)
	_confirm.add_child(_confirm_no)
	_confirm.visible = false
	v.add_child(_confirm)
	_root.visible = false

## 1 つの項目:上に見出し、下に選ぶボタンを横に並べる
func _row(def: Array) -> VBoxContainer:
	var key: String = def[0]
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 4)
	box.add_child(UiTheme.label(def[1], UiTheme.FS_CONTROL, UiTheme.C_TEXT_SUB))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", UiTheme.GAP)
	box.add_child(row)
	var group := ButtonGroup.new()
	_btns[key] = {}
	for val in def[2]:
		var b := UiTheme.choice(str(def[3][val]))
		if key == "lang": b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # 言語の名前は訳さない
		b.custom_minimum_size = Vector2(CHOICE_W, UiTheme.TAP_H)
		# 選ばれている物は ランタンの色の地と縁(部屋の「20 秒」と同じ。うすい枠だけでは どれが選ばれているか分かりにくい)
		for st in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(st, BT.box(BT.C_BTN_SEL, BT.C_BTN_SEL_BORDER, 3))
		b.add_theme_color_override("font_pressed_color", BT.C_TEXT_HI)
		if Device.touch(): b.focus_mode = Control.FOCUS_NONE
		b.button_group = group
		b.pressed.connect(_pick.bind(key, val))
		row.add_child(b)
		_btns[key][val] = b
		if _first == null: _first = b
	return box

func _pick(key: String, val) -> void:
	Gfx.set_value(key, val, get_tree())
	if key == "sfx_volume": Sfx.play(self, "ui_tap")     # 押すと その大きさで鳴る
	_refresh()

## いまの値のボタンを「選ばれた」に。前の版の値(25・75 %)は近い物に
func _refresh() -> void:
	for key in _btns.keys():
		var now = Gfx.settings.get(key)
		var best = null
		for val in _btns[key].keys():
			if typeof(now) in [TYPE_INT, TYPE_FLOAT] and typeof(val) == TYPE_INT:
				if best == null or absf(float(now) - val) < absf(float(now) - best): best = val
			elif val == now: best = val
		for val in _btns[key].keys(): _btns[key][val].set_pressed_no_signal(val == best)

## 選ぶボタン(点検のテストが使う)
func choice_buttons(key: String) -> Dictionary:
	return _btns.get(key, {})

## 窓の形に合わせる:縦持ちは 2 列と 切/入 の列を縦に積み、上の切り欠きをよける
func _fit_shape() -> void:
	var port := BT.is_portrait()
	for b in _flip:
		b.vertical = port
		b.add_theme_constant_override("separation", UiTheme.GAP if port else COL_GAP)
	_panel.offset_top = BT.top_px() if port else 12.0
	_panel.offset_bottom = _panel.offset_top
	_panel.reset_size()

## ---- 確認 ----
func _ask(action: String) -> void:
	_confirm_action = action
	_confirm_text.text = "タイトルに戻りますか?\n(続きは自動で残る。戦いの途中なら その戦いの前から)" if action == "title" else "ゲームを終わりますか?\n(続きは自動で残る。戦いの途中なら その戦いの前から)"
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

func is_open() -> bool:
	return _root.visible

func toggle() -> void:
	if not _root.visible:
		_fit_shape()
		_refresh()
		_confirm_cancel()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE      # 念のため(カーソルはどの画面でも出している)
		_root.visible = true
		if _first and Device.pc(): _first.grab_focus()      # パソコン:矢印と Enter でも選べる
	else:
		_confirm_cancel()
		_root.visible = false
		closed.emit()

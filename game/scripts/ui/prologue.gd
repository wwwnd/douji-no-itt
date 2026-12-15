extends Control
class_name Prologue
## はじめの話(作者の決定 2026-12-14・目標を「奪われた思い出を取り返す」に 2026-12-15):1 章の地図に入る前、黒地に会話(1 枚目)と役の紙(2 枚目・1 行ずつ字が浮かぶ)。2 人それぞれの画面で出す(通信なし)。
## タップ・クリック・Enter/Space で次の行(浮かんでいる途中なら すぐ出しきる)/最後の行のあとでゲームへ。右下に小さく「とばす」。
## 地図は 2 人が同じマスを押すまで進まないので、読み終えた人は地図で相棒を待つ(サーバーとのやりとりは要らない)。
## 見たら StoryBook に覚え、次の回からは出さない。動きを減らす設定では字はすぐ出す。数字と色は battle_theme.gd(T)の PROLOGUE_*。
## 2 枚目は自分の人形の役(席ごと。作者 2026-12-15「ランタとツムギの役割を一番初めに教えてほしい」)。話の「とばす」は役の紙へ進む。

signal finished(skipped: bool)

const T := preload("res://scripts/ui/battle_theme.gd")
const KD := preload("res://rules/data/keepsake_data.gd")
const KEY := "prologue"
const KEY_ROLES := "roles"     # 2 枚目:役(見える物の分け方は docs/設計図/ルール.md)
const LINES := KD.PROLOGUE   # 1 枚目:会話([話す人, 文]。会話の窓 TalkBox で 1 字ずつ・しゃべる音つき。作者 2026-12-15 の会話案)
const ROLES := [   # 席 0 = ランタ・席 1 = ツムギ
	[
		"あなたは ランタ ―― 灯りを持つ子。守りが得意。",
		"ランタにだけ、敵がこれからねらう「光るマス」が見える。",
		"ツムギにだけ、敵の次のダメージと、だれをねらうかが見える。",
		"光るマスの場所を相棒に伝えて、ふたりでよけよう。",
	],
	[
		"あなたは ツムギ ―― 針を持つ子。攻めが得意。",
		"ツムギにだけ、敵の次のダメージと、だれをねらうかが見える。",
		"ランタにだけ、敵がこれからねらう「光るマス」が見える。",
		"だれが強く打たれるかを相棒に伝えて、ふたりで攻めよう。",
	],
]

var shown := 0                 # 出した行の数
var labels: Array[Label] = []
var btn_skip: Button
var lbl_hint: Label
var _tw: Tween
var _done := false
var seat := 0                  # 自分の席(add_child の前に入れる)
var _pages: Array = []         # [[覚える名前, 行の並び], …]
var _page := -1
var talk: TalkBox             # 1 枚目の会話の窓(出ている間だけ)

## 出すかどうか:1 章のはじめの地図(まだどこにも入っていない)で、まだ見ていないとき
static func wanted(run: Dictionary) -> bool:
	return int(run.get("chapter", 0)) == 1 and str(run.get("phase", "")) == "map" and (run.get("visited", []) as Array).is_empty() \
		and int(run.get("at", -1)) == -1 and not (StoryBook.seen(KEY) and StoryBook.seen(KEY_ROLES))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = T.C_PROLOGUE_BG; bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	lbl_hint = T.label(tr("クリック・Enter で次へ") if Device.pc() else tr("タップで次へ"), T.FS_SMALL_PT, T.C_TEXT_SUB)
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(lbl_hint)
	btn_skip = T.keyable(T.button("とばす", T.PROLOGUE_SKIP_PT))
	btn_skip.pressed.connect(skip)
	add_child(btn_skip)
	get_viewport().size_changed.connect(_layout)
	if not StoryBook.seen(KEY): _pages.append([KEY, LINES])
	if not StoryBook.seen(KEY_ROLES): _pages.append([KEY_ROLES, ROLES[clampi(seat, 0, 1)]])
	if _pages.is_empty(): _pages.append([KEY, LINES])
	_open_page(0)

## 1 枚の紙を出す(前の紙の字は消す)
func _open_page(i: int) -> void:
	if _tw: _tw.kill()
	for l in labels: l.queue_free()
	labels.clear(); shown = 0; _page = i
	if talk: talk.queue_free(); talk = null
	var is_talk: bool = _pages[i][0] == KEY
	btn_skip.visible = not is_talk; lbl_hint.visible = not is_talk    # 会話の窓は自分の「とばす」を持つ
	if is_talk:
		talk = TalkBox.new(); talk.lines = _pages[i][1]; talk.dim = false
		talk.finished.connect(func(skipped: bool): _end_page(skipped))
		add_child(talk)
		return
	for t in _pages[i][1]:
		var l := T.label(tr(t), T.PROLOGUE_FS_PT, T.C_TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.modulate.a = 0.0
		add_child(l); labels.append(l)
	_layout()
	next()

## 今の紙を終える:覚えて、次の紙か終わり
func _end_page(skipped: bool) -> void:
	StoryBook.mark(str(_pages[_page][0]))
	if _page + 1 < _pages.size(): _open_page(_page + 1)
	else: _finish(skipped)

func _layout() -> void:
	var W := size.x if size.x > 0 else get_viewport_rect().size.x
	var H := size.y if size.y > 0 else get_viewport_rect().size.y
	var side := T.side_px()
	var w := W - side * 2.0
	var gap := T.px(T.PROLOGUE_LINE_GAP_PT)
	var hs: Array[float] = []
	var total := 0.0
	for l in labels:
		l.size = Vector2(w, 0); l.custom_minimum_size.x = w
		var h := l.get_combined_minimum_size().y
		hs.append(h); total += h
	total += gap * (labels.size() - 1)
	var y := (H - total) * 0.45
	for i in labels.size():
		labels[i].position = Vector2(side, y); labels[i].size = Vector2(w, hs[i])
		labels[i].set_meta("y", y)
		y += hs[i] + gap
	var bs := btn_skip.get_combined_minimum_size()
	btn_skip.size = bs
	btn_skip.position = Vector2(W - side - bs.x, H - T.bottom_px() - bs.y)
	lbl_hint.size = Vector2(w, 0)
	lbl_hint.position = Vector2(side, btn_skip.position.y + (bs.y - lbl_hint.get_combined_minimum_size().y) * 0.5)

func _calm() -> bool:
	return bool(Gfx.settings.get("reduce_motion", false))

## 次の行へ(浮かんでいる途中なら出しきる)。最後の行のあとは終わり
func next() -> void:
	if _done: return
	if talk: talk.next(); return
	if _tw and _tw.is_running():
		_tw.kill(); _settle(shown - 1); return
	if shown >= labels.size():
		_end_page(false); return
	if shown > 0: labels[shown - 1].add_theme_color_override("font_color", T.C_TEXT_SUB)   # 前の行は少し沈める(字の差は黒地で 4.5:1 以上)
	var l := labels[shown]
	shown += 1
	if _calm(): _settle(shown - 1); return
	l.position.y = float(l.get_meta("y")) + T.px(T.PROLOGUE_RISE_PT)
	_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tw.tween_property(l, "modulate:a", 1.0, T.PROLOGUE_FADE_SEC)
	_tw.tween_property(l, "position:y", float(l.get_meta("y")), T.PROLOGUE_FADE_SEC)

func _settle(i: int) -> void:
	labels[i].modulate.a = 1.0
	labels[i].position.y = float(labels[i].get_meta("y"))

func skip() -> void:
	if _done: return
	_end_page(true)

func _finish(skipped: bool) -> void:
	if _done: return
	_done = true
	finished.emit(skipped)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:   # タッチは指からマウスに写る(project の既定)
		next(); accept_event()

func _input(e: InputEvent) -> void:
	if not visible or _done: return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		next(); get_viewport().set_input_as_handled()

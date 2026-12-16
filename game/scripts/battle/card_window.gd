extends Control
## 戦いの画面の「札の説明」の窓(大きな札)。はじめて手札に出た札は順に出す(見たら次からは出ない:scripts/ui/card_book.gd)。
## 手札の札の長押し(右クリック)でも、いつでも同じ窓で見られる。窓は自分の部品を自分で持ち、開く・閉じるを changed で知らせる。
## 置き方は戦いの画面の置き方(battle_layout.gd)が place で決める。

signal changed               # 開いた・閉じた(戦いの画面は描き直す)
signal new_card(name: String)  # はじめての札の窓を出した(戦いの画面が記録に書く)

const T := preload("res://scripts/ui/battle_theme.gd")
const Data := preload("res://rules/data/battle_data.gd")
const Widgets := preload("res://scripts/battle/battle_widgets.gd")
const TarotCard := Widgets.TarotCard

var card: TarotCard
var face: Button       # 窓の左にそえる札の顔(手札と同じ形)
var btn_ok: Button
var shown: Array = []  # 出した「あたらしい札」の窓(札の名前。自動の試しが見る)
var _queue: Array = []

func _init() -> void:
	visible = false
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	card = TarotCard.make(self, "― あたらしい札 ―", "")
	add_child(card)
	face = Widgets.card_face(T.NEW_FACE_K)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE; face.custom_minimum_size = Vector2.ZERO
	add_child(face)
	btn_ok = T.button("わかった", T.WINDOW_BTN_PT, true)
	btn_ok.pressed.connect(press_ok)
	add_child(btn_ok)

## 置く:card_rect = 大きな札の所・gap = すきま・ok_rect = 「わかった」の所
func place(screen: Vector2, card_rect: Rect2, gap: float, ok_rect: Rect2) -> void:
	position = Vector2.ZERO; size = screen
	card.size = card_rect.size; card.position = card_rect.position; card.pivot_offset = card.size * 0.5
	var fs := Vector2(T.px(T.CARD_PT.x), T.px(T.CARD_PT.y)) * minf(T.NEW_FACE_K, card_rect.size.y / T.px(T.CARD_PT.y))
	face.size = fs; face.position = Vector2(card.position.x - gap - fs.x, card.position.y)
	if T.is_portrait():   # 縦持ち:札の顔は 大きな札の上のまん中(左には場所がない)
		fs = Vector2(T.px(T.CARD_PT.x), T.px(T.CARD_PT.y)) * minf(T.NEW_FACE_K, (card_rect.size.y * 0.4) / T.px(T.CARD_PT.y))
		face.size = fs; face.position = Vector2(card_rect.get_center().x - fs.x * 0.5, card_rect.position.y)
		card.position.y = card_rect.position.y + fs.y + gap; card.size.y = card_rect.size.y - fs.y - gap
		card.pivot_offset = card.size * 0.5
	btn_ok.size = ok_rect.size; btn_ok.position = ok_rect.position

## 手札に はじめての札があれば、順に窓を出す
func check_hand(hand: Array) -> void:
	for c in hand:
		var cd := Data.card(c)
		if cd.is_empty(): continue
		var base: String = cd["base"]
		if not CardBook.seen(base) and not _queue.has(base) and not (visible and card.get_meta("base", "") == base):
			_queue.append(base)
	if not visible and not _queue.is_empty(): _show_next()

## 札の説明を出す(長押し)。もう窓が出ていれば何もしない
func show_detail(card_id: String) -> void:
	if visible: return
	var cd := Data.card(card_id)
	if cd.is_empty(): return
	_open(cd, "― 札の説明 ―")

func press_ok() -> void:
	if not visible: return
	CardBook.mark(str(card.get_meta("base", "")))
	visible = false
	Sfx.play(self, "ui_tap")
	if not _queue.is_empty(): _show_next()
	else: changed.emit()

func _show_next() -> void:
	var base: String = _queue.pop_front()
	var cd := Data.card(base)
	shown.append(base)
	new_card.emit(cd["name"])
	_open(cd, "― あたらしい札 ―")

func _open(cd: Dictionary, top: String) -> void:
	card.set_meta("base", cd["base"])
	card.top.text = tr(top)
	card.band.text = tr(cd["name"])
	card.body.text = tr("種類:%s") % CardText.kind_name(cd) + "\n" + CardText.long(cd)
	Widgets.set_card_face(face, cd, tr(cd["name"]), CardText.short(cd))
	visible = true
	Sfx.play(self, "page_turn")
	changed.emit()

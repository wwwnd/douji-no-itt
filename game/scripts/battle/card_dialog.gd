extends Control
## 戦いの画面の窓(大きなタロットの札 + 左下と右下のボタン)。勝ち負けの窓と「まって いる」の窓が使う。
## 窓は自分の札・ボタンを持つ。押したときに何をするかは、作った画面が btn_back・btn_go につなぐ。
## 置き方は戦いの画面の置き方(battle_layout.gd)が place で決める。

const T := preload("res://scripts/ui/battle_theme.gd")
const Widgets := preload("res://scripts/battle/battle_widgets.gd")
const TarotCard := Widgets.TarotCard

var card: TarotCard
var btn_back: Button   # 左下(やめる・タイトルへ)
var btn_go: Button     # 右下(次へ・まつ。目立つ色)

func _init(top_text: String, band_text: String, back_text: String, go_text: String) -> void:
	visible = false
	var dim := ColorRect.new(); dim.color = T.C_DIM; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	card = TarotCard.make(self, top_text, band_text)
	add_child(card)
	btn_go = T.button(go_text, T.WINDOW_BTN_PT, true)
	btn_back = T.button(back_text, T.WINDOW_BTN_PT)
	add_child(btn_go); add_child(btn_back)

## 押せる物(左下・右下の順)
func buttons() -> Array:
	return [btn_back, btn_go]

func place(screen: Vector2, card_rect: Rect2, back_rect: Rect2, go_rect: Rect2) -> void:
	position = Vector2.ZERO; size = screen
	card.size = card_rect.size; card.position = card_rect.position; card.pivot_offset = card.size * 0.5
	btn_back.size = back_rect.size; btn_back.position = back_rect.position
	btn_go.size = go_rect.size; btn_go.position = go_rect.position

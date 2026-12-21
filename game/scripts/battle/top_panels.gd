extends RefCounted
## 戦いの画面の上の帯の部品:左上の自分(MePanel)と右上の相棒(MatePanel)。
## どちらも画面いっぱいの透明な板で、中の顔・名前・HP・字を自分で持つ(置く所は画面の座標のまま)。
## 戦いの画面は place で置き、show_* で中身を渡すだけ。盤をよける四角は parts() の物から作る(battle_layout.gd)。

const T := preload("res://scripts/ui/battle_theme.gd")
const Widgets := preload("res://scripts/battle/battle_widgets.gd")

## 左上:自分の顔・名前・HP・力のランタン・守り
class MePanel extends Control:
	var face: Widgets.Face
	var lbl_name: Label
	var hp: Widgets.Bar
	var lbl_hp: Label
	var lanterns: Widgets.Lanterns
	var lbl_energy: Label
	var lbl_block: Label

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		face = Widgets.Face.new(); face.c = T.C_HP_ME; add_child(face)
		lbl_name = T.label("", T.FS_BODY_PT, T.C_TEXT); add_child(lbl_name)
		hp = Widgets.Bar.new(); hp.c = T.C_HP_ME; add_child(hp)
		lbl_hp = T.label("", T.FS_SMALL_PT, T.C_TEXT); add_child(lbl_hp)
		lanterns = Widgets.Lanterns.new(); add_child(lanterns)
		lbl_energy = T.label("", T.FS_SMALL_PT, T.C_TEXT_WARM); add_child(lbl_energy)
		lbl_block = T.label("", T.FS_SMALL_PT, T.C_TEXT_GOOD); add_child(lbl_block)

	## 盤をよける四角を作る物
	func parts() -> Array:
		return [face, lbl_name, hp, lbl_hp, lanterns, lbl_energy, lbl_block]

	func place(screen: Vector2, left: float, top: float) -> void:
		position = Vector2.ZERO; size = screen
		var fs := T.px(T.FACE_PT)
		face.position = Vector2(left, top); face.size = Vector2(fs, fs)
		var x0 := left + fs + T.px(6)
		lbl_name.position = Vector2(x0, top - T.px(3)); lbl_name.size = Vector2(T.px(170), T.fs(T.FS_BODY_PT) * 1.3)
		var hb := Vector2(T.px(T.HP_BAR_PT.x), T.px(T.HP_BAR_PT.y))
		var hy := lbl_name.position.y + lbl_name.size.y
		hp.position = Vector2(x0, hy + T.px(2)); hp.size = hb
		lbl_hp.size = Vector2(T.px(60), T.fs(T.FS_SMALL_PT) * 1.4)
		lbl_hp.position = Vector2(x0 + hb.x + T.px(4), hp.position.y + hb.y * 0.5 - lbl_hp.size.y * 0.5)   # HP の棒の高さにそろえる(下のエネルギーの字にかからない)
		var ly := hp.position.y + hb.y + T.px(6)
		lanterns.position = Vector2(x0, ly); lanterns.size = Vector2(T.px(T.LANTERN_PT) * 3 + T.px(T.ENERGY_GAP_PT) * 2, T.px(T.LANTERN_PT))
		lbl_energy.position = Vector2(lanterns.position.x + lanterns.size.x + T.px(4), ly - T.fs(T.FS_SMALL_PT) * 0.3)
		lbl_energy.size = Vector2(T.px(90), T.fs(T.FS_SMALL_PT) * 1.4)
		lbl_block.position.y = lbl_energy.position.y; lbl_block.size = Vector2(T.px(80), lbl_energy.size.y)
		_place_block()

	## 守りは「エネルギー n/n」の字のすぐ右(字の長さで置く)
	func _place_block() -> void:
		var ew := lbl_energy.get_theme_font("font").get_string_size(lbl_energy.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_energy.get_theme_font_size("font_size")).x
		lbl_block.position.x = lbl_energy.position.x + ew + T.px(8)

	## 中身:名前・HP・エネルギー(ともる数/全部)・守り・決めたか
	func show_me(name_text: String, hp_now: int, hp_max: int, lit: int, total: int, energy_text: String, block_text: String, decided: bool) -> void:
		lbl_name.text = name_text
		hp.k = float(hp_now) / hp_max; hp.queue_redraw()
		lbl_hp.text = "%d/%d" % [hp_now, hp_max]
		lanterns.lit = lit; lanterns.total = total; lanterns.queue_redraw()
		lbl_energy.text = energy_text
		lbl_block.text = block_text
		_place_block()
		face.check = decided; face.queue_redraw()

## 右上(メニューの左):相棒の顔・名前・HP・いまの様子(選んでいる…・決めた)
class MatePanel extends Control:
	var face: Widgets.Face
	var lbl_name: Label
	var hp: Widgets.Bar
	var lbl_hp: Label
	var lbl_state: Label

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		face = Widgets.Face.new(); face.c = T.C_HP_MATE; add_child(face)
		lbl_name = T.label("", T.FS_BODY_PT, T.C_TEXT); lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(lbl_name)
		lbl_name.clip_text = true; lbl_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hp = Widgets.Bar.new(); hp.c = T.C_HP_MATE; add_child(hp)
		lbl_hp = T.label("", T.FS_SMALL_PT, T.C_TEXT); lbl_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(lbl_hp)
		lbl_state = T.label("", T.FS_SMALL_PT, T.C_TEXT_GOOD); lbl_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(lbl_state)

	func parts() -> Array:
		return [face, lbl_name, hp, lbl_hp, lbl_state]

	## right = 顔の右はし(メニューの左のすきまの所)
	func place(screen: Vector2, right: float, top: float) -> void:
		position = Vector2.ZERO; size = screen
		var mf := T.px(T.FACE_MATE_PT)
		face.size = Vector2(mf, mf); face.position = Vector2(right - mf, top)
		var mr := face.position.x - T.px(6)
		lbl_name.size = Vector2(T.px(96), T.fs(T.FS_BODY_PT) * 1.3); lbl_name.position = Vector2(mr - lbl_name.size.x, top - T.px(3))
		var mb := Vector2(T.px(T.HP_BAR_PT.x) * 0.7, T.px(T.HP_BAR_PT.y))
		hp.size = mb; hp.position = Vector2(mr - mb.x, lbl_name.position.y + lbl_name.size.y + T.px(2))
		lbl_hp.size = Vector2(T.px(40), T.fs(T.FS_SMALL_PT) * 1.4)
		lbl_hp.position = Vector2(hp.position.x - T.px(4) - lbl_hp.size.x, hp.position.y - lbl_hp.size.y * 0.4)
		lbl_state.size = Vector2(T.px(110), T.fs(T.FS_SMALL_PT) * 1.4)
		lbl_state.position = Vector2(mr - lbl_state.size.x, hp.position.y + mb.y + T.px(2))

	func show_mate(name_text: String, hp_now: int, hp_max: int, decided: bool, state_text: String) -> void:
		lbl_name.text = name_text
		hp.k = float(hp_now) / hp_max; hp.queue_redraw()
		lbl_hp.text = str(hp_now)
		face.check = decided; face.queue_redraw()
		lbl_state.text = state_text

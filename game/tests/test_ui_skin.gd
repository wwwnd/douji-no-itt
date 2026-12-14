# HAKO の UI 素材(assets/ui/*.png):全部そろっていること・字と地の色の差・9 分割のふちが絵に収まること
extends RefCounted

## 状態ごとに乗る字の色と、要る差(battle_theme の CONTRAST_PAIRS と同じ決まり)
const TEXT := {"normal": [BattleTheme.C_TEXT, 4.5], "hover": [BattleTheme.C_TEXT_HI, 4.5], "pressed": [BattleTheme.C_TEXT_HI, 4.5],
	"selected": [BattleTheme.C_TEXT_HI, 4.5], "disabled": [BattleTheme.C_TEXT_OFF, 3.0]}

func test_all_states_exist(t) -> void:
	for key in UiSkin.MARGIN:
		for st in UiSkin.STATES:
			t.check(UiSkin.texture(key, st) != null, "UI の素材がない: %s_%s" % [key, st])

## 絵の まん中(字が乗る所)の いちばん明るい点でも、字との差が足りる
func test_text_contrast(t) -> void:
	for key in UiSkin.MARGIN:
		for st in UiSkin.STATES:
			var tex := UiSkin.texture(key, st)
			if tex == null: continue
			var img := tex.get_image()
			var fg: Color = TEXT[st][0]
			if key == "ui_plate_main" and st == "normal": fg = BattleTheme.C_TEXT_HI   # 決定のボタンは明るい字
			var lit := _brightest(img, UiSkin.MARGIN[key])
			var c := BattleTheme.contrast(fg, lit)
			t.check(c >= TEXT[st][1], "字が読みにくい %s_%s:%.2f(ほしい %.1f 以上)" % [key, st, c, TEXT[st][1]])

## 9 分割のふちは、絵の はば・高さの半分より小さい(まん中が残る)
func test_margin_fits(t) -> void:
	for key in UiSkin.MARGIN:
		var tex := UiSkin.texture(key, "normal")
		if tex == null: continue
		var m: int = UiSkin.MARGIN[key]
		t.check(m * 2 < tex.get_width() and m * 2 < tex.get_height(), "ふちが太すぎる: " + key)

func _brightest(img: Image, m: int) -> Color:
	var best := Color.BLACK
	for y in range(m, img.get_height() - m, 2):
		for x in range(m, img.get_width() - m, 2):
			var c := img.get_pixel(x, y)
			if c.get_luminance() > best.get_luminance(): best = c
	return best

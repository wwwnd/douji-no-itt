# 見える情報を 2 人で分けた画面を並べて撮る:同じ場面(同じ種・同じステージ)の「ランタの画面」(左)と「ツムギの画面」(右)。
# 上の段 = ステージ 1(練習・時間なし)、下の段 = ステージ 3(秒あり)。スマホ 844×390 pt の大きさ。
#   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/split_shot.tscn -- --out=/tmp/split
# 一覧 <out>/sheet.png・1 枚ずつ <out>/split_s<ステージ>_<席>.png
extends Node

const LocalNet := preload("res://scripts/battle/local_net.gd")

func _ready() -> void:
	ScreenShape.ensure(get_tree())
	Gfx.no_save = true
	Device.force = "touch"
	Gfx.ensure_loaded(); Gfx.settings.lang = "ja"; I18n.set_lang("ja")
	var out := "/tmp/split"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var shots := []
	for c in BattleScreen.Data.CARDS: CardBook.mark(c)   # はじめての札の窓を出さない(盤を撮る)
	for stage in ["c1_first", "c2_march"]:
		for seat in [0, 1]:
			var net := LocalNet.new(11, seat, stage)
			var b := BattleScreen.new()
			add_child(b)
			b.start(net, seat, net.start_msg())
			for i in 90: await get_tree().process_frame     # 盤の入りが終わるまで
			b._handle({"t": "preview", "seat": 1 - seat, "n": 1})   # 相棒が選んでいる(札は見えない)
			for i in 10: await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			var path := "%s/split_%s_%d.png" % [out, stage, seat]
			img.save_png(path)
			shots.append(img)
			print("撮った ", path)
			b.queue_free()
			for i in 3: await get_tree().process_frame
	var w: int = shots[0].get_width() / 2
	var h: int = shots[0].get_height() / 2
	var sheet := Image.create(w * 2 + 8, h * 2 + 8, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.08, 0.07, 0.09))
	for i in shots.size():
		var im: Image = shots[i]
		im.convert(Image.FORMAT_RGBA8)
		im.resize(w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((i % 2) * (w + 8), (i / 2) * (h + 8)))
	sheet.save_png(out + "/sheet.png")
	print("一覧 %s/sheet.png(左 = ランタ・右 = ツムギ/上 = ステージ 1・下 = ステージ 3)" % out)
	get_tree().quit(0)

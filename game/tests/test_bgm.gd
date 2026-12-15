# BGM:6 曲が全部あって読めること・くり返す曲としない曲・設定に連動すること
extends RefCounted

func test_all_songs_load(t) -> void:
	for n in Bgm.LOOP_FROM:
		t.check(FileAccess.get_file_as_string(Bgm.DIR + n + ".ogg.import").contains('importer="keep"'), "OGG をそのまま持つ(ブラウザ版は Web Audio に渡す): " + n)
		var st := Bgm.stream(n)
		t.check(st != null, "BGM が読めない: " + n)
		if st == null: continue
		var from: float = Bgm.LOOP_FROM[n]
		t.check(st.loop == (from >= 0.0), "くり返しの向きが合っている: " + n)
		if from >= 0.0: t.check(st.get_length() - from >= 30.0, "くり返す所が 30 秒以上ある: %s %.1f 秒" % [n, st.get_length() - from])
		else: t.check(st.get_length() <= 20.0, "勝ち・負けの曲は 20 秒まで: %s %.1f 秒" % [n, st.get_length()])

## 画面のコードが流す名前は、どれも一覧にある
func test_screens_use_known_names(t) -> void:
	var re := RegEx.create_from_string("Bgm\\.play\\([^)]*\"([a-z_]+)\"")
	for p in ["res://scripts/main.gd", "res://scripts/title.gd"]:
		for m in re.search_all(FileAccess.get_file_as_string(p)):
			t.check(Bgm.LOOP_FROM.has(m.get_string(1)), "一覧にない BGM: %s(%s)" % [m.get_string(1), p])

func test_settings_apply(t) -> void:
	var keep := Gfx.settings.duplicate()
	Gfx.settings.bgm_volume = 50; Gfx.settings.sfx_mute = false; Gfx.apply_sound()
	t.check(absf(Bgm.user - 0.5) < 0.01 and Bgm.audible(), "BGM 50 % が当たる")
	Gfx.settings.sfx_mute = true; Gfx.apply_sound()
	t.check(not Bgm.audible(), "「音を消す」は BGM も消す")
	Gfx.settings.sfx_mute = false; Gfx.settings.bgm_volume = 0; Gfx.apply_sound()
	t.check(not Bgm.audible(), "BGM「なし」で消える")
	Gfx.settings = keep; Gfx.apply_sound()

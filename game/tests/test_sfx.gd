# 効果音:一覧の音が全部あって読めること・長すぎないこと
extends RefCounted

func test_all_sounds_load(t) -> void:
	for n in Sfx.NAMES:
		var st := Sfx.stream(n)
		t.check(st != null, "効果音が読めない: " + n)
		if st: t.check(st.get_length() <= 3.5, "効果音が長すぎる(3.5 秒まで): %s %.2f 秒" % [n, st.get_length()])

func test_small_by_default(t) -> void:
	t.check(Sfx.VOLUME_DB <= 0.0, "全体の大きさは 0 dB 以下(小さめ)")

## 画面のコードが鳴らす名前は、どれも一覧にある(打ちまちがいで黙って鳴らない、をふせぐ)
func test_screens_use_known_names(t) -> void:
	var re := RegEx.create_from_string("Sfx\\.play\\([^,]+,\\s*\"([a-z_]+)\"")
	var used := 0
	for p in ["res://scripts/battle/battle_screen.gd", "res://scripts/battle/battle_hud.gd", "res://scripts/battle/battle_events.gd", "res://scripts/battle/battle_end.gd", "res://scripts/battle/battle_layout.gd", "res://scripts/room_screen.gd", "res://scripts/settings_panel.gd"]:
		for m in re.search_all(FileAccess.get_file_as_string(p)):
			used += 1
			t.check(m.get_string(1) in Sfx.NAMES, "一覧にない効果音: %s(%s)" % [m.get_string(1), p])
	t.check(used >= 20, "戦い・部屋・設定で効果音を鳴らしている(%d か所)" % used)

## 設定の大きさ・消すが Sfx に当たる
func test_settings_apply(t) -> void:
	var keep := Gfx.settings.duplicate()
	Gfx.settings.sfx_volume = 50; Gfx.settings.sfx_mute = true
	Gfx.apply_sound()
	t.check(Sfx.muted and absf(Sfx.user_db - linear_to_db(0.5)) < 0.01, "音量 50 %%・消す が Sfx に当たる(%.1f dB)" % Sfx.user_db)
	Gfx.settings = keep; Gfx.apply_sound()
	t.check(not Sfx.muted, "もとにもどる")

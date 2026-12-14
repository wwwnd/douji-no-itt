# 効果音:一覧の音が全部あって読めること・長すぎないこと
extends RefCounted

func test_all_sounds_load(t) -> void:
	for n in Sfx.NAMES:
		var st := Sfx.stream(n)
		t.check(st != null, "効果音が読めない: " + n)
		if st: t.check(st.get_length() <= 3.5, "効果音が長すぎる(3.5 秒まで): %s %.2f 秒" % [n, st.get_length()])

func test_small_by_default(t) -> void:
	t.check(Sfx.VOLUME_DB <= 0.0, "全体の大きさは 0 dB 以下(小さめ)")

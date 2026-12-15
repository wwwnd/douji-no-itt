# 人形の見た目 4 種:全部の GLB があること・外れた数は 0 番になること
extends RefCounted
const BoardConfig := preload("res://scripts/battle/board_config.gd")

func test_all_looks_exist(t) -> void:
	for doll in BoardConfig.DOLL_LOOKS:
		t.check(BoardConfig.DOLL_LOOKS[doll].size() == 4, "見た目が 4 種でない: %s" % doll)
		for k in BoardConfig.DOLL_LOOKS[doll]:
			t.check(ResourceLoader.exists("res://assets/3d/%s.glb" % k), "見た目の GLB がない: %s" % k)

func test_look_fallback(t) -> void:
	t.check(BoardConfig.doll_key("hariko", 2) == "hariko_c", "針子の 2 番が hariko_c でない")
	t.check(BoardConfig.doll_key("tomoshi", 9) == "tomoshi_mori_a", "外れた数が 0 番にならない")
	t.check(BoardConfig.doll_key("tomoshi", -1) == "tomoshi_mori_a", "負の数が 0 番にならない")

# user:// に残す物(設定・見た札・セーブ)の版と移しかえ:古い形・壊れた形を読んでも落ちず、今の形になる
extends RefCounted

const P := "user://_test_save.json"

func _put(txt: String) -> void:
	var f := FileAccess.open(P, FileAccess.WRITE); f.store_string(txt); f.close()

func test_broken_files_read_empty(t) -> void:
	for txt in ["", "{", "[1, 2]", "\"text\"", "null"]:
		_put(txt)
		t.check(SaveFile.read(P, 1).is_empty(), "壊れた形は空で読む: %s" % txt)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))
	t.check(SaveFile.read(P, 1).is_empty(), "無いファイルは空")

func test_write_then_read(t) -> void:
	SaveFile.write(P, {"a": 1}, 3)
	var raw = JSON.parse_string(FileAccess.get_file_as_string(P))
	t.check(int(raw.get("version", 0)) == 3, "版の番号を書く")
	var d := SaveFile.read(P, 3)
	t.check(d.get("a") == 1.0 and not d.has("version"), "読んだ値に版は入らない")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))

func test_settings_old_mute_moves(t) -> void:
	_put(JSON.stringify({"lang": "ja", "sfx_mute": true, "sfx_volume": 100}))   # 版のない前の設定
	var d := SaveFile.read(P, Gfx.VERSION, Gfx._migrate)
	t.check(d["sfx_mute"] == false and int(d["sfx_volume"]) == 0 and int(d["bgm_volume"]) == 0, "前の「音を消す」は BGM・効果音の「なし」に移る")
	_put(JSON.stringify({"version": Gfx.VERSION, "sfx_mute": true}))
	t.check(SaveFile.read(P, Gfx.VERSION, Gfx._migrate)["sfx_mute"] == true, "今の版は移しかえない")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))

func test_settings_wrong_kind_ignored(t) -> void:
	t.check(SaveFile.same_kind(30.0, 20) and SaveFile.same_kind("large", "small"), "数どうし・字どうしは使う")
	t.check(not SaveFile.same_kind("big", 20) and not SaveFile.same_kind(1, true) and not SaveFile.same_kind(null, "en"), "種類がちがう値は使わない")

func test_seen_cards_old_shape(t) -> void:
	var d: Dictionary = CardBook._migrate({"nuu": true, "aruku": true}, 0)
	t.check(d.get("seen", {}).has("nuu") and d["seen"].size() == 2, "前の形({札: true})は seen に移る")
	t.check(CardBook._migrate({"seen": {"nuu": true}}, 1)["seen"].has("nuu"), "今の版はそのまま")

func test_newer_version_does_not_crash(t) -> void:
	_put(JSON.stringify({"version": 99, "lang": "ja", "future": [1, 2]}))
	var d := SaveFile.read(P, Gfx.VERSION, Gfx._migrate)
	t.check(d.get("lang") == "ja", "新しい版で書いた物も、知っている項目は読める")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))

func test_seen_story_shape(t) -> void:
	t.check(StoryBook._migrate({"prologue": true}, 0)["seen"].has("prologue"), "版のない形({話: true})は seen に移る")
	t.check(StoryBook._migrate({"seen": {"prologue": true}}, 1)["seen"].has("prologue"), "今の版はそのまま")

func test_prologue_only_at_first_map(t) -> void:
	var Run := preload("res://rules/run.gd")
	StoryBook.forget()
	var run := Run.new_run(5)
	t.check(Prologue.wanted(run), "1 章のはじめの地図で、まだ見ていなければ はじめの話を出す")
	t.check(not Prologue.wanted(Run.new_run(5, 2)), "2 章からは出さない")
	var moved := run.duplicate(true); moved["visited"] = [0]; moved["at"] = 0
	t.check(not Prologue.wanted(moved), "地図を進んだあとは出さない")
	var was := Gfx.no_save
	Gfx.no_save = true
	StoryBook.mark(Prologue.KEY)
	t.check(Prologue.wanted(run), "話を見ても、役の紙をまだ見ていなければ出す")
	StoryBook.mark(Prologue.KEY_ROLES)
	t.check(not Prologue.wanted(run), "見たら次の回からは出さない")
	Gfx.no_save = was
	StoryBook.forget()

func test_doll_look_shapes(t) -> void:
	var d: Dictionary = DollLook._migrate({"tomoshi": 2}, 0)
	t.check(d.get("looks", {}).get("tomoshi") == 2, "版のない形({人形: 数})は looks に移る")
	t.check(DollLook._migrate({"looks": {"hariko": 1}}, 1)["looks"]["hariko"] == 1, "今の版はそのまま")
	DollLook._loaded = true
	DollLook._looks = {"tomoshi": 9, "hariko": "x"}
	t.check(DollLook.of("tomoshi") == 0 and DollLook.of("hariko") == 0 and DollLook.of("none") == 0, "外れた数・ちがう種類・無い人形は 0")
	DollLook._looks = {"hariko": 3.0}
	t.check(DollLook.of("hariko") == 3, "数は int/float どちらでも読む")
	DollLook.forget()

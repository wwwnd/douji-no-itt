# game/ の全部の .gd が読めるか(構文のまちがいが無いか)のテスト。
# 前に opening_config.gd の 1 行のコメントの # が消えて全部が動かなくなったのに、apply_config.py --check は OK を出した(2026-12-14)。
# テストの走らせ役(-s)の中では autoload(Updater)が無く、使う .gd が読めないので、ふつうの起動の形で別のプロセスに読ませる(tests/compile_all.tscn)。
extends RefCounted

func test_all_gd_files_compile(t) -> void:
	var out := []
	var code := OS.execute(OS.get_executable_path(),
		["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tests/compile_all.tscn"], out, true)
	var text := "\n".join(out)
	t.check(text.contains("COMPILE DONE"), "全部の .gd を読む試しが最後まで動いた")
	for line in text.split("\n"):
		if line.begins_with("COMPILE NG "): t.check(false, line.substr(11) + " が読めない(構文のまちがい?)")
	t.same(code, 0, "読めない .gd の数")

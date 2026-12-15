extends RefCounted
class_name SaveFile
## user:// に残す JSON の読み書きを 1 か所に。どれも {"version": n, ...} の形で書く。
## 読むとき:壊れている・形がちがう → 空の {}(落ちない)。版が古い → migrate(d, 古い版) で今の形へ移してから返す。
## 版が新しすぎる(新しい版で書いた物を古い版で読んだ)→ 知っている項目だけ使う(落ちない)。
## 置き場所と版:設定 = Gfx(graphics.json)・見た札 = CardBook(seen_cards.json)・見た話 = StoryBook(seen_story.json)・人形の見た目 = DollLook(doll_look.json)・セーブ = SaveGame(save.json)。
## 形を変えたら:その所の VERSION を 1 上げ、_migrate に「古い版 → 今」を 1 段足し、tests/test_save.gd に古い形を 1 つ足す。

## path を読む。版のない古いファイルは 版 0。返す値には "version" を入れない
static func read(path: String, version: int, migrate := Callable()) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var j := JSON.new()
	var bad := j.parse(f.get_as_text()) != OK; f.close()     # 壊れていても ERROR を出さずに空へ
	var d = null if bad else j.data
	if not (d is Dictionary): return {}
	var v := int(d["version"]) if typeof(d.get("version")) in [TYPE_INT, TYPE_FLOAT] else 0
	d.erase("version")
	if v < version and migrate.is_valid():
		d = migrate.call(d, v)
		if not (d is Dictionary): return {}
	return d

## d を version つきで書く(d そのものは変えない)
static func write(path: String, d: Dictionary, version: int) -> void:
	var o := d.duplicate()
	o["version"] = version
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(o)); f.close()

## 読んだ値 v を、はじめの値 def と同じ種類のときだけ使う(数どうしは int/float をまたいでよい)
static func same_kind(v, def) -> bool:
	var num := [TYPE_INT, TYPE_FLOAT]
	if typeof(v) in num and typeof(def) in num: return true
	return typeof(v) == typeof(def)

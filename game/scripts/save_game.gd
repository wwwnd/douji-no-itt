extends RefCounted
class_name SaveGame
## セーブ。2 つの場面で書く:
##  ・中断セーブ:ゲームを終わるとき(メニューの「ゲームを終わる」・「タイトルに戻る」・窓の×・Alt+F4)に、いまの場所と状態を自動で保存。
##    次に起動したら、そこから続く。
##  ・ゲームの中の区切り(自分のゲームで決める)。
## 中身はただのデータ(user://save.json)。タイトルは「セーブがあるか」「保存した時刻」だけを見る。

const PATH := "user://save.json"
const VERSION := 1

## タイトルから来たときの始め方:"auto" = セーブがあれば続きから(起動したとき)/"continue"/"new" = はじめから
static var start_mode := "auto"
static var disabled := false     # 自動の試し・見本を撮るときは、作者のセーブを読まない・書かない

static func exists() -> bool:
	return FileAccess.file_exists(PATH)

static func read() -> Dictionary:
	if not exists(): return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()); f.close()
	if d is Dictionary and int(d.get("version", 0)) == VERSION: return d
	return {}

static func write(d: Dictionary) -> void:
	if disabled: return
	d["version"] = VERSION
	d["saved_at"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d, "  ")); f.close()

static func erase() -> void:
	if exists(): DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

static func v3(a) -> Vector3:
	if a is Array and a.size() == 3: return Vector3(a[0], a[1], a[2])
	return Vector3.ZERO

static func arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

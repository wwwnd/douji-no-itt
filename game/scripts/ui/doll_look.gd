extends RefCounted
class_name DollLook
## 自分の人形の見た目(部屋の画面で 4 種から選ぶ・0〜3)。user://doll_look.json に人形ごとに覚え、次に部屋を作る・入るときも同じ。
## 作った人はランタ(tomoshi)・入った人はツムギ(hariko)なので、人形ごとに分けて持つ。試し(Gfx.no_save)のときは書かない。
## 形:{"version": 1, "looks": {"tomoshi": 0〜3, "hariko": 0〜3}}(SaveFile)。形を変えたら VERSION を上げ _migrate に 1 段 + tests/test_save.gd。

const PATH := "user://doll_look.json"
const VERSION := 1
const NetData := preload("res://net/net_data.gd")
static var _looks := {}
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	var d := SaveFile.read(PATH, VERSION, _migrate)
	_looks = d["looks"] if d.get("looks") is Dictionary else {}

## 版 0(版のない形)はまだ書いたことがない。来たら {人形: 数} の並びとして読む
static func _migrate(d: Dictionary, from: int) -> Dictionary:
	if from < 1: return {"looks": d}
	return d

## 人形 doll の見た目(覚えていない・外れた数は 0)
static func of(doll: String) -> int:
	_load()
	var v = _looks.get(doll, 0)
	var n := int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0
	return n if n >= 0 and n < NetData.LOOK_COUNT else 0

static func put(doll: String, look: int) -> void:
	_load()
	_looks[doll] = clampi(look, 0, NetData.LOOK_COUNT - 1)
	if Gfx.no_save: return
	SaveFile.write(PATH, {"looks": _looks}, VERSION)

## 試し用:覚えたことをわすれる(ファイルは消さない)
static func forget() -> void:
	_loaded = true
	_looks = {}

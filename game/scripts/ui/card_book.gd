extends RefCounted
class_name CardBook
## 見たことのある札(はじめて手札に出たときだけ説明の窓を出す)。user://seen_cards.json に覚える(scripts/ui/seen_list.gd)。

static var _book = preload("res://scripts/ui/seen_list.gd").new("user://seen_cards.json")

static func seen(base: String) -> bool: return _book.seen(base)
static func mark(base: String) -> void: _book.mark(base)
## 試し用:見たことを全部わすれる(ファイルは消さない)
static func forget() -> void: _book.forget()

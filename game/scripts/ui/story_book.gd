extends RefCounted
class_name StoryBook
## 見た話(はじめの話 "prologue" など)。見たら次の回からは出さない。user://seen_story.json に覚える(scripts/ui/seen_list.gd)。

static var _book = preload("res://scripts/ui/seen_list.gd").new("user://seen_story.json")

static func seen(key: String) -> bool: return _book.seen(key)
static func mark(key: String) -> void: _book.mark(key)
## 試し用:見たことを全部わすれる(ファイルは消さない)
static func forget() -> void: _book.forget()

extends RefCounted
class_name Keys
## 操作の割り当て。このゲームのキーは決まり(docs/設計図/画面とボタン_PC.md)なので、入れるのは「menu」(Esc)だけ。
## 「menu」はタイトルと設定の窓が使う。autoload にしない(docs/auto_update.md)。

## 本体の入口(title.gd・main.gd)が最初に呼ぶ:操作(InputMap)を使う前に割り当てを入れておく
static func ensure() -> void:
	if InputMap.has_action("menu"): InputMap.action_erase_events("menu")
	else: InputMap.add_action("menu", 0.2)
	var e := InputEventKey.new(); e.physical_keycode = KEY_ESCAPE
	InputMap.action_add_event("menu", e)

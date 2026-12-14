# 試しの自動の手が、本物と同じ道(Input)でタッチとキーを送る。戦い・通し・部屋の画面が使う。
# frames = 押す・離すのあとに待つフレームの数
extends RefCounted

## 画面の点 p(画面の座標)にタッチを 1 回(指を置いて離す)。マウスのまねでボタンと盤に届く
static func touch(node: Node, p: Vector2, frames := 2) -> void:
	var wp := node.get_viewport().get_final_transform() * p
	for down in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = 0; e.position = wp; e.pressed = down
		Input.parse_input_event(e)
		for f in frames: await node.get_tree().process_frame

## キーを 1 回(押して離す)
static func key(node: Node, k: Key, frames := 2) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e)
		for f in frames: await node.get_tree().process_frame

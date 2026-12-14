extends RefCounted
class_name BoardFx
## 技の光(エフェクト)を盤に出す。中身は SKILLVFXFORGE(wwwnd/skill-vfx-forge)の Godot 書き出しだけを使う(作者の決まり。ここで光を作らない)。
## 書き出しは game/vfx_forge/(forge の `--export-godot effects/tomoshi <game>` が作る。中の .gd・シェーダーは forge の物なので直さない)。
## 作り直し:skill-vfx-forge で effects/tomoshi/*.json を直し → 書き出し → game/vfx_forge/ を置きかえる。
## 出す場所・大きさは scripts/battle/board_config.gd の VFX_SCALE・VFX_SPOTS。画面のゆれ・光は盤が自分でするので、forge の分は切る。

const C := preload("res://scripts/battle/board_config.gd")

## name の技の光を at(世界の足もと)に出す。dir = 攻撃の向き(forge の +x)。秒を返す(無ければ 0)
static func play(parent: Node, name: String, at: Vector3, dir := Vector3.RIGHT) -> float:
	var path: String = C.VFX_DIR + name + ".tscn"
	if not ResourceLoader.exists(path): return 0.0
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.set("camera_shake", false)
	n.set("screen_flash", false)
	var spot: Dictionary = C.VFX_SPOTS.get(name, {})
	n.position = at + Vector3(0, spot.get("y", 0.0), 0)
	n.scale = Vector3.ONE * C.VFX_SCALE * float(spot.get("s", 1.0))
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() > 0.01: n.rotation.y = atan2(-d.z, d.x)
	parent.add_child(n)
	return minf(float(n.call("length")) if n.has_method("length") else 0.6, 0.6)

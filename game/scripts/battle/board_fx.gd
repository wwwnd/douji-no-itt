extends RefCounted
class_name BoardFx
## 技の光(エフェクト)を盤に出す。中身は SKILLVFXFORGE(wwwnd/skill-vfx-forge)の Godot 書き出しだけを使う(作者の決まり。ここで光を作らない)。
## 書き出しを res://assets/vfx/<名前>.tscn に置けば、そのまま出る。まだ無い名前は何もしない(0 秒)。
## 出す場所は scripts/battle/board_config.gd の VFX_SPOTS(見直し #15)。根に「lifetime」(秒)があれば、その秒で消す。

static func play(parent: Node, name: String, at: Vector3) -> float:
	var C := preload("res://scripts/battle/board_config.gd")
	var path: String = C.VFX_DIR + name + ".tscn"
	if not ResourceLoader.exists(path): return 0.0
	var n: Node = (load(path) as PackedScene).instantiate()
	var spot: Dictionary = C.VFX_SPOTS.get(name, {"y": 0.0})
	parent.add_child(n)
	if n is Node3D: (n as Node3D).position = at + Vector3(0, spot.get("y", 0.0), 0)
	var life := float(n.get("lifetime")) if n.get("lifetime") != null else 0.6
	for c in n.find_children("*", "GPUParticles3D", true, false): (c as GPUParticles3D).emitting = true
	for c in n.find_children("*", "CPUParticles3D", true, false): (c as CPUParticles3D).emitting = true
	parent.get_tree().create_timer(life + 0.1).timeout.connect(n.queue_free)
	return minf(life, 0.6)

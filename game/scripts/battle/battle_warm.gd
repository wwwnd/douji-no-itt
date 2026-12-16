extends Node
class_name BattleWarm
## 戦いの絵を「先に温める」(ブラウザ版・スマホのため)。WebGL はシェーダーを はじめて描くときに組み立てるので、
## そのままだと戦いに入った最初のフレームで 2 秒ほど止まり、音もとぎれる(スレッドなしの Web 版は 1 フレームが終わるまで何も進まない)。
## 部屋の画面(作者がまだ操作しているあいだ)に、見えない所(画面に出さない SubViewport)で本物の盤(BoardView)と技の光を作り、
## 描き方の種類(シェーダー)ごとに 1 フレームに 1 つずつ見せて、組み立てを小分けに済ませる。
## 使い方:BattleWarm.begin(self)(部屋を開いたとき)・await BattleWarm.finish(self)(戦いの幕を閉じたあと。残りがあれば幕の裏で一度に)。
## 温めたシェーダーと素材は ゲームの間 持っておく(持たないと、使う物がなくなったときに捨てられ、次にまた組み立てる)。

const NODE_NAME := "BattleWarm"
const Run := preload("res://rules/run.gd")
const BC := preload("res://scripts/battle/board_config.gd")
const PIXEL_SHADER := preload("res://shaders/battle_pixel.gdshader")
const VFX_SHADERS := "res://vfx_forge/shaders/"
const SCREEN := "screen"      # 最後の 1 つ:戦いの画面そのもの(手札の枠・HUD の字)
const STAGE := "c2_boss"     # 盤に置く戦い(歯車のマス・ボス・人形 2 体・ランタン。使う描き方の種類が一番多い)

signal done

var finished := false
var _board: BoardView
var _steps: Array = []        # 1 フレームに 1 つずつ:見せる形(描き方の種類ごとに 1 つ)・読む GLB・戦いの画面
var _keep: Array = []         # 温めたシェーダーと素材(ゲームの間 持つ)
var _frames := 0
var _rush := false            # 戦いが始まる:残りを一度に
var _wait := BC.WARM_DELAY_SEC   # 部屋が出る動きの間は 組み立てを始めない(秒)
var _set := false             # 盤と光を作ったか(_setup)

## 部屋を開いたときに呼ぶ(何回呼んでもよい。温め終わっていれば何もしない)
static func begin(from: Node) -> void:
	_find(from, true)

## 戦いに入る前(幕の裏)に呼ぶ:残りがあれば一度に描いて終わらせる
static func finish(from: Node) -> void:
	var w := _find(from, true)
	if w == null or w.finished: return
	w._rush = true
	await w.done

static func is_done(from: Node) -> bool:
	var w := _find(from, false)
	return w != null and w.finished

static func _find(from: Node, make: bool) -> BattleWarm:
	if from == null or not from.is_inside_tree(): return null
	var root := from.get_tree().root
	var w = root.get_node_or_null(NODE_NAME)
	if w == null and make:
		w = BattleWarm.new(); w.name = NODE_NAME
		root.add_child.call_deferred(w)
	return w

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## 盤と技の光を作って、温める順(_steps)を決める。重いので 部屋が出てから(WARM_DELAY_SEC 後・戦いが始まるならすぐ)
func _setup() -> void:
	_set = true
	for f in ResourceLoader.list_directory(VFX_SHADERS):
		if f.ends_with(".gdshader"): _keep.append(load(VFX_SHADERS + f))
	_board = BoardView.new()
	_board.size = Vector2i(64, 32)      # 組み立てだけが目的なので小さく描く(部屋のあいだの重さを減らす)
	var run := Run.new_run(1, 2)
	Run.jump_to(run, STAGE)
	_board.set_state(run["battle"])
	(_board._marks.values()[0] as MeshInstance3D).visible = true      # マスの予告の印
	var rect := TextureRect.new()                                     # 盤の仕上げ(空・ディザ)
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8); img.fill(Color.WHITE)
	rect.texture = ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new(); mat.shader = PIXEL_SHADER
	rect.material = mat
	_board.add_child(rect)
	add_child(_board)
	for f in ResourceLoader.list_directory(BC.VFX_DIR):      # 技の光(SKILLVFXFORGE の書き出し)。鳴らさず、形だけ作る
		if not f.ends_with(".tscn"): continue
		var fx: Node3D = (load(BC.VFX_DIR + f) as PackedScene).instantiate()
		fx.set("autoplay", false); fx.set("free_when_finished", false)
		fx.set("camera_shake", false); fx.set("screen_flash", false)
		_board.add_child(fx)
		fx.visible = true
	# 形を全部かくし、描き方の種類ごとに 1 つだけ残して順に見せる(同じシェーダーは 1 つ目で組み立てが済む)
	var seen := {}
	for n in _all(_board):
		if not (n is GeometryInstance3D or n == rect): continue
		for m in _mats(n): _keep.append(m)
		var k := _key(n)
		if not seen.has(k):
			seen[k] = true; _steps.append(n)
		n.visible = false
	for f in ResourceLoader.list_directory(BC.MODEL_DIR):     # HAKO の形(GLB)も 1 フレームに 1 つ読んで持つ(戦いを作るときに読まずに済む)
		if f.ends_with(".glb"): _steps.append(BC.MODEL_DIR + f)
	_steps.append(SCREEN)
	print("[warm] 描き方と形 %d" % _steps.size())

func _process(dt: float) -> void:
	if finished: return
	if not _set:
		_wait -= dt
		if _wait > 0.0 and not _rush: return
		_setup(); return
	if _rush:
		while not _steps.is_empty(): _show(_steps.pop_front())
	if _steps.is_empty():
		_frames += 1
		if _frames >= 2: _end()      # 最後の形を描いてから終わる
		return
	_show(_steps.pop_front())

## 1 つ進める:形(Node)= 見せて描く/GLB の場所(String)= 読んで持つ/SCREEN = 戦いの画面を作って描く
func _show(n) -> void:
	if n is String and n == SCREEN:      # 戦いの画面の字と枠(2D)も、画面に出さない所で 1 回描く
		var sv := SubViewport.new()
		sv.size = get_viewport().get_visible_rect().size
		sv.add_child(BattleScreen.new())
		_board.add_child(sv); return
	if n is String:
		_keep.append(load(n)); return
	if not is_instance_valid(n): return
	var p: Node = n
	while p and p != _board:      # 親がかくれていると描かれない
		if "visible" in p: p.visible = true
		p = p.get_parent()
	if n is GPUParticles3D: n.emitting = true
	if n is MultiMeshInstance3D and n.multimesh: n.multimesh.visible_instance_count = -1

func _end() -> void:
	finished = true
	_board.queue_free(); _board = null      # 盤と光は捨てる(シェーダーと素材は _keep に残す)
	print("[warm] 温め終わった")
	done.emit()

static func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children(): out.append_array(_all(c))
	return out

## 形が使う素材(next_pass も)
static func _mats(n: Node) -> Array:
	var ms := []
	if n is GeometryInstance3D and n.material_override: ms.append(n.material_override)    # あれば これだけで描く
	elif n is CanvasItem and n.material: ms.append(n.material)
	elif n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count(): ms.append(n.mesh.surface_get_material(i))
	elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
		for i in n.multimesh.mesh.get_surface_count(): ms.append(n.multimesh.mesh.surface_get_material(i))
	if n is GPUParticles3D:
		ms.clear(); ms.append(n.process_material)
		if n.draw_pass_1: ms.append(n.draw_pass_1.surface_get_material(0))
	elif n is CPUParticles3D and n.mesh: ms.append(n.mesh.surface_get_material(0))
	var out := []
	for m in ms:
		while m:
			out.append(m); m = m.next_pass
	return out

## 描き方の種類の名前:形の種類 + 素材ごとのシェーダー(StandardMaterial3D はその素材)
static func _key(n: Node) -> String:
	var k := n.get_class()
	for m in _mats(n):
		k += "/" + str(m.shader.get_rid() if m is ShaderMaterial and m.shader else m.get_rid())
	return k

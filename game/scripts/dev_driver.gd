extends Node
## 作者の手もとの試し・撮る道具のための動き(scripts/dev_args.gd の引数があるときだけ main.gd が足す)。遊ぶ人の画面には入らない。
## --game-menu=秒・--game-title=秒/--shot-battle=ファイル/はじめの話を自動で 1 行ずつ進める。

const Dev := preload("res://scripts/dev_args.gd")

signal menu_wanted
signal title_wanted

func _ready() -> void:
	if Dev.has("game-menu"): get_tree().create_timer(float(Dev.value("game-menu"))).timeout.connect(menu_wanted.emit)
	if Dev.has("game-title"): get_tree().create_timer(float(Dev.value("game-title"))).timeout.connect(title_wanted.emit)

## 戦いが始まった:--shot-battle なら少しあとの画面を撮る
func battle_started(battle: Node) -> void:
	if not Dev.has("shot-battle"): return
	await get_tree().create_timer(float(Dev.value("shot-battle-sec", "2.0"))).timeout
	if is_instance_valid(battle): get_viewport().get_texture().get_image().save_png(Dev.value("shot-battle"))

## はじめの話を 1 行ずつ進める(自動の手のとき)
func read_prologue(p: Node) -> void:
	while is_instance_valid(p) and not p.is_queued_for_deletion():
		await get_tree().create_timer(0.4).timeout
		if is_instance_valid(p): p.next()

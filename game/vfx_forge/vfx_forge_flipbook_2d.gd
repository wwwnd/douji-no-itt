## Skill VFX Forge: plays an effect baked into a flipbook (2D).
## Put the scene at the target's feet (its origin) and it plays once.
## Shake, flash and hitstop are not in the picture: they come as signals at their moment.
## By default the shake (current camera) and the flash (whole screen) are done here.
class_name VfxForgeFlipbook2D
extends Node2D

signal finished
signal shake(strength: float, length: float)   ## strength in pixels
signal flash(color: Color, strength: float, length: float)
signal hitstop(length: float)

@export var frames := 1
@export var fps := 30.0
## [{kind: shake|flash|hitstop, time, length, strength, strength_px, color}]
@export var events: Array = []
@export var autoplay := true
@export var loop := false
@export var free_when_finished := true
@export var speed := 1.0
@export var camera_shake := true
@export var screen_flash := true
## true: the whole game slows down (Engine.time_scale) during the hitstop
@export var hitstop_time_scale := false

const Screen := preload("res://vfx_forge/vfx_forge_screen.gd")
var _screen := Screen.new()
var _t := 0.0
var _playing := false
var _next_event := 0
var _cam_offset := Vector2.ZERO

func _ready() -> void:
	visible = false
	if autoplay:
		play()

func play() -> void:
	_t = 0.0
	_next_event = 0
	_playing = true
	visible = true
	_show(0)

func stop() -> void:
	_playing = false
	visible = false

func is_playing() -> bool:
	return _playing

## seconds of one play
func length() -> float:
	return frames / fps

func _process(delta: float) -> void:
	# our own hitstop slows the game, not the picture (the hitstop is already in the frames)
	var real := delta / Engine.time_scale if _screen.in_hitstop() and Engine.time_scale > 0.0 else delta
	_apply_camera(_screen.update(real))
	if not _playing:
		if free_when_finished and not _screen.busy():
			queue_free()
		return
	_t += real * speed
	while _next_event < events.size() and float(events[_next_event].time) <= _t:
		_fire(events[_next_event])
		_next_event += 1
	var f := int(_t * fps)
	if f >= frames:
		if loop:
			play()
			return
		stop()
		finished.emit()
		return
	_show(f)

func _fire(e: Dictionary) -> void:
	match String(e.kind):
		"shake":
			var s: float = e.strength_px
			shake.emit(s, e.length)
			if camera_shake:
				_screen.add_shake(s, e.length)
		"flash":
			flash.emit(e.color, e.strength, e.length)
			if screen_flash:
				_screen.add_flash(self, e.color, e.strength, e.length)
		"hitstop":
			hitstop.emit(e.length)
			if hitstop_time_scale:
				_screen.start_hitstop(self, e.length)

func _exit_tree() -> void:
	_apply_camera(Vector2.ZERO)

func _show(f: int) -> void:
	($Sprite as Sprite2D).frame = f

func _apply_camera(off: Vector2) -> void:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam == null:
		return
	cam.offset += off - _cam_offset
	_cam_offset = off

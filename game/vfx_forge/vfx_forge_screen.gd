## Skill VFX Forge: shake, flash and hitstop of an exported effect.

extends RefCounted

var _shakes: Array = []      # [{t, length, strength}]
var _offset := Vector2.ZERO  # what we added to the camera last frame
var _flash_layer: CanvasLayer
var _flash_rect: ColorRect
var _flashes: Array = []     # [{t, length, strength, color}]
var _hitstop_until := 0.0    # real time (seconds) when our slow-down ends

func add_shake(strength: float, length: float) -> void:
	_shakes.append({"t": 0.0, "length": maxf(length, 0.01), "strength": strength})

func add_flash(owner: Node, color: Color, strength: float, length: float) -> void:
	if _flash_layer == null:
		_flash_layer = CanvasLayer.new()
		_flash_layer.layer = 100
		_flash_rect = ColorRect.new()
		_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_flash_rect.material = m
		_flash_layer.add_child(_flash_rect)
		owner.add_child(_flash_layer)
	_flashes.append({"t": 0.0, "length": maxf(length, 0.01), "strength": strength, "color": color})

## Engine.time_scale goes down to `scale` for `length` seconds of real time.
func start_hitstop(owner: Node, length: float, scale := 0.05) -> void:
	Engine.time_scale = scale
	_hitstop_until = Time.get_ticks_msec() / 1000.0 + length
	owner.get_tree().create_timer(length, true, false, true).timeout.connect(_end_hitstop)

func _end_hitstop() -> void:
	if Time.get_ticks_msec() / 1000.0 >= _hitstop_until - 0.001:
		Engine.time_scale = 1.0

func in_hitstop() -> bool:
	return Time.get_ticks_msec() / 1000.0 < _hitstop_until

## Called every frame with the real time step. `apply` moves the camera by the returned offset.
func update(real_delta: float) -> Vector2:
	var amp := 0.0
	for s in _shakes:
		s.t += real_delta
		amp += s.strength * exp(-s.t * 5.0)   # dies away like in the tool
	_shakes = _shakes.filter(func(s): return s.t < s.length)
	var t := Time.get_ticks_msec() / 1000.0
	var off := Vector2(_noise(t * 38.0) * 2.0 - 1.0, _noise(t * 38.0 + 31.7) * 2.0 - 1.0) * amp
	if _flash_rect != null:
		var c := Color(0, 0, 0, 1)
		for f in _flashes:
			f.t += real_delta
			var k: float = f.strength * exp(-maxf(0.0, f.t - (f.length - 0.3)) * 10.0)
			c += Color(f.color.r * k, f.color.g * k, f.color.b * k, 0.0)
		_flashes = _flashes.filter(func(f): return f.t < f.length)
		_flash_rect.color = c
		_flash_rect.visible = not _flashes.is_empty()
	return off

func busy() -> bool:
	return not _shakes.is_empty() or not _flashes.is_empty() or in_hitstop()

static func _noise(x: float) -> float:
	var i := floorf(x)
	var f := x - i
	var a := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
	var b := fposmod(sin((i + 1.0) * 12.9898) * 43758.5453, 1.0)
	return lerpf(a, b, f * f * (3.0 - 2.0 * f))

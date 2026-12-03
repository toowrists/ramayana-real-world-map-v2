extends OmniLight3D

@export var base_energy: float = 1.90
@export var flicker_amplitude: float = 0.28
@export var flicker_speed: float = 1.15
@export var ember_fill_path: NodePath

var _t: float = 0.0
var _base_pos: Vector3
var _fill_light: OmniLight3D

func _ready() -> void:
	_base_pos = position
	if not ember_fill_path.is_empty():
		_fill_light = get_node_or_null(ember_fill_path) as OmniLight3D

func _process(delta: float) -> void:
	_t += delta * flicker_speed
	var wave := (
		sin(_t * 7.3) * 0.45
		+ sin(_t * 13.7 + 1.4) * 0.32
		+ sin(_t * 21.1 + 2.9) * 0.23
	)
	light_energy = maxf(0.4, base_energy + wave * flicker_amplitude)
	position = _base_pos + Vector3(
		sin(_t * 9.1) * 0.032,
		sin(_t * 11.4 + 0.8) * 0.024,
		cos(_t * 8.3 + 2.1) * 0.032
	)
	if _fill_light:
		_fill_light.light_energy = maxf(0.3, 0.78 + wave * 0.16)

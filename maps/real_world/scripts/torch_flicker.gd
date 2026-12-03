extends OmniLight3D

## Subtle cosmetic flame flicker for campfires and torches.
## Map-local visual script only; no gameplay dependencies.

@export var base_energy: float = 2.2
@export var flicker_amplitude: float = 0.28
@export var flicker_speed: float = 6.5

var _time_offset: float = 0.0

func _ready() -> void:
	_time_offset = fmod(global_position.x * 1.7 + global_position.z * 2.3, TAU)
	light_energy = base_energy

func _process(delta: float) -> void:
	_time_offset += delta * flicker_speed
	var wave := sin(_time_offset) * 0.6 + sin(_time_offset * 2.37) * 0.4
	light_energy = maxf(0.2, base_energy + wave * flicker_amplitude)

extends PointLight2D

@export var base_energy := 1.0
@export var flicker_amount := 0.25
@export var flicker_speed := 8.0
@export var scale_jitter := 0.05

var _noise := FastNoiseLite.new()
var _time := 0.0
var _base_scale := 1.0

func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0
	_base_scale = texture_scale

func _process(delta: float) -> void:
	_time += delta * flicker_speed
	var n := _noise.get_noise_1d(_time) # roughly -1.0 to 1.0
	energy = maxf(0.0, base_energy + n * flicker_amount)
	texture_scale = maxf(0.05, _base_scale + n * scale_jitter)

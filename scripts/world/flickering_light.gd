extends PointLight2D

var base_energy := 0.3
var phase := 0.0
var stutter_left := 0.0

func _ready() -> void:
	phase = randf_range(0.0, TAU)

func _process(delta: float) -> void:
	if stutter_left > 0.0:
		stutter_left -= delta
		energy = base_energy * 0.12
		return
	if randf() < delta * 0.16:
		stutter_left = randf_range(0.025, 0.07)
		energy = base_energy * 0.12
		return
	var wave := 0.91 + 0.09 * absf(sin(Time.get_ticks_msec() * 0.004 + phase))
	energy = base_energy * wave

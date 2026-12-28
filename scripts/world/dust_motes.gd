extends Node2D

var motes: Array[Dictionary] = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 54021
	for _i in 64:
		motes.append({
			"position": Vector2(rng.randf_range(40.0, 3160.0), rng.randf_range(40.0, 2070.0)),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(3.0, 11.0),
		})

func _process(delta: float) -> void:
	for mote in motes:
		mote.position.y -= mote.speed * delta
		mote.position.x += sin(Time.get_ticks_msec() * 0.0007 + mote.phase) * delta * 4.0
		if mote.position.y < 32.0:
			mote.position.y = 2075.0
	queue_redraw()

func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not player.flashlight_enabled:
		return
	var facing := Vector2.RIGHT.rotated(player.rotation)
	for mote in motes:
		var point: Vector2 = mote.position
		var offset := point - player.global_position
		if offset.length_squared() > 420.0 * 420.0:
			continue
		if absf(facing.angle_to(offset)) > deg_to_rad(38.0):
			continue
		var alpha := 0.16 + 0.12 * absf(sin(Time.get_ticks_msec() * 0.002 + mote.phase))
		draw_circle(point, 1.1 + mote.speed * 0.035, Color(0.88, 0.82, 0.63, alpha))

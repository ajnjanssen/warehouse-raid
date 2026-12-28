extends Node2D

var stains: Array[Vector2] = []
var debris: Array[Vector2] = []
var crack_starts: Array[Vector2] = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 791204
	for _i in 44:
		stains.append(Vector2(rng.randf_range(100.0, 3100.0), rng.randf_range(110.0, 2000.0)))
	for _i in 110:
		debris.append(Vector2(rng.randf_range(80.0, 3120.0), rng.randf_range(80.0, 2040.0)))
	for _i in 26:
		crack_starts.append(Vector2(rng.randf_range(100.0, 3100.0), rng.randf_range(100.0, 2000.0)))
	queue_redraw()

func _draw() -> void:
	for index in stains.size():
		var point := stains[index]
		var radius := 14.0 + float(index % 5) * 3.0
		draw_circle(point, radius, Color(0.055, 0.052, 0.044, 0.26))
		draw_circle(point + Vector2(radius * 0.42, -radius * 0.18), radius * 0.58, Color(0.035, 0.035, 0.031, 0.2))
		draw_arc(point, radius * 0.88, 0.0, TAU, 22, Color(0.26, 0.23, 0.16, 0.13), 1.2)
	for index in debris.size():
		var point := debris[index]
		var size := 1.5 + float(index % 4) * 0.55
		var debris_color := Color(0.69, 0.66, 0.57, 0.22) if index % 2 == 0 else Color(0.18, 0.17, 0.15, 0.3)
		draw_colored_polygon(PackedVector2Array([
			point + Vector2(-size, 0.0),
			point + Vector2(-size * 0.2, -size),
			point + Vector2(size, -size * 0.4),
			point + Vector2(size * 0.65, size * 0.7),
		]), debris_color)
	for index in crack_starts.size():
		var point := crack_starts[index]
		var direction := Vector2.RIGHT.rotated(float(index) * 2.399)
		var length := 28.0 + float(index % 5) * 9.0
		var middle := point + direction * length * 0.56 + direction.orthogonal() * (float(index % 3) - 1.0) * 6.0
		var end := point + direction * length
		var color := Color(0.1, 0.1, 0.09, 0.48)
		draw_line(point, middle, color, 1.5)
		draw_line(middle, end, color, 1.0)
		if index % 2 == 0:
			draw_line(middle, middle + direction.orthogonal() * 12.0, color, 1.0)

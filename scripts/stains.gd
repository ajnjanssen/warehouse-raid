extends Node2D

var splats: Array[Vector2] = []

func add(point: Vector2) -> void:
	splats.append(point)
	if splats.size() > 48:
		splats.remove_at(0)
	queue_redraw()

func _draw() -> void:
	for point in splats:
		draw_circle(point, 4.0, Color(0.32, 0.04, 0.03, 0.8))
		draw_circle(point + Vector2(3, 1), 1.8, Color(0.4, 0.05, 0.04, 0.7))

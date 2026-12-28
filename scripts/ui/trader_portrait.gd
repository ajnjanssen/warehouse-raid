extends Control

var trader_id := "quartermaster"

func _draw() -> void:
	var background := Color("3b403b")
	var coat := Color("41453b")
	var skin := Color("b18c6b")
	var hair := Color("34312b")
	match trader_id:
		"medic":
			background = Color("3e4742")
			coat = Color("566255")
			skin = Color("c29b7a")
			hair = Color("8c8a7c")
		"fixer":
			background = Color("474239")
			coat = Color("41434a")
			skin = Color("a98468")
			hair = Color("292b2a")
	draw_rect(Rect2(Vector2.ZERO, size), background)
	draw_rect(Rect2(7, 7, size.x - 14, size.y - 14), Color("252824"))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.43), size.x * 0.22, skin)
	draw_rect(Rect2(size.x * 0.34, size.y * 0.55, size.x * 0.32, size.y * 0.14), skin)
	draw_colored_polygon(PackedVector2Array([
		Vector2(size.x * 0.16, size.y * 0.91),
		Vector2(size.x * 0.25, size.y * 0.68),
		Vector2(size.x * 0.5, size.y * 0.61),
		Vector2(size.x * 0.75, size.y * 0.68),
		Vector2(size.x * 0.84, size.y * 0.91),
	]), coat)
	draw_arc(Vector2(size.x * 0.5, size.y * 0.4), size.x * 0.23, PI, TAU, 18, hair, 8.0)
	draw_line(Vector2(size.x * 0.4, size.y * 0.43), Vector2(size.x * 0.46, size.y * 0.43), Color("27231e"), 2.0)
	draw_line(Vector2(size.x * 0.54, size.y * 0.43), Vector2(size.x * 0.6, size.y * 0.43), Color("27231e"), 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color("82785f"), false, 2.0)

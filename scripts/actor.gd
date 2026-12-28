extends CharacterBody2D

var max_health := 100.0
var health := 100.0
var alive := true
var body_color := Color(0.7, 0.7, 0.7)
var head_color := Color(0.8, 0.75, 0.6)
var band_color := Color(0, 0, 0, 0)
var carrying := false
var mag_check := 0.0
var mag_rounds := -1
var reload_ratio := -1.0
var flashlight_enabled := true
var laser_enabled := false
var crouching := false

func _ready() -> void:
	add_to_group("actors")
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	z_index = 2
	health = max_health
	_configure()
	_build_shapes()

func _configure() -> void:
	pass

func _build_shapes() -> void:
	var body := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	body.shape = circle
	add_child(body)

	var head := CollisionShape2D.new()
	var head_circle := CircleShape2D.new()
	head_circle.radius = 5.0
	head.shape = head_circle
	head.position = Vector2(16, 0)
	add_child(head)

	var mark := Marker2D.new()
	mark.name = "Head"
	mark.position = Vector2(16, 0)
	add_child(mark)

func head_position() -> Vector2:
	var mark := get_node_or_null("Head")
	if mark is Node2D:
		return (mark as Node2D).global_position
	return global_position

func is_head_hit(point: Vector2) -> bool:
	return point.distance_to(head_position()) <= 6.5

func receive_hit(amount: float, is_head: bool, from: Vector2) -> void:
	if not alive:
		return
	health -= amount
	_on_hurt(amount, is_head, from)
	if health <= 0.0:
		alive = false
		health = 0.0
		collision_layer = 0
		collision_mask = 0
		_on_death()
	queue_redraw()

func _on_hurt(_amount: float, _is_head: bool, _from: Vector2) -> void:
	pass

func _on_death() -> void:
	pass

func speed_scale() -> float:
	if health < 30.0:
		return 0.68
	if health < 60.0:
		return 0.84
	return 1.0

func _draw() -> void:
	var color := body_color if alive else Color(0.28, 0.07, 0.05)
	draw_circle(Vector2.ZERO, 9.0 if crouching else 11.0, color)
	draw_circle(Vector2(15, 0), 5.5, head_color if alive else color)
	if alive and band_color.a > 0.0:
		draw_circle(Vector2(-1, 8), 3.2, band_color)
	if alive and carrying:
		draw_rect(Rect2(-8, -5, 6, 9), Color("2a261c"))
	if alive:
		draw_line(Vector2(8, 3.5), Vector2(28, 5.5), Color(0.1, 0.1, 0.09), 2.4)
		if laser_enabled:
			draw_line(Vector2(28, 5.5), Vector2(280, 5.5), Color(0.48, 0.08, 0.05, 0.85), 1.0)
	if mag_check > 0.0 and mag_rounds >= 0:
		var columns := 10
		for i in mag_rounds:
			var col := i % columns
			var row := int(i / float(columns))
			draw_circle(Vector2(-8 + col * 3.2, -16 - row * 3.4), 1.15, Color(0.9, 0.76, 0.32))
	if reload_ratio >= 0.0:
		draw_rect(Rect2(6, 10, 18.0 * reload_ratio, 2.0), Color(0.8, 0.72, 0.38))

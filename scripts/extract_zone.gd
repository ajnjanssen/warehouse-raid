extends Area2D

const Sfx = preload("res://scripts/sfx.gd")

var needed := 4.0
var charge := 0.0
var announced := false
var beep_wait := 0.0
var done := false
var lamp_id := -1
var raid: Node
var station_name := "Evacuation Point"

func setup(name: String) -> void:
	station_name = name

func _ready() -> void:
	collision_layer = 0
	collision_mask = 4
	monitoring = true
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 72.0
	shape.shape = circle
	add_child(shape)
	z_index = 1

func register(host: Node) -> void:
	raid = host
	lamp_id = raid.add_lamp(global_position, 400.0)

func _physics_process(delta: float) -> void:
	if done:
		queue_redraw()
		return
	var player := _player_inside()
	if player == null:
		charge = maxf(charge - delta * 0.8, 0.0)
		if charge <= 0.0:
			announced = false
	else:
		var moving := Input.get_vector("move_left", "move_right", "move_up", "move_down").length_squared() > 0.01
		if moving:
			charge = maxf(charge - delta * 1.6, 0.0)
			if charge <= 0.0:
				announced = false
			beep_wait = 0.0
		else:
			if not announced:
				announced = true
				NoiseBus.emit_noise(global_position, 580.0, &"extract", get_instance_id())
			charge += delta
			beep_wait += delta
			if beep_wait >= 1.0:
				beep_wait = 0.0
				NoiseBus.play_at(Sfx.beep(), global_position, -8.0)
			if charge >= needed and raid != null:
				done = true
				raid.extracted(self)
	if raid != null and lamp_id >= 0 and not done:
		raid.set_lamp(lamp_id, global_position, 400.0 + charge * 18.0)
	queue_redraw()

func _player_inside() -> Node:
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and body.alive:
			return body
	return null

func _draw() -> void:
	for i in 7:
		var x := -70.0 + float(i) * 20.0
		draw_line(Vector2(x, 56), Vector2(x + 18, -56), Color(0.28, 0.62, 0.3, 0.9) if done else Color(0.82, 0.62, 0.14, 0.85), 5.0)
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.008)
	var hot := clampf(charge / needed, 0.0, 1.0)
	draw_circle(Vector2(0, -8), 10.0 + hot * 4.0, Color(0.25, 0.72, 0.3, pulse) if done else Color(0.95, 0.55, 0.12, pulse))
	draw_string(ThemeDB.fallback_font, Vector2(-72, 78), station_name, HORIZONTAL_ALIGNMENT_LEFT, 144, 12, Color("c9c6b8"))

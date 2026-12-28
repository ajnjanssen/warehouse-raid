extends Node2D

var tracers: Array = []
var sparks: Array = []
var shells: Array = []
var ripples: Array = []
var bullet_marks: Array[Vector2] = []

func tracer(a: Vector2, b: Vector2) -> void:
	tracers.append({"a": a, "b": b, "life": 0.065})

func spark(at: Vector2) -> void:
	sparks.append({"at": at, "life": 0.07, "dir": randf() * TAU})

func shell(at: Vector2, angle: float) -> void:
	shells.append({
		"at": at,
		"vel": Vector2.RIGHT.rotated(angle + randf_range(-0.4, 0.4)) * randf_range(40.0, 90.0),
		"life": 0.0,
	})
	if shells.size() > 160:
		shells.remove_at(0)

func impact(at: Vector2) -> void:
	bullet_marks.append(at)
	if bullet_marks.size() > 120:
		bullet_marks.remove_at(0)

func ripple(at: Vector2) -> void:
	ripples.append({"at": at, "life": 0.32, "max": 0.32})

func _process(delta: float) -> void:
	_fade(tracers, delta)
	_fade(sparks, delta)
	_fade(ripples, delta)
	var i := 0
	while i < shells.size():
		shells[i].at += shells[i].vel * delta
		shells[i].vel *= exp(-4.0 * delta)
		shells[i].life += delta
		i += 1
	queue_redraw()

func _fade(list: Array, delta: float) -> void:
	var i := 0
	while i < list.size():
		list[i].life -= delta
		if list[i].life <= 0.0:
			list.remove_at(i)
		else:
			i += 1

func _draw() -> void:
	for item in tracers:
		var alpha := clampf(item.life / 0.065, 0.0, 1.0)
		draw_line(item.a, item.b, Color(1.0, 0.93, 0.64, alpha), 1.7)
	for item in sparks:
		var alpha := clampf(item.life / 0.07, 0.0, 1.0)
		var tip: Vector2 = item.at + Vector2.RIGHT.rotated(item.dir) * 8.0
		draw_line(item.at, tip, Color(1.0, 0.82, 0.45, alpha), 1.6)
	for item in shells:
		var alpha := clampf(1.0 - maxf(item.life - 0.8, 0.0) * 0.25, 0.35, 1.0)
		draw_rect(Rect2(item.at + Vector2(-1.0, -2.0), Vector2(2.0, 4.0)), Color(0.75, 0.58, 0.24, alpha))
	for point in bullet_marks:
		draw_circle(point, 3.2, Color(0.09, 0.085, 0.075, 0.75))
		draw_circle(point, 1.5, Color(0.025, 0.024, 0.022, 0.9))
	for item in ripples:
		var u: float = 1.0 - item.life / item.max
		draw_arc(item.at, lerpf(6.0, 58.0, u), 0.0, TAU, 28, Color(1, 1, 1, 0.32 * (1.0 - u)), 1.3, true)

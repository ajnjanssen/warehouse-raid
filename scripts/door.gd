extends Node2D

const Sfx = preload("res://scripts/sfx.gd")

var width := 80.0
var height := 24.0
var crack := 0.0
var open := false
var occluder_id := -1
var shape: CollisionShape2D
var shadow_occluder: LightOccluder2D
var shadow_shape: OccluderPolygon2D
var raid: Node

func setup(size: Vector2, crack_px: float) -> void:
	width = size.x
	height = size.y
	crack = crack_px

func _ready() -> void:
	add_to_group("interactable")
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.add_to_group("wood")
	shape = CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(width - crack, height)
	shape.shape = box
	shape.position = Vector2(-crack * 0.5, 0)
	body.add_child(shape)
	add_child(body)
	shadow_occluder = LightOccluder2D.new()
	shadow_shape = OccluderPolygon2D.new()
	var solid := width - crack
	var hx := solid * 0.5
	var hy := height * 0.5
	shadow_shape.polygon = PackedVector2Array([
		Vector2(-hx - crack * 0.5, -hy), Vector2(hx - crack * 0.5, -hy),
		Vector2(hx - crack * 0.5, hy), Vector2(-hx - crack * 0.5, hy),
	])
	shadow_occluder.occluder = shadow_shape
	add_child(shadow_occluder)
	queue_redraw()

func register(host: Node) -> void:
	raid = host
	var solid := width - crack
	var a := global_position + Vector2(-width * 0.5, 0.0)
	var b := a + Vector2(solid, 0.0)
	occluder_id = raid.add_occluder(a, b)

func interact(_player: Node) -> void:
	open = not open
	shape.set_deferred("disabled", open)
	shadow_occluder.occluder = null if open else shadow_shape
	if raid != null and occluder_id >= 0:
		raid.set_occluder(occluder_id, not open)
	NoiseBus.emit_noise(global_position, 320.0, &"door", get_instance_id())
	NoiseBus.play_at(Sfx.door(), global_position, -6.0)
	queue_redraw()

func _draw() -> void:
	var solid := width - crack
	var x := -width * 0.5
	if open:
		x -= solid * 0.92
	draw_rect(Rect2(x, -height * 0.5, solid, height), Color("8a5a30") if not open else Color("5c3e22"))

extends Node2D

const Sfx = preload("res://scripts/sfx.gd")

var container_type := "duffle"
var display_name := "Duffle Bag"
var hold_seconds := 2.2
var searched := false
var progress := 0.0
var contents: Array[Dictionary] = []
var raid: Node

func setup(kind: String, title: String) -> void:
	container_type = kind
	display_name = title

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("cover")
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.add_to_group("wood")
	body.add_to_group("cover")
	var collision := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(42, 34)
	collision.shape = box
	body.add_child(collision)
	add_child(body)
	var occluder := LightOccluder2D.new()
	var occluder_shape := OccluderPolygon2D.new()
	occluder_shape.polygon = PackedVector2Array([
		Vector2(-21, -17), Vector2(21, -17), Vector2(21, 17), Vector2(-21, 17),
	])
	occluder.occluder = occluder_shape
	add_child(occluder)
	z_index = 1
	queue_redraw()

func register(host: Node) -> void:
	raid = host
	var half := Vector2(21, 17)
	var p := global_position
	raid.add_occluder(p + Vector2(-half.x, -half.y), p + Vector2(half.x, -half.y))
	raid.add_occluder(p + Vector2(half.x, -half.y), p + Vector2(half.x, half.y))
	raid.add_occluder(p + Vector2(half.x, half.y), p + Vector2(-half.x, half.y))
	raid.add_occluder(p + Vector2(-half.x, half.y), p + Vector2(-half.x, -half.y))

func can_channel() -> bool:
	return not searched

func channel(_player: Node, elapsed: float) -> void:
	if searched:
		return
	progress = clampf(elapsed / hold_seconds, 0.0, 1.0)
	queue_redraw()

func cancel_channel() -> void:
	if searched:
		return
	progress = 0.0
	queue_redraw()

func complete(_player: Node) -> void:
	if searched:
		return
	searched = true
	progress = 1.0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	contents = LootDatabase.roll_container(container_type, rng)
	NoiseBus.play_at(Sfx.lid(), global_position, -7.0)
	NoiseBus.emit_noise(global_position, 170.0, &"loot", get_instance_id())
	if raid != null:
		raid.open_loot_container(self)
	queue_redraw()

func get_item(index: int) -> Dictionary:
	if index < 0 or index >= contents.size():
		return {}
	return contents[index]

func remove_item(index: int) -> Dictionary:
	if index < 0 or index >= contents.size():
		return {}
	var item := contents[index]
	contents.remove_at(index)
	queue_redraw()
	return item

func _draw() -> void:
	if container_type == "duffle":
		draw_rect(Rect2(-21, -13, 42, 26), Color("46483e"))
		draw_rect(Rect2(-16, -9, 32, 18), Color("66644e"))
		draw_arc(Vector2(0, -8), 11.0, PI, TAU, 12, Color("272923"), 2.0)
	elif container_type == "filing_cabinet":
		draw_rect(Rect2(-18, -20, 36, 40), Color("555951"))
		for y in [-10.0, 0.0, 10.0]:
			draw_rect(Rect2(-13, y - 3, 26, 7), Color("74796f"))
			draw_line(Vector2(-3, y), Vector2(3, y), Color("282b27"), 1.5)
	else:
		draw_rect(Rect2(-21, -17, 42, 34), Color("514333") if not searched else Color("38372e"))
		draw_rect(Rect2(-17, -13, 34, 26), Color("786140"))
		draw_rect(Rect2(-17, -13, 34, 26), Color("292821"), false, 2.0)
		draw_rect(Rect2(-13, -2, 26, 4), Color("35352d"))
	draw_rect(Rect2(-17, 13, 34.0 * progress, 3), Color("b18b4e"))

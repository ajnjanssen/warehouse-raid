extends Node2D

const Sfx = preload("res://scripts/sfx.gd")

var hold_seconds := 2.0
var looted := false
var progress := 0.0

func _ready() -> void:
	add_to_group("interactable")
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.add_to_group("wood")
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(36, 36)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	z_index = 1
	queue_redraw()

func register(raid: Node) -> void:
	var s := 18.0
	var p := global_position
	raid.add_occluder(p + Vector2(-s, -s), p + Vector2(s, -s))
	raid.add_occluder(p + Vector2(s, -s), p + Vector2(s, s))
	raid.add_occluder(p + Vector2(s, s), p + Vector2(-s, s))
	raid.add_occluder(p + Vector2(-s, s), p + Vector2(-s, -s))

func can_channel() -> bool:
	return not looted

func channel(_player: Node, time: float) -> void:
	if looted:
		return
	progress = clampf(time / hold_seconds, 0.0, 1.0)
	queue_redraw()

func cancel_channel() -> void:
	if looted:
		return
	progress = 0.0
	queue_redraw()

func complete(player: Node) -> void:
	if looted:
		return
	looted = true
	progress = 1.0
	player.carrying = true
	player.loot += 1
	NoiseBus.play_at(Sfx.lid(), global_position, -8.0)
	NoiseBus.emit_noise(global_position, 90.0, &"loot", get_instance_id())
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-18, -18, 36, 36), Color("6e5b34") if not looted else Color("3c4334"))
	draw_rect(Rect2(-13, -16 - progress * 12.0, 26, 7), Color("a88448"))
	draw_rect(Rect2(-18, -18, 36, 36), Color(0, 0, 0, 0.35), false, 2.0)

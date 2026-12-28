extends Node2D

var item: Dictionary = {}
var progress := 0.0
var hold_seconds := 0.35

func setup(dropped_item: Dictionary) -> void:
	item = dropped_item.duplicate(true)

func _ready() -> void:
	add_to_group("interactable")
	z_index = 1
	queue_redraw()

func can_channel() -> bool:
	return not item.is_empty()

func channel(_player: Node, elapsed: float) -> void:
	progress = clampf(elapsed / hold_seconds, 0.0, 1.0)
	queue_redraw()

func cancel_channel() -> void:
	progress = 0.0

func complete(_player: Node) -> void:
	if item.is_empty():
		return
	if GameManager.add_raid_item(item) < 0:
		return
	NoiseBus.emit_noise(global_position, 40.0, &"loot", get_instance_id())
	item.clear()
	queue_free()

func _draw() -> void:
	if item.is_empty():
		return
	draw_rect(Rect2(-11, -8, 22, 16), Color("81775d"))
	draw_rect(Rect2(-11, -8, 22, 16), Color("24231e"), false, 1.5)
	draw_rect(Rect2(-10, 7, 20.0 * progress, 2), Color("b18b4e"))

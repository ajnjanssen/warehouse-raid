extends Node2D

const Sfx = preload("res://scripts/sfx.gd")

var quest_id := ""
var item_name := ""
var hold_seconds := 2.5
var progress := 0.0
var collected := false

func setup(id: String, display_name: String) -> void:
	quest_id = id
	item_name = display_name

func _ready() -> void:
	add_to_group("interactable")
	z_index = 1
	queue_redraw()

func can_channel() -> bool:
	return not collected

func channel(_player: Node, time: float) -> void:
	if collected:
		return
	progress = clampf(time / hold_seconds, 0.0, 1.0)
	queue_redraw()

func cancel_channel() -> void:
	if collected:
		return
	progress = 0.0
	queue_redraw()

func complete(_player: Node) -> void:
	if collected:
		return
	if not GameManager.collect_quest_item(quest_id):
		return
	collected = true
	progress = 1.0
	NoiseBus.play_at(Sfx.lid(), global_position, -8.0)
	NoiseBus.emit_noise(global_position, 120.0, &"loot", get_instance_id())
	queue_redraw()

func _draw() -> void:
	if collected:
		draw_rect(Rect2(-18, -18, 36, 36), Color("343a32"))
		draw_rect(Rect2(-13, -12, 26, 24), Color("262b27"), false, 2.0)
		return
	var item_color := Color("756444")
	var marking := "DOC"
	if quest_id == "medical_case":
		item_color = Color("596047")
		marking = "MED"
	elif quest_id == "tool_crate":
		item_color = Color("69513b")
		marking = "TL"
	draw_rect(Rect2(-20, -16, 40, 32), Color("514a38"))
	draw_rect(Rect2(-16, -12, 32, 24), item_color)
	draw_rect(Rect2(-16, -12, 32, 24), Color("24241f"), false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-11, 3), marking, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("d0cbbb"))
	draw_rect(Rect2(-14, 11, 28.0 * progress, 3), Color("b18b4e"))
	draw_circle(Vector2(0, 0), 3.0, Color("b58c49"))

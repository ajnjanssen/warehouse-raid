class_name InventoryModel
extends RefCounted

var slots: Array[Dictionary] = []
var capacity := 0

func _init(slot_count: int = 24) -> void:
	capacity = slot_count
	for _i in slot_count:
		slots.append({})

func add_item(item: Dictionary) -> int:
	for index in slots.size():
		if slots[index].is_empty():
			slots[index] = item.duplicate(true)
			return index
	return -1

func get_item(index: int) -> Dictionary:
	if index < 0 or index >= slots.size():
		return {}
	return slots[index]

func set_item(index: int, item: Dictionary) -> bool:
	if index < 0 or index >= slots.size() or not slots[index].is_empty() or item.is_empty():
		return false
	slots[index] = item.duplicate(true)
	return true

func remove_item(index: int) -> Dictionary:
	if index < 0 or index >= slots.size():
		return {}
	var item := slots[index]
	slots[index] = {}
	return item

func swap_slots(first: int, second: int) -> bool:
	if first < 0 or second < 0 or first >= slots.size() or second >= slots.size():
		return false
	var item := slots[first]
	slots[first] = slots[second]
	slots[second] = item
	return true

func first_empty() -> int:
	return slots.find({})

func contains(item_id: String) -> bool:
	for item in slots:
		if not item.is_empty() and item.get("id", "") == item_id:
			return true
	return false

func total_weight() -> float:
	var total := 0.0
	for item in slots:
		if not item.is_empty():
			total += float(item.get("weight", 0.0)) * int(item.get("quantity", 1))
	return total

func export_data() -> Array:
	return slots.duplicate(true)

func import_data(data: Array) -> void:
	var target_size := maxi(capacity, data.size())
	slots.clear()
	for item in data:
		slots.append(item.duplicate(true) if item is Dictionary else {})
	while slots.size() < target_size:
		slots.append({})
	capacity = target_size

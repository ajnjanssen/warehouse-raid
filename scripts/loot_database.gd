extends Node

var ITEMS = preload("res://data/items.tres").records

var TABLES = preload("res://data/tables.tres").records

func make_item(item_id: String, quantity: int = 1) -> Dictionary:
	if not ITEMS.has(item_id):
		push_error("Unknown loot item: %s" % item_id)
		return {}
	var item: Dictionary = ITEMS[item_id].duplicate(true)
	item["id"] = item_id
	item.fir=false
	if item.type=="loose":
		item.rounds=preload("res://scripts/armory.gd").capacity(item_id.replace("loose_","ammo_"))
	if item.type=="weapon":
		item.mods=["device"]
		item.rounds=preload("res://data/ammo.tres").records[item_id][3]
	item["quantity"] = maxi(quantity, 1)
	return item

func roll_container(container_type: String, rng: RandomNumberGenerator) -> Array[Dictionary]:
	if not TABLES.has(container_type):
		push_error("Unknown loot table: %s" % container_type)
		return []
	var table: Array = TABLES[container_type]
	var result: Array[Dictionary] = []
	var count := rng.randi_range(1, 3)
	for _i in count:
		var entry: Dictionary = _weighted_entry(table, rng)
		var item := make_item(entry.id, rng.randi_range(entry.min, entry.max))
		if not item.is_empty():
			item.fir=true
			result.append(item)
	return result

func _weighted_entry(table: Array, rng: RandomNumberGenerator) -> Dictionary:
	var total_weight := 0.0
	for entry in table:
		total_weight += float(entry.weight)
	var roll := rng.randf_range(0.0, total_weight)
	for entry in table:
		roll -= float(entry.weight)
		if roll <= 0.0:
			return entry
	return table.back()

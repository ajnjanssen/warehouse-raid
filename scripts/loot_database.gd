extends Node

const ITEMS := {
	"ammo_556": {"name": "5.56x45 ammunition", "type": "ammunition", "weight": 0.4, "price": 160},
	"bandage": {"name": "Field bandage", "type": "medical", "weight": 0.2, "price": 480},
	"medkit": {"name": "Trauma kit", "type": "medical", "weight": 0.8, "price": 1450},
	"splint": {"name": "Aluminum splint", "type": "medical", "weight": 0.4, "price": 620},
	"wire_spool": {"name": "Copper wire spool", "type": "barter", "weight": 1.1, "price": 780},
	"radio": {"name": "Field radio", "type": "barter", "weight": 1.6, "price": 2200},
	"weapon_part": {"name": "Rifle bolt assembly", "type": "weapon_part", "weight": 0.7, "price": 1900},
	"quest_manifest": {"name": "Dispatch Manifest", "type": "quest", "weight": 0.1, "price": 0},
	"quest_medical_case": {"name": "Sealed Medical Case", "type": "quest", "weight": 1.2, "price": 0},
	"quest_tool_crate": {"name": "Marked Tool Crate", "type": "quest", "weight": 2.0, "price": 0},
}

const TABLES := {
	"duffle": [
		{"id": "bandage", "weight": 30, "min": 1, "max": 2},
		{"id": "ammo_556", "weight": 28, "min": 1, "max": 2},
		{"id": "wire_spool", "weight": 25, "min": 1, "max": 1},
		{"id": "medkit", "weight": 12, "min": 1, "max": 1},
		{"id": "radio", "weight": 5, "min": 1, "max": 1},
	],
	"weapon_crate": [
		{"id": "ammo_556", "weight": 45, "min": 1, "max": 3},
		{"id": "weapon_part", "weight": 30, "min": 1, "max": 1},
		{"id": "radio", "weight": 8, "min": 1, "max": 1},
		{"id": "bandage", "weight": 17, "min": 1, "max": 1},
	],
	"toolbox": [
		{"id": "wire_spool", "weight": 40, "min": 1, "max": 2},
		{"id": "weapon_part", "weight": 30, "min": 1, "max": 1},
		{"id": "radio", "weight": 10, "min": 1, "max": 1},
		{"id": "ammo_556", "weight": 20, "min": 1, "max": 1},
	],
	"filing_cabinet": [
		{"id": "wire_spool", "weight": 34, "min": 1, "max": 1},
		{"id": "bandage", "weight": 24, "min": 1, "max": 1},
		{"id": "radio", "weight": 10, "min": 1, "max": 1},
		{"id": "ammo_556", "weight": 32, "min": 1, "max": 2},
	],
	"scav_body": [
		{"id": "ammo_556", "weight": 35, "min": 1, "max": 2},
		{"id": "bandage", "weight": 25, "min": 1, "max": 1},
		{"id": "weapon_part", "weight": 18, "min": 1, "max": 1},
		{"id": "radio", "weight": 7, "min": 1, "max": 1},
		{"id": "wire_spool", "weight": 15, "min": 1, "max": 1},
	],
}

func make_item(item_id: String, quantity: int = 1) -> Dictionary:
	if not ITEMS.has(item_id):
		push_error("Unknown loot item: %s" % item_id)
		return {}
	var item: Dictionary = ITEMS[item_id].duplicate(true)
	item["id"] = item_id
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

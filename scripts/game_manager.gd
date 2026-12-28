extends Node

const LOADOUTS := {
	"Rifleman": {
		"health": 100.0,
		"mag": 30,
		"reserve": 60,
		"armor_rating": 0.08,
		"speed": 1.0,
		"damage": 34.0,
		"fire_interval": 0.1,
		"pellets": 1,
		"spread": 0.012,
		"range": 920.0,
		"sound": "rifle",
		"weapon": "5.56 carbine",
		"armor": "Class II plate carrier",
		"rig": "8-slot tactical chest rig",
		"medical": "Field bandage",
	},
	"Scout": {
		"health": 85.0,
		"mag": 24,
		"reserve": 72,
		"armor_rating": 0.0,
		"speed": 1.12,
		"damage": 25.0,
		"fire_interval": 0.14,
		"pellets": 1,
		"spread": 0.009,
		"range": 760.0,
		"sound": "rifle",
		"weapon": "Compact 9mm carbine",
		"armor": "Soft armor vest",
		"rig": "8-slot light rig",
		"medical": "Small first-aid kit",
	},
	"Breacher": {
		"health": 125.0,
		"mag": 20,
		"reserve": 40,
		"armor_rating": 0.18,
		"speed": 0.9,
		"damage": 12.0,
		"fire_interval": 0.72,
		"pellets": 7,
		"spread": 0.22,
		"range": 540.0,
		"sound": "shotgun",
		"weapon": "12-gauge shotgun",
		"armor": "Heavy plate carrier",
		"rig": "8-slot utility rig",
		"medical": "Trauma dressing",
	},
}

const QUESTS := [
	{
		"id": "manifest",
		"name": "Missing Manifest",
		"trader": "Quartermaster Hale",
		"description": "Recover the dispatch manifest from the warehouse offices.",
		"item_name": "Dispatch Manifest",
		"item_id": "quest_manifest",
		"reward": 4500,
	},
	{
		"id": "medical_case",
		"name": "Cold Storage",
		"trader": "Medic Varga",
		"description": "Find the sealed medical case in the storage wing.",
		"item_name": "Sealed Medical Case",
		"item_id": "quest_medical_case",
		"reward": 5200,
	},
	{
		"id": "tool_crate",
		"name": "Cut the Supply Line",
		"trader": "Quartermaster Hale",
		"description": "Locate the marked tool crate among the freight pallets.",
		"item_name": "Marked Tool Crate",
		"item_id": "quest_tool_crate",
		"reward": 3800,
	},
]

const TRADERS := [
	{
		"id": "quartermaster",
		"name": "Quartermaster Hale",
		"role": "Warehouse Quartermaster",
		"portrait": "H",
		"greeting": "Keep your paperwork dry and your rifle cleaner than the floor.",
		"district": "The west loading lanes are watched. The old records room is less obvious.",
		"supplies": "I move ammunition, parts and whatever the freight crews leave behind.",
		"stock": ["ammo_556", "weapon_part", "wire_spool", "radio"],
	},
	{
		"id": "medic",
		"name": "Medic Varga",
		"role": "Field Medic",
		"portrait": "V",
		"greeting": "Sit down if you are bleeding. If you are not, tell me what you need.",
		"district": "Cold storage lost power three nights ago. The medical case should still be sealed.",
		"supplies": "Bandages stop bleeding. A trauma kit can restore condition; a splint will not heal a wound.",
		"stock": ["bandage", "medkit", "splint"],
	},
	{
		"id": "fixer",
		"name": "Fixer Rook",
		"role": "Independent Broker",
		"portrait": "R",
		"greeting": "I trade in quiet exits, clean radios and useful information.",
		"district": "The canal gate sticks unless you approach from the service corridor.",
		"supplies": "Bring back intact radios and wire. I pay better for things that still work.",
		"stock": ["radio", "wire_spool", "weapon_part", "ammo_556"],
	},
]

const STATIONS := {
	"workbench": {"name": "Workbench", "description": "Repack ammunition and maintain field equipment.", "upgrade_cost": 3200},
	"med_station": {"name": "Medical Station", "description": "Prepare basic trauma supplies.", "upgrade_cost": 2800},
	"intel_desk": {"name": "Intelligence Desk", "description": "Map reports and contract leads.", "upgrade_cost": 4200},
}

var selected_loadout := "Rifleman"
var accepted_quests: Array[String] = []
var completed_quests: Array[String] = []
var collected_items: Dictionary = {}
var raid_inventory: InventoryModel
var stash: InventoryModel
var prepared_inventory: InventoryModel
var money := 12000
var reputation: Dictionary = {"Quartermaster Hale": 0.0, "Medic Varga": 0.0, "Fixer Rook": 0.0}
var station_levels: Dictionary = {"workbench": 0, "med_station": 0, "intel_desk": 0}

func _ready() -> void:
	raid_inventory = InventoryModel.new(24)
	stash = InventoryModel.new(48)
	prepared_inventory = InventoryModel.new(8)
	_load_state()

func get_loadout() -> Dictionary:
	return LOADOUTS[selected_loadout]

func get_quests() -> Array:
	return QUESTS

func get_traders() -> Array:
	return TRADERS

func get_trader(trader_id: String) -> Dictionary:
	for trader in TRADERS:
		if trader.id == trader_id:
			return trader
	return {}

func get_quest(quest_id: String) -> Dictionary:
	for quest in QUESTS:
		if quest.id == quest_id:
			return quest
	return {}

func accept_quest(quest_id: String) -> void:
	if get_quest(quest_id).is_empty():
		return
	if not accepted_quests.has(quest_id) and not completed_quests.has(quest_id):
		accepted_quests.append(quest_id)
		save_state()

func is_quest_accepted(quest_id: String) -> bool:
	return accepted_quests.has(quest_id) or completed_quests.has(quest_id)

func is_quest_completed(quest_id: String) -> bool:
	return completed_quests.has(quest_id)

func active_quests() -> Array[String]:
	var active: Array[String] = []
	for quest_id in accepted_quests:
		if not completed_quests.has(quest_id):
			active.append(quest_id)
	return active

func collect_quest_item(quest_id: String) -> bool:
	if active_quests().has(quest_id):
		var quest: Dictionary = get_quest(quest_id)
		if not has_quest_item(quest_id):
			var slot: int = raid_inventory.add_item(LootDatabase.make_item(quest.item_id))
			if slot < 0:
				return false
			collected_items[quest_id] = true
			return true
	return false

func has_collected(quest_id: String) -> bool:
	return has_quest_item(quest_id)

func has_quest_item(quest_id: String) -> bool:
	var quest: Dictionary = get_quest(quest_id)
	if quest.is_empty():
		return false
	return raid_inventory.contains(quest.item_id) or stash.contains(quest.item_id)

func reset_raid() -> void:
	collected_items.clear()
	raid_inventory = InventoryModel.new(24)
	raid_inventory.add_item(LootDatabase.make_item("bandage"))
	raid_inventory.add_item(LootDatabase.make_item(
		"ammo_556", int(ceil(float(get_loadout().reserve) / 30.0))
	))
	var secure_slot := 20
	for slot in prepared_inventory.slots.size():
		var item: Dictionary = prepared_inventory.get_item(slot)
		if item.is_empty():
			continue
		if item.get("type", "") == "quest":
			while secure_slot < raid_inventory.slots.size() and not raid_inventory.get_item(secure_slot).is_empty():
				secure_slot += 1
			if secure_slot < raid_inventory.slots.size():
				raid_inventory.set_item(secure_slot, item)
				secure_slot += 1
			else:
				push_warning("No secured container slot available for %s" % item.name)
		elif raid_inventory.add_item(item) < 0:
			push_warning("No raid inventory slot available for prepared item: %s" % item.name)
	prepared_inventory = InventoryModel.new(8)
	save_state()

func complete_raid() -> void:
	for slot in raid_inventory.slots.size():
		var item: Dictionary = raid_inventory.get_item(slot)
		if item.is_empty():
			continue
		if stash.add_item(item) < 0:
			push_warning("Stash is full; item lost during extraction: %s" % item.name)
	raid_inventory = InventoryModel.new(24)
	save_state()

func fail_raid() -> void:
	for slot in range(20, raid_inventory.slots.size()):
		var secure_item: Dictionary = raid_inventory.remove_item(slot)
		if not secure_item.is_empty() and stash.add_item(secure_item) < 0:
			push_warning("Stash is full; secured item could not be moved: %s" % secure_item.name)
	raid_inventory = InventoryModel.new(24)
	collected_items.clear()
	save_state()

func add_raid_item(item: Dictionary) -> int:
	if item.is_empty():
		return -1
	return raid_inventory.add_item(item)

func prepare_stash_item(stash_slot: int) -> bool:
	var item: Dictionary = stash.get_item(stash_slot)
	if item.is_empty():
		return false
	var prepared_slot := prepared_inventory.add_item(item)
	if prepared_slot < 0:
		return false
	stash.remove_item(stash_slot)
	save_state()
	return true

func swap_raid_slots(first: int, second: int) -> bool:
	return raid_inventory.swap_slots(first, second)

func take_container_item(container: Node, index: int) -> bool:
	if not is_instance_valid(container) or not container.has_method("get_item"):
		return false
	var item: Dictionary = container.get_item(index)
	if item.is_empty():
		return false
	var slot := raid_inventory.add_item(item)
	if slot < 0:
		return false
	container.remove_item(index)
	return true

func take_container_item_to(container: Node, index: int, target_slot: int) -> bool:
	if not is_instance_valid(container) or not container.has_method("get_item"):
		return false
	var item: Dictionary = container.get_item(index)
	if item.is_empty() or not raid_inventory.set_item(target_slot, item):
		return false
	container.remove_item(index)
	return true

func drop_raid_item(index: int, player: Node2D) -> bool:
	if index >= 20:
		return false
	var item: Dictionary = raid_inventory.remove_item(index)
	if item.is_empty():
		return false
	var dropped := Node2D.new()
	dropped.set_script(load("res://scripts/world/ground_item.gd"))
	dropped.setup(item)
	dropped.global_position = player.global_position + Vector2.RIGHT.rotated(player.rotation) * 28.0
	get_tree().current_scene.add_child(dropped)
	return true

func use_medical_item(index: int, player: Node, body_part: String) -> bool:
	var item: Dictionary = raid_inventory.get_item(index)
	if item.is_empty() or item.get("type", "") != "medical" or not bool(player.get("alive")):
		return false
	if not player.has_method("apply_medical"):
		return false
	if not player.apply_medical(item, body_part):
		return false
	raid_inventory.remove_item(index)
	NoiseBus.emit_noise((player as Node2D).global_position, 135.0, &"medical", player.get_instance_id())
	return true

func use_ammunition(index: int, player: Node) -> bool:
	var item: Dictionary = raid_inventory.get_item(index)
	if item.is_empty() or item.get("id", "") != "ammo_556" or not player.has_method("add_reserve"):
		return false
	var packages := int(item.quantity)
	var capacity: int = player.reserve_capacity - player.reserve
	var available := mini(packages * 30, capacity) / 30 * 30
	var loaded: int = player.add_reserve(available)
	if loaded <= 0:
		return false
	if loaded >= packages * 30:
		raid_inventory.remove_item(index)
	else:
		item.quantity = packages - loaded / 30
		raid_inventory.set_item(index, item)
	return true

func turn_in_quest(quest_id: String) -> bool:
	if not active_quests().has(quest_id):
		return false
	var quest: Dictionary = get_quest(quest_id)
	var item_index := -1
	for slot in stash.slots.size():
		if stash.get_item(slot).get("id", "") == quest.item_id:
			item_index = slot
			break
	if item_index < 0:
		for slot in raid_inventory.slots.size():
			if raid_inventory.get_item(slot).get("id", "") == quest.item_id:
				item_index = slot
				raid_inventory.remove_item(slot)
				break
	else:
		stash.remove_item(item_index)
	if item_index < 0:
		return false
	completed_quests.append(quest_id)
	money += int(quest.reward)
	reputation[quest.trader] = float(reputation.get(quest.trader, 0.0)) + 0.15
	save_state()
	return true

func trader_loyalty(trader_name: String) -> int:
	var score := float(reputation.get(trader_name, 0.0))
	return clampi(1 + int(floor(score / 0.2)), 1, 4)

func trader_price(trader_id: String, item_id: String) -> int:
	var trader: Dictionary = get_trader(trader_id)
	if trader.is_empty() or not trader.stock.has(item_id) or not LootDatabase.ITEMS.has(item_id):
		return -1
	var loyalty := trader_loyalty(trader.name)
	var multiplier := 1.0 - float(loyalty - 1) * 0.04
	return maxi(1, int(ceil(float(LootDatabase.ITEMS[item_id].price) * multiplier)))

func buy_from_trader(trader_id: String, item_id: String) -> bool:
	var price := trader_price(trader_id, item_id)
	if price < 0 or money < price:
		return false
	var slot := stash.add_item(LootDatabase.make_item(item_id))
	if slot < 0:
		return false
	money -= price
	save_state()
	return true

func sell_to_trader(trader_id: String, stash_slot: int) -> bool:
	var item: Dictionary = stash.get_item(stash_slot)
	if item.is_empty() or item.get("type", "") == "quest":
		return false
	var trader: Dictionary = get_trader(trader_id)
	if trader.is_empty():
		return false
	var base_price := int(LootDatabase.ITEMS.get(item.id, {}).get("price", 0))
	if base_price <= 0:
		return false
	var payout := maxi(1, int(float(base_price) * (0.45 + float(trader_loyalty(trader.name)) * 0.04)))
	stash.remove_item(stash_slot)
	money += payout * int(item.get("quantity", 1))
	save_state()
	return true

func upgrade_station(station_id: String) -> bool:
	if not STATIONS.has(station_id) or int(station_levels.get(station_id, 0)) >= 2:
		return false
	var cost := int(STATIONS[station_id].upgrade_cost) * (int(station_levels[station_id]) + 1)
	if money < cost:
		return false
	money -= cost
	station_levels[station_id] = int(station_levels[station_id]) + 1
	save_state()
	return true

func craft_item(station_id: String, item_id: String) -> bool:
	if int(station_levels.get(station_id, 0)) < 1:
		return false
	var cost := 0
	var ingredient := ""
	match station_id:
		"workbench":
			if item_id != "ammo_556":
				return false
			cost = 400
			ingredient = "weapon_part"
		"med_station":
			if item_id != "medkit":
				return false
			cost = 650
			ingredient = "bandage"
		_:
			return false
	if money < cost:
		return false
	var ingredient_slot := _find_stash_item(ingredient)
	if ingredient_slot < 0 or stash.first_empty() < 0:
		return false
	stash.remove_item(ingredient_slot)
	stash.add_item(LootDatabase.make_item(item_id))
	money -= cost
	save_state()
	return true

func _find_stash_item(item_id: String) -> int:
	for slot in stash.slots.size():
		if stash.get_item(slot).get("id", "") == item_id:
			return slot
	return -1

func save_state() -> void:
	var config := ConfigFile.new()
	config.set_value("profile", "selected_loadout", selected_loadout)
	config.set_value("profile", "accepted_quests", accepted_quests)
	config.set_value("profile", "completed_quests", completed_quests)
	config.set_value("profile", "money", money)
	config.set_value("profile", "reputation", reputation)
	config.set_value("profile", "station_levels", station_levels)
	config.set_value("profile", "stash", stash.export_data())
	config.set_value("profile", "prepared_inventory", prepared_inventory.export_data())
	var error := config.save("user://warehouse_raid.cfg")
	if error != OK:
		push_error("Could not save player profile: %s" % error_string(error))

func _load_state() -> void:
	var config := ConfigFile.new()
	var error := config.load("user://warehouse_raid.cfg")
	if error == ERR_FILE_NOT_FOUND:
		stash.add_item(LootDatabase.make_item("bandage", 2))
		stash.add_item(LootDatabase.make_item("ammo_556", 2))
		stash.add_item(LootDatabase.make_item("wire_spool"))
		stash.add_item(LootDatabase.make_item("weapon_part"))
		save_state()
		return
	if error != OK:
		push_warning("Could not load player profile: %s" % error_string(error))
		return
	selected_loadout = str(config.get_value("profile", "selected_loadout", selected_loadout))
	if not LOADOUTS.has(selected_loadout):
		selected_loadout = "Rifleman"
	accepted_quests.assign(config.get_value("profile", "accepted_quests", []))
	completed_quests.assign(config.get_value("profile", "completed_quests", []))
	money = int(config.get_value("profile", "money", money))
	reputation.merge(config.get_value("profile", "reputation", {}), true)
	station_levels.merge(config.get_value("profile", "station_levels", {}), true)
	stash.import_data(config.get_value("profile", "stash", []))
	prepared_inventory.import_data(config.get_value("profile", "prepared_inventory", []))

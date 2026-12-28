extends CanvasLayer

class InventoryCell extends PanelContainer:
	signal selected(slot: int)
	var slot_index := -1
	var controller: Node
	var text_label: Label

	func _get_drag_data(_position: Vector2) -> Variant:
		var item: Dictionary = GameManager.raid_inventory.get_item(slot_index)
		if item.is_empty():
			return null
		var preview := Label.new()
		preview.text = item.name
		preview.add_theme_color_override("font_color", Color("e1d6c1"))
		set_drag_preview(preview)
		return {"source": "medical" if item.get("type", "") == "medical" else "inventory", "slot": slot_index}

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		if not data is Dictionary:
			return false
		if data.get("source", "") == "inventory":
			return data.get("slot", -1) != slot_index
		if data.get("source", "") == "container":
			return GameManager.raid_inventory.get_item(slot_index).is_empty()
		return false

	func _drop_data(_position: Vector2, data: Variant) -> void:
		if data.source == "inventory":
			controller._swap_slots(int(data.slot), slot_index)
		else:
			controller._take_container_slot(int(data.slot), slot_index)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			selected.emit(slot_index)

class LootCell extends PanelContainer:
	var container_index := -1
	var controller: Node

	func _get_drag_data(_position: Vector2) -> Variant:
		if controller.active_container == null:
			return null
		var item: Dictionary = controller.active_container.get_item(container_index)
		if item.is_empty():
			return null
		var preview := Label.new()
		preview.text = item.name
		preview.add_theme_color_override("font_color", Color("e1d6c1"))
		set_drag_preview(preview)
		return {"source": "container", "slot": container_index}

	func _can_drop_data(_position: Vector2, _data: Variant) -> bool:
		return false

class BodyPartCell extends PanelContainer:
	var part_name := ""
	var controller: Node
	var text_label: Label

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("source", "") == "medical"

	func _drop_data(_position: Vector2, data: Variant) -> void:
		controller._start_medical(int(data.slot), part_name)

const PANEL_COLOR := Color("171a18")
const TEXT_COLOR := Color("d0cbbb")
const MUTED_COLOR := Color("92938b")
const ACCENT_COLOR := Color("b18448")

var raid: Node
var root_panel: Control
var tabs: TabContainer
var rig_grid: GridContainer
var backpack_grid: GridContainer
var secure_grid: GridContainer
var loot_grid: GridContainer
var loot_column: VBoxContainer
var health_list: VBoxContainer
var task_list: VBoxContainer
var selected_part := "Thorax"
var selected_inventory_slot := -1
var active_container: Node
var status_label: Label
var cells: Array[InventoryCell] = []
var health_cells: Array[BodyPartCell] = []
var medical_busy := false

func _ready() -> void:
	layer = 120
	_build_ui()

func setup(host: Node) -> void:
	raid = host

func is_open() -> bool:
	return root_panel != null and root_panel.visible

func toggle_inventory() -> void:
	if is_open():
		close_inventory()
	else:
		open_inventory()

func open_inventory() -> void:
	root_panel.visible = true
	raid.inventory_open = true
	active_container = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()

func close_inventory() -> void:
	root_panel.visible = false
	raid.inventory_open = false
	active_container = null
	selected_inventory_slot = -1

func show_loot(container: Node) -> void:
	active_container = container
	root_panel.visible = true
	raid.inventory_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tabs.current_tab = 0
	_refresh()

func _build_ui() -> void:
	root_panel = Control.new()
	root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root_panel.visible = false
	add_child(root_panel)

	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.03, 0.028, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_panel.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-540, -315)
	panel.size = Vector2(1080, 630)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = Color("55544b")
	style.set_border_width_all(1)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	root_panel.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "FIELD INVENTORY  /  TAB TO CLOSE"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", TEXT_COLOR)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "CLOSE"
	close.pressed.connect(close_inventory)
	header.add_child(close)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(tabs)
	_build_gear_tab()
	_build_health_tab()
	_build_tasks_tab()
	status_label = Label.new()
	status_label.add_theme_color_override("font_color", MUTED_COLOR)
	layout.add_child(status_label)

func _build_gear_tab() -> void:
	var content := VBoxContainer.new()
	content.name = "Gear"
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	content.add_child(columns)

	var carried := VBoxContainer.new()
	carried.custom_minimum_size = Vector2(500, 0)
	columns.add_child(carried)
	carried.add_child(_section_label("CARRIED GEAR  /  DRAG TO REARRANGE"))
	carried.add_child(_section_label("RIG  /  8 SLOTS"))
	rig_grid = _new_grid(4)
	carried.add_child(rig_grid)
	carried.add_child(_section_label("BACKPACK  /  12 SLOTS"))
	backpack_grid = _new_grid(4)
	carried.add_child(backpack_grid)
	carried.add_child(_section_label("SECURED CONTAINER  /  4 SAFE SLOTS"))
	secure_grid = _new_grid(4)
	carried.add_child(secure_grid)
	var actions := HBoxContainer.new()
	carried.add_child(actions)
	var drop := Button.new()
	drop.text = "DROP SELECTED"
	drop.pressed.connect(_drop_selected)
	actions.add_child(drop)
	var part_picker := OptionButton.new()
	for part in ["Head", "Thorax", "Stomach", "Left Arm", "Right Arm", "Left Leg", "Right Leg"]:
		part_picker.add_item(part)
	part_picker.item_selected.connect(func(index: int) -> void: selected_part = part_picker.get_item_text(index))
	part_picker.custom_minimum_size = Vector2(130, 0)
	actions.add_child(part_picker)
	var use := Button.new()
	use.text = "USE MEDICAL"
	use.pressed.connect(_use_selected_medical)
	actions.add_child(use)
	var load_ammo := Button.new()
	load_ammo.text = "LOAD AMMO"
	load_ammo.pressed.connect(_load_selected_ammo)
	actions.add_child(load_ammo)

	loot_column = VBoxContainer.new()
	loot_column.custom_minimum_size = Vector2(500, 0)
	columns.add_child(loot_column)
	var loot_title := _section_label("SEARCHED CONTAINER")
	loot_column.add_child(loot_title)
	loot_grid = GridContainer.new()
	loot_grid.columns = 1
	loot_grid.add_theme_constant_override("h_separation", 6)
	loot_grid.add_theme_constant_override("v_separation", 6)
	loot_column.add_child(loot_grid)
	tabs.add_child(content)
	_build_inventory_cells()

func _build_health_tab() -> void:
	var content := VBoxContainer.new()
	content.name = "Health"
	content.add_child(_section_label("BODY CONDITION"))
	health_list = VBoxContainer.new()
	health_list.add_theme_constant_override("separation", 7)
	content.add_child(health_list)
	var explanation := Label.new()
	explanation.text = "Bleeding drains health over time. Bandages stop bleeding; a splint treats fractures; trauma kits restore health."
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.add_theme_color_override("font_color", MUTED_COLOR)
	content.add_child(explanation)
	tabs.add_child(content)

func _build_tasks_tab() -> void:
	var content := VBoxContainer.new()
	content.name = "Tasks"
	content.add_child(_section_label("ACTIVE CONTRACTS"))
	task_list = VBoxContainer.new()
	task_list.add_theme_constant_override("separation", 10)
	content.add_child(task_list)
	tabs.add_child(content)

func _section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", ACCENT_COLOR)
	return label

func _new_grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	return grid

func _build_inventory_cells() -> void:
	for grid in [rig_grid, backpack_grid, secure_grid]:
		for child in grid.get_children():
			child.queue_free()
	cells.clear()
	for index in GameManager.raid_inventory.slots.size():
		var cell := InventoryCell.new()
		cell.slot_index = index
		cell.controller = self
		cell.custom_minimum_size = Vector2(73, 52)
		cell.selected.connect(_select_slot)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("252824")
		style.border_color = Color("484941")
		style.set_border_width_all(1)
		style.set_content_margin_all(4)
		cell.add_theme_stylebox_override("panel", style)
		cell.text_label = Label.new()
		cell.text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(cell.text_label)
		if index < 8:
			rig_grid.add_child(cell)
		elif index < 20:
			backpack_grid.add_child(cell)
		else:
			secure_grid.add_child(cell)
		cells.append(cell)

func _refresh() -> void:
	_build_inventory_cells()
	for index in cells.size():
		var item: Dictionary = GameManager.raid_inventory.get_item(index)
		cells[index].text_label.text = "%s\nx%d" % [item.name, item.quantity] if not item.is_empty() else str(index + 1)
	if loot_grid != null:
		_refresh_loot()
		_refresh_health()
		_refresh_tasks()
	if status_label != null:
		var player := get_tree().get_first_node_in_group("player")
		if player != null:
			status_label.text = "MAG %d / %d   RESERVE %d   |   LOAD %.1f kg   /   24 SLOTS" % [
				player.mag, player.mag_capacity, player.reserve, GameManager.raid_inventory.total_weight(),
			]
		else:
			status_label.text = "Load: %.1f kg   /   24 slots" % GameManager.raid_inventory.total_weight()

func _refresh_loot() -> void:
	for child in loot_grid.get_children():
		child.queue_free()
	if active_container == null or not is_instance_valid(active_container):
		var label := Label.new()
		label.text = "No container open."
		label.add_theme_color_override("font_color", MUTED_COLOR)
		loot_grid.add_child(label)
		return
	var container_title := Label.new()
	container_title.text = active_container.display_name
	container_title.add_theme_color_override("font_color", TEXT_COLOR)
	loot_grid.add_child(container_title)
	for index in active_container.contents.size():
		var item: Dictionary = active_container.get_item(index)
		var row := HBoxContainer.new()
		var cell := LootCell.new()
		cell.container_index = index
		cell.controller = self
		cell.custom_minimum_size = Vector2(280, 46)
		var cell_style := StyleBoxFlat.new()
		cell_style.bg_color = Color("252824")
		cell_style.border_color = Color("484941")
		cell_style.set_border_width_all(1)
		cell_style.set_content_margin_all(4)
		cell.add_theme_stylebox_override("panel", cell_style)
		var label := Label.new()
		label.text = "%s  x%d" % [item.name, item.quantity]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(label)
		row.add_child(cell)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_color_override("font_color", TEXT_COLOR)
		var take := Button.new()
		take.text = "TAKE"
		take.pressed.connect(_take_loot.bind(index))
		row.add_child(take)
		loot_grid.add_child(row)
	if active_container.contents.is_empty():
		var empty := Label.new()
		empty.text = "Container searched empty."
		empty.add_theme_color_override("font_color", MUTED_COLOR)
		loot_grid.add_child(empty)

func _refresh_health() -> void:
	for child in health_list.get_children():
		child.queue_free()
	health_cells.clear()
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	for part in player.body_parts:
		var injury: String = player.injuries.get(part, "No injury")
		var cell := BodyPartCell.new()
		cell.part_name = part
		cell.controller = self
		cell.custom_minimum_size = Vector2(400, 34)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("252824")
		style.border_color = Color("484941")
		style.set_border_width_all(1)
		style.set_content_margin_all(4)
		cell.add_theme_stylebox_override("panel", style)
		cell.text_label = Label.new()
		cell.text_label.text = "%-12s  %3d%%   %s    DROP MED HERE" % [
			part, int(player.body_parts[part]), injury,
		]
		cell.text_label.add_theme_color_override("font_color", Color("bd8068") if injury != "No injury" else TEXT_COLOR)
		cell.text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(cell.text_label)
		health_list.add_child(cell)
		health_cells.append(cell)
	var total := Label.new()
	total.text = "Overall condition: %d / %d" % [int(player.health), int(player.max_health)]
	total.add_theme_color_override("font_color", MUTED_COLOR)
	health_list.add_child(total)

func _refresh_tasks() -> void:
	for child in task_list.get_children():
		child.queue_free()
	for quest_id in GameManager.accepted_quests:
		var quest: Dictionary = GameManager.get_quest(quest_id)
		var label := Label.new()
		var secured := GameManager.raid_inventory.contains(quest.item_id)
		var task_status := "COMPLETED" if GameManager.is_quest_completed(quest_id) \
			else ("ITEM IN RAID INVENTORY" if secured else "SEARCH THE WAREHOUSE")
		label.text = "%s  —  %s" % [quest.name, task_status]
		label.add_theme_color_override("font_color", Color("9baf83") if secured else TEXT_COLOR)
		task_list.add_child(label)
		var details := Label.new()
		details.text = quest.description
		details.add_theme_color_override("font_color", MUTED_COLOR)
		task_list.add_child(details)

func _select_slot(index: int) -> void:
	selected_inventory_slot = index
	status_label.text = "Selected slot %d" % (index + 1)

func _swap_slots(first: int, second: int) -> void:
	GameManager.swap_raid_slots(first, second)
	_refresh()

func _take_loot(index: int) -> void:
	if active_container != null and GameManager.take_container_item(active_container, index):
		status_label.text = "Item transferred to rig."
	else:
		status_label.text = "No free rig slot."
	_refresh()

func _take_container_slot(container_slot: int, inventory_slot: int) -> void:
	if active_container != null and GameManager.take_container_item_to(active_container, container_slot, inventory_slot):
		status_label.text = "Item transferred to selected slot."
	else:
		status_label.text = "That slot is occupied or the transfer failed."
	_refresh()

func _drop_selected() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if selected_inventory_slot >= 0 and player != null and GameManager.drop_raid_item(selected_inventory_slot, player):
		selected_inventory_slot = -1
		status_label.text = "Item dropped to the floor."
	elif selected_inventory_slot >= 20:
		status_label.text = "Items in the secured container cannot be dropped."
	else:
		status_label.text = "Select an item before dropping."
	_refresh()

func _use_selected_medical() -> void:
	_start_medical(selected_inventory_slot, selected_part)

func _start_medical(slot: int, part: String) -> void:
	if medical_busy:
		return
	var item: Dictionary = GameManager.raid_inventory.get_item(slot)
	if item.is_empty() or item.get("type", "") != "medical":
		status_label.text = "Drag a medical item onto a body part."
		return
	medical_busy = true
	status_label.text = "Treating %s — hold position." % part
	await get_tree().create_timer(2.4).timeout
	medical_busy = false
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and GameManager.use_medical_item(slot, player, part):
		status_label.text = "Medical item applied to %s." % part
	else:
		status_label.text = "Treatment failed; the item was not consumed."
	_refresh()

func _load_selected_ammo() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if selected_inventory_slot >= 0 and player != null \
		and GameManager.use_ammunition(selected_inventory_slot, player):
		status_label.text = "Ammunition loaded into reserve."
	else:
		status_label.text = "No ammunition package selected or reserve is full."
	_refresh()

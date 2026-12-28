extends Control

const RAID_SCENE := "res://scenes/raid.tscn"
const TEXT_COLOR := Color("d0cbbb")
const MUTED_COLOR := Color("8c9088")
const ACCENT_COLOR := Color("b18448")
const PortraitScript = preload("res://scripts/ui/trader_portrait.gd")

var page_root: VBoxContainer
var money_label: Label
var message_label: Label
var selected_trader_id := "quartermaster"
var trader_topic := "talk"
var dialogue_response := ""

func _ready() -> void:
	_build_shell()
	_show_character()

func _build_shell() -> void:
	var background := ColorRect.new()
	background.color = Color("101311")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "WAREHOUSE RAID"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", TEXT_COLOR)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	money_label = Label.new()
	money_label.add_theme_font_size_override("font_size", 18)
	money_label.add_theme_color_override("font_color", ACCENT_COLOR)
	header.add_child(money_label)
	_update_money()

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	layout.add_child(body)

	var navigation := VBoxContainer.new()
	navigation.custom_minimum_size = Vector2(205, 0)
	navigation.add_theme_constant_override("separation", 8)
	body.add_child(navigation)
	navigation.add_child(_section_label("OPERATIONS"))
	_add_navigation(navigation, "CHARACTER / GEAR", _show_character)
	_add_navigation(navigation, "HIDEOUT", _show_hideout)
	_add_navigation(navigation, "TRADERS", _show_traders)
	_add_navigation(navigation, "CONTRACTS", _show_contracts)
	var hint := Label.new()
	hint.text = "Select a field kit, prepare supplies, and choose a contract before deploying."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", MUTED_COLOR)
	navigation.add_child(hint)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("171a18")
	style.border_color = Color("44463f")
	style.set_border_width_all(1)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	body.add_child(panel)
	page_root = VBoxContainer.new()
	page_root.add_theme_constant_override("separation", 14)
	panel.add_child(page_root)

	var footer := HBoxContainer.new()
	layout.add_child(footer)
	message_label = Label.new()
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.add_theme_color_override("font_color", MUTED_COLOR)
	footer.add_child(message_label)
	var deploy := Button.new()
	deploy.text = "DEPLOY TO WAREHOUSE"
	deploy.custom_minimum_size = Vector2(250, 48)
	deploy.add_theme_color_override("font_color", Color("f0e5d0"))
	deploy.add_theme_stylebox_override("normal", _button_style(ACCENT_COLOR))
	deploy.pressed.connect(_deploy)
	footer.add_child(deploy)

func _add_navigation(parent: VBoxContainer, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(190, 42)
	button.pressed.connect(action)
	parent.add_child(button)

func _clear_page() -> void:
	for child in page_root.get_children():
		child.queue_free()

func _show_character() -> void:
	_clear_page()
	page_root.add_child(_section_label("CHARACTER  /  FIELD EQUIPMENT"))
	var loadout_row := HBoxContainer.new()
	page_root.add_child(loadout_row)
	var loadout_label := _body_label()
	loadout_label.text = "Starting kit"
	loadout_label.custom_minimum_size.x = 150
	loadout_row.add_child(loadout_label)
	var picker := OptionButton.new()
	for loadout_name in GameManager.LOADOUTS.keys():
		picker.add_item(loadout_name)
	picker.select(GameManager.LOADOUTS.keys().find(GameManager.selected_loadout))
	picker.item_selected.connect(_on_loadout_selected)
	loadout_row.add_child(picker)

	var kit: Dictionary = GameManager.get_loadout()
	var equipped := _body_label()
	equipped.text = "WEAPON SLOT  %s\nARMOR SLOT  %s\nRIG  %s  /  8 slots\nBACKPACK  Canvas field pack  /  12 slots\nSECURED CONTAINER  4 slots\nMEDICAL  %s" % [
		kit.weapon, kit.armor, kit.rig, kit.medical,
	]
	page_root.add_child(equipped)
	var prepared_names := PackedStringArray()
	for item in GameManager.prepared_inventory.slots:
		if not item.is_empty():
			prepared_names.append("%s x%d" % [item.name, item.quantity])
	page_root.add_child(_body_label("PACKED FOR NEXT RAID: %s" % (
		", ".join(prepared_names) if not prepared_names.is_empty() else "none"
	)))
	page_root.add_child(_section_label("STASH  /  %d SLOTS" % GameManager.stash.slots.size()))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_root.add_child(scroll)
	var stash_grid := GridContainer.new()
	stash_grid.columns = 6
	stash_grid.add_theme_constant_override("h_separation", 5)
	stash_grid.add_theme_constant_override("v_separation", 5)
	scroll.add_child(stash_grid)
	for slot in GameManager.stash.slots.size():
		var item: Dictionary = GameManager.stash.get_item(slot)
		var cell := Button.new()
		cell.custom_minimum_size = Vector2(108, 40)
		cell.text = "%s  x%d" % [item.name, item.quantity] if not item.is_empty() else "—"
		cell.tooltip_text = "Stash slot %d" % (slot + 1)
		cell.disabled = item.is_empty()
		if not item.is_empty():
			cell.tooltip_text = "Click to pack %s into your next raid." % item.name
			cell.pressed.connect(_pack_item.bind(slot))
		stash_grid.add_child(cell)
	var secured_items := PackedStringArray()
	for quest in GameManager.get_quests():
		if GameManager.stash.contains(quest.item_id):
			secured_items.append(quest.item_name)
	page_root.add_child(_body_label("SECURED: %s" % (", ".join(secured_items) if not secured_items.is_empty() else "empty")))

func _show_hideout() -> void:
	_clear_page()
	page_root.add_child(_section_label("HIDEOUT  /  SAFEHOUSE"))
	page_root.add_child(_body_label("A quiet place to recover, maintain equipment and prepare for the next deployment."))
	for station_id in GameManager.STATIONS:
		var station: Dictionary = GameManager.STATIONS[station_id]
		var row := HBoxContainer.new()
		page_root.add_child(row)
		var description := _body_label()
		description.text = "%s  /  LEVEL %d\n%s" % [
			station.name, int(GameManager.station_levels[station_id]), station.description,
		]
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)
		var upgrade := Button.new()
		upgrade.text = "UPGRADE  %d" % (int(station.upgrade_cost) * (int(GameManager.station_levels[station_id]) + 1))
		upgrade.disabled = int(GameManager.station_levels[station_id]) >= 2
		upgrade.pressed.connect(_upgrade_station.bind(station_id))
		row.add_child(upgrade)
		if station_id == "workbench":
			var craft_ammo := Button.new()
			craft_ammo.text = "CRAFT AMMO"
			craft_ammo.disabled = int(GameManager.station_levels[station_id]) < 1
			craft_ammo.pressed.connect(_craft.bind(station_id, "ammo_556"))
			row.add_child(craft_ammo)
		elif station_id == "med_station":
			var craft_med := Button.new()
			craft_med.text = "CRAFT TRAUMA KIT"
			craft_med.disabled = int(GameManager.station_levels[station_id]) < 1
			craft_med.pressed.connect(_craft.bind(station_id, "medkit"))
			row.add_child(craft_med)

func _show_traders() -> void:
	_clear_page()
	var trader: Dictionary = GameManager.get_trader(selected_trader_id)
	if trader.is_empty():
		selected_trader_id = "quartermaster"
		trader = GameManager.get_trader(selected_trader_id)
	page_root.add_child(_section_label("TRADER NETWORK"))
	var selector := OptionButton.new()
	for entry in GameManager.get_traders():
		selector.add_item(entry.name)
		selector.set_item_metadata(selector.item_count - 1, entry.id)
	for index in selector.item_count:
		if selector.get_item_metadata(index) == selected_trader_id:
			selector.select(index)
	selector.item_selected.connect(_on_trader_selected.bind(selector))
	page_root.add_child(selector)

	var profile_row := HBoxContainer.new()
	profile_row.add_theme_constant_override("separation", 16)
	page_root.add_child(profile_row)
	var portrait := Control.new()
	portrait.set_script(PortraitScript)
	portrait.trader_id = selected_trader_id
	portrait.custom_minimum_size = Vector2(100, 120)
	profile_row.add_child(portrait)
	var details := VBoxContainer.new()
	profile_row.add_child(details)
	details.add_child(_body_label(trader.name))
	details.add_child(_body_label(trader.role))
	details.add_child(_body_label("LOYALTY LEVEL %d   /   REP %.2f" % [
		GameManager.trader_loyalty(trader.name), float(GameManager.reputation.get(trader.name, 0.0)),
	]))

	var topics := HBoxContainer.new()
	for topic in ["talk", "work", "trade", "turn_in"]:
		var topic_button := Button.new()
		topic_button.text = topic.replace("_", " ").to_upper()
		topic_button.pressed.connect(_select_topic.bind(topic))
		topics.add_child(topic_button)
	page_root.add_child(topics)
	var divider := HSeparator.new()
	page_root.add_child(divider)
	match trader_topic:
		"work":
			_build_trader_work(trader)
		"trade":
			_build_trader_trade(trader)
		"turn_in":
			_build_trader_turn_in(trader)
		_:
			_build_dialogue(trader)
	_update_money()

func _build_dialogue(trader: Dictionary) -> void:
	var line: String = dialogue_response if not dialogue_response.is_empty() else trader.greeting
	page_root.add_child(_body_label(line))
	if dialogue_response.is_empty():
		var questions := HBoxContainer.new()
		var district := Button.new()
		district.text = "ASK ABOUT THE DISTRICT"
		district.pressed.connect(_dialogue_answer.bind("district"))
		questions.add_child(district)
		var supplies := Button.new()
		supplies.text = "ASK ABOUT SUPPLIES"
		supplies.pressed.connect(_dialogue_answer.bind("supplies"))
		questions.add_child(supplies)
		page_root.add_child(questions)
	else:
		var follow_up := Button.new()
		follow_up.text = "BACK TO CONVERSATION"
		follow_up.pressed.connect(_reset_dialogue)
		page_root.add_child(follow_up)
		var work := Button.new()
		work.text = "ASK ABOUT CONTRACTS"
		work.pressed.connect(_select_topic.bind("work"))
		page_root.add_child(work)

func _build_trader_work(trader: Dictionary) -> void:
	page_root.add_child(_body_label("Current work from %s" % trader.name))
	for quest in GameManager.get_quests():
		if quest.trader != trader.name:
			continue
		var row := HBoxContainer.new()
		page_root.add_child(row)
		var description := _body_label("%s\n%s" % [quest.name, quest.description])
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)
		var quest_id: String = quest.id
		var action := Button.new()
		if GameManager.is_quest_completed(quest_id):
			action.text = "COMPLETE"
			action.disabled = true
		elif GameManager.is_quest_accepted(quest_id):
			action.text = "ACCEPTED"
			action.disabled = true
		else:
			action.text = "ACCEPT CONTRACT"
			action.pressed.connect(_accept_quest.bind(quest_id))
		row.add_child(action)

func _build_trader_turn_in(trader: Dictionary) -> void:
	page_root.add_child(_body_label("Turn in secured contract items to receive payment and reputation."))
	for quest in GameManager.get_quests():
		if quest.trader != trader.name or not GameManager.active_quests().has(quest.id):
			continue
		var row := HBoxContainer.new()
		page_root.add_child(row)
		var description := _body_label("%s  /  %s" % [
			quest.name, "ITEM SECURED" if GameManager.has_quest_item(quest.id) else "ITEM NOT SECURED",
		])
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)
		var turn_in := Button.new()
		turn_in.text = "TURN IN  +%d" % int(quest.reward)
		turn_in.disabled = not GameManager.stash.contains(quest.item_id)
		turn_in.pressed.connect(_turn_in_quest.bind(quest.id))
		row.add_child(turn_in)

func _build_trader_trade(trader: Dictionary) -> void:
	page_root.add_child(_body_label("BUY / SELL  —  prices improve with trader loyalty."))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_root.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	rows.add_child(_section_label("AVAILABLE STOCK"))
	for item_id in trader.stock:
		var item: Dictionary = LootDatabase.ITEMS[item_id]
		var row := HBoxContainer.new()
		rows.add_child(row)
		var description := _body_label("%s  /  %.1f kg" % [item.name, float(item.weight)])
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)
		var price := GameManager.trader_price(selected_trader_id, item_id)
		var buy := Button.new()
		buy.text = "BUY  %d" % price
		buy.disabled = GameManager.money < price or GameManager.stash.first_empty() < 0
		buy.pressed.connect(_buy_item.bind(item_id))
		row.add_child(buy)
	rows.add_child(_section_label("SELL FROM STASH"))
	for slot in GameManager.stash.slots.size():
		var held: Dictionary = GameManager.stash.get_item(slot)
		if held.is_empty() or held.get("type", "") == "quest":
			continue
		var item_id: String = held.id
		var sell_row := HBoxContainer.new()
		rows.add_child(sell_row)
		var sell_label := _body_label("%s  x%d" % [held.name, held.quantity])
		sell_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell_row.add_child(sell_label)
		var value := int(float(LootDatabase.ITEMS[item_id].price) * (
			0.45 + float(GameManager.trader_loyalty(trader.name)) * 0.04
		))
		var sell := Button.new()
		sell.text = "SELL  %d" % value
		sell.pressed.connect(_sell_item.bind(slot))
		sell_row.add_child(sell)

func _show_contracts() -> void:
	_clear_page()
	page_root.add_child(_section_label("CONTRACT LOG"))
	for quest in GameManager.get_quests():
		var row := VBoxContainer.new()
		page_root.add_child(row)
		var status := "COMPLETED" if GameManager.is_quest_completed(quest.id) \
			else ("ACCEPTED" if GameManager.is_quest_accepted(quest.id) else "AVAILABLE")
		row.add_child(_body_label("%s  /  %s" % [quest.name, status]))
		row.add_child(_body_label("%s  —  %s" % [quest.trader, quest.description]))
		if GameManager.has_quest_item(quest.id) and not GameManager.is_quest_completed(quest.id):
			row.add_child(_body_label("SECURED ITEM: %s — visit %s to turn it in." % [quest.item_name, quest.trader]))

func _on_loadout_selected(index: int) -> void:
	GameManager.selected_loadout = GameManager.LOADOUTS.keys()[index]
	GameManager.save_state()
	_show_character()

func _on_trader_selected(index: int, selector: OptionButton) -> void:
	selected_trader_id = str(selector.get_item_metadata(index))
	trader_topic = "talk"
	dialogue_response = ""
	_show_traders()

func _select_topic(topic: String) -> void:
	trader_topic = topic
	dialogue_response = ""
	_show_traders()

func _dialogue_answer(topic: String) -> void:
	var trader: Dictionary = GameManager.get_trader(selected_trader_id)
	dialogue_response = trader.get(topic, trader.greeting)
	_show_traders()

func _reset_dialogue() -> void:
	dialogue_response = ""
	_show_traders()

func _accept_quest(quest_id: String) -> void:
	GameManager.accept_quest(quest_id)
	message_label.text = "Contract accepted. Its marked objective can now spawn in the raid."
	_show_traders()

func _turn_in_quest(quest_id: String) -> void:
	if GameManager.turn_in_quest(quest_id):
		message_label.text = "Contract complete. Payment and trader reputation received."
	else:
		message_label.text = "The secured quest item is not in your stash."
	_show_traders()

func _buy_item(item_id: String) -> void:
	message_label.text = "Purchase complete." if GameManager.buy_from_trader(selected_trader_id, item_id) else "Insufficient funds or stash space."
	_show_traders()

func _sell_item(slot: int) -> void:
	message_label.text = "Item sold." if GameManager.sell_to_trader(selected_trader_id, slot) else "This item cannot be sold here."
	_show_traders()

func _pack_item(slot: int) -> void:
	message_label.text = "Item packed for the next raid." if GameManager.prepare_stash_item(slot) else "Packed supplies are full."
	_show_character()

func _upgrade_station(station_id: String) -> void:
	message_label.text = "Station upgraded." if GameManager.upgrade_station(station_id) else "Not enough currency or station already at maximum level."
	_show_hideout()
	_update_money()

func _craft(station_id: String, item_id: String) -> void:
	message_label.text = "Crafting complete." if GameManager.craft_item(station_id, item_id) else "Station level, materials, stash space, or currency is insufficient."
	_show_hideout()
	_update_money()

func _deploy() -> void:
	GameManager.reset_raid()
	var error := get_tree().change_scene_to_file(RAID_SCENE)
	if error != OK:
		push_error("Could not start raid scene: %s" % error_string(error))

func _update_money() -> void:
	money_label.text = "ROUBLES  %s" % _format_money(GameManager.money)

func _format_money(value: int) -> String:
	var text := str(value)
	var result := ""
	while text.length() > 3:
		result = " " + text.substr(text.length() - 3) + result
		text = text.substr(0, text.length() - 3)
	return text + result

func _section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", ACCENT_COLOR)
	return label

func _body_label(text: String = "") -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_content_margin_all(10)
	return style

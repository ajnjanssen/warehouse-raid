extends Control

const RAID_SCENE := "res://scenes/raid_3d.tscn"
const TEXT_COLOR := Color("d0cbbb")
const MUTED_COLOR := Color("8c9088")
const ACCENT_COLOR := Color("b18448")
const FieldArt=preload("res://scripts/ui/field_art.gd")

var page_root: VBoxContainer
var money_label: Label
var message_label: Label
var selected_trader_id := "quartermaster"
var trader_topic := "trade"
var dialogue_response := ""

var equipment := preload("res://scripts/field_grid.gd").new()
var location := OptionButton.new()
var mode:=OptionButton.new()
var staging:CanvasLayer
var phase:Label
var progress:ProgressBar
var station_id:="workbench"
var deliveries:Button
var refresh_time:=0.0
var deploy:=Button.new()
var supply:=Button.new()
var trade_scroll:=0
var current_page:=""
var job_filter:=0
const Armory=preload("res://scripts/armory.gd")
const Grid=preload("res://scripts/field_grid.gd")

func _ready() -> void:
	add_child(equipment)
	equipment.setup(self,true)
	NetworkManager.notice.connect(_notice)
	theme=FieldArt.skin()
	_build_shell()
	_build_stage()
	_show_character()
	if "--traders" in OS.get_cmdline_user_args():
		_show_traders()
	elif "--map" in OS.get_cmdline_user_args():
		_show_contracts()
	elif "--equipment" in OS.get_cmdline_user_args():
		_equip()
	if not NetworkManager.last_practice.is_empty():
		message_label.text=NetworkManager.last_practice
		NetworkManager.last_practice=""
	elif not GameManager.raid_report.is_empty():
		_show_report()
		if NetworkManager.just_finished:
			NetworkManager.just_finished=false
			if GameManager.raid_report.result=="EXTRACTED":
				AudioManager.confirm("extract")
			_debrief()
	elif GameManager.first_issue:
		message_label.text="Field kit issued. Spare weapons and ammunition are in your stash."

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
	title.text = "WAREHOUSE   /   RAID"
	title.add_theme_font_size_override("font_size", 26)
	title.modulate=Color("f7c37a")
	title.add_theme_color_override("font_color", TEXT_COLOR)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	money_label = Label.new()
	money_label.add_theme_font_size_override("font_size", 18)
	money_label.add_theme_color_override("font_color", ACCENT_COLOR)
	var settings:=Button.new()
	settings.text="  AUDIO & EFFECTS  "
	settings.custom_minimum_size.x=168
	settings.pressed.connect(_settings)
	header.add_child(settings)
	header.add_theme_constant_override("separation",19)
	header.add_child(money_label)
	_update_money()

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	layout.add_child(body)

	var navigation := VBoxContainer.new()
	navigation.custom_minimum_size = Vector2(205, 0)
	navigation.add_theme_constant_override("separation", 3)
	body.add_child(navigation)
	navigation.add_child(_section_label("01   /   PREPARE"))
	_add_navigation(navigation,"Character",_show_character)
	_add_navigation(navigation,"Stash & equipment",_equip)
	_add_navigation(navigation,"Armoury",_gunsmith)
	_add_navigation(navigation,"Traders",_show_traders)
	_add_navigation(navigation,"Map & contracts",_show_contracts)
	_add_navigation(navigation,"Hideout",_show_hideout)
	if not GameManager.raid_report.is_empty():
		_add_navigation(navigation,"Last raid",_debrief)
	_add_navigation(navigation,"Field guide",_guide)
	navigation.add_child(HSeparator.new())
	navigation.add_child(_section_label("02   /   DEPLOY"))
	_add_navigation(navigation,"World & co-op",_session)
	location.add_item("East exit   /   Freight")
	location.add_item("West exit   /   Intake")
	location.custom_minimum_size.y=34
	navigation.add_child(location)
	location.item_selected.connect(func(_i):
		if current_page=="contracts":
			_show_contracts())
	mode.add_item("Live raid")
	mode.add_item("Practice   /   with AI")
	mode.add_item("Practice   /   no AI")
	mode.custom_minimum_size.y=34
	mode.tooltip_text="Solo practice keeps your loadout intact. No loot or progress is saved."
	mode.item_selected.connect(_mode_changed)
	navigation.add_child(mode)
	var hint:=_body_label("J opens your map. Hold the green exit for 4s.")
	hint.custom_minimum_size.x=185
	hint.modulate=Color("abb2a0")
	navigation.add_child(hint)
	supply.custom_minimum_size.y=40
	supply.pressed.connect(_supply)
	navigation.add_child(supply)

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
	message_label.clip_text=true
	message_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	message_label.add_theme_color_override("font_color",Color("d8c49c"))
	deploy.text = "DEPLOY TO WAREHOUSE"
	deploy.custom_minimum_size = Vector2(250, 48)
	deploy.add_theme_color_override("font_color", Color("141510"))
	deploy.add_theme_stylebox_override("normal", _button_style(ACCENT_COLOR))
	deploy.pressed.connect(_deploy)
	footer.add_child(deploy)

func _add_navigation(parent: VBoxContainer, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(190, 32)
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size",16)
	button.pressed.connect(action)
	parent.add_child(button)

func _clear_page() -> void:
	AudioManager.monitor=false
	current_page=""
	for child in page_root.get_children():
		page_root.remove_child(child)
		child.queue_free()
	_refresh_deploy()

func _mode_changed(_index:int):
	_refresh_deploy()
	message_label.text="Solo practice. You keep your gear and leave all loot behind." if mode.selected else "Live raid. Your pouch, armband and scabbard survive death."

func _refresh_deploy():
	mode.disabled=not multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	if mode.disabled:
		mode.select(0)
	var ready:=Armory.select(GameManager.prepared_inventory.slots,GameManager.selected_loadout)>=0
	deploy.text=("DEPLOY TO WAREHOUSE" if multiplayer.is_server() else "READY UP") if ready else "PREPARE LOADOUT"
	if mode.selected and ready:
		deploy.text="START PRACTICE"
	supply.text="REQUEST RECOVERY KIT" if GameManager.recovery_available() else "QUICK OUTFIT"
	supply.tooltip_text="Equip a usable weapon, armor, matching ammunition and medical supplies from storage."

func _supply():
	if GameManager.recovery_available():
		NetworkManager.mirror("recover")
		message_label.text=GameManager.recover()
	else:
		NetworkManager.mirror("prepare")
		message_label.text=GameManager.prepare_kit("")
	_show_character()

func _choose_weapon(id:String):
	NetworkManager.mirror("prepare",id)
	message_label.text=GameManager.prepare_kit(id)
	_show_character()

func _show_character() -> void:
	_clear_page()
	current_page="character"
	var layout:=HBoxContainer.new()
	layout.size_flags_vertical=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",20)
	page_root.add_child(layout)
	var cover:=TextureRect.new()
	cover.texture=load("res://assets/cover.png")
	cover.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.custom_minimum_size.x=clampf(get_viewport_rect().size.x*.232,215,390)
	layout.add_child(cover)
	var stack:=VBoxContainer.new()
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",8)
	layout.add_child(stack)
	var gear:=GameManager.prepared_inventory.slots
	var active:=Armory.select(gear,GameManager.selected_loadout)
	var head:=HBoxContainer.new()
	stack.add_child(head)
	var title:=_section_label("FIELD KIT    /    %.1f kg"%GameManager.prepared_inventory.total_weight())
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var edit:=Button.new()
	edit.text="EDIT GEAR   ›"
	edit.custom_minimum_size.y=30
	edit.pressed.connect(_equip)
	head.add_child(edit)
	var weapons:=HBoxContainer.new()
	stack.add_child(weapons)
	for key in ["Rifleman","K47","Scout","Breacher","Sidearm"]:
		var id:String=key
		var carried:=Armory.select(gear,id,false)
		var held:bool=carried>=0 and gear[carried].id==id
		var ready:bool=held and active==carried
		var weapon:=Button.new()
		weapon.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		weapon.custom_minimum_size=Vector2(95,86)
		var item:=LootDatabase.make_item(id)
		weapon.text=item.name
		weapon.add_theme_font_size_override("font_size",13)
		FieldArt.decorate(weapon,item,61)
		weapon.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		weapon.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		weapon.tooltip_text="Equip %s and pack matching ammunition"%item.name
		if ready:
			weapon.add_theme_stylebox_override("normal",_button_style(Color("514128")))
			weapon.add_theme_color_override("font_color",Color("ffe0a2"))
		elif not held and not GameManager.stash.contains(id) and not GameManager.prepared_inventory.contains(id):
			weapon.disabled=true
			weapon.tooltip_text="Buy from Quartermaster Hale"
		weapon.pressed.connect(_choose_weapon.bind(id))
		weapons.add_child(weapon)
	var summary:=_body_label()
	if active<0:
		summary.text="No ready weapon. Use "+supply.text.to_lower()+" before deploying."
		summary.modulate=Color("ffb690")
	else:
		var w:=gear[active]
		summary.text="%s   /   %d loaded   ·   %d spare   ·   %s"%[w.name,Armory.count(w),Armory.reserve(gear,w),Armory.AMMO_NAMES[Armory.specs[w.id][0]]]
	stack.add_child(summary)
	var outfit:=HBoxContainer.new()
	stack.add_child(outfit)
	for i in [26,27,28,29]:
		var tile:=_tile(gear[i],52)
		tile.text=Grid.SLOTS[i-24]
		tile.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		tile.add_theme_font_size_override("font_size",12)
		outfit.add_child(tile)
	stack.add_child(_section_label("ON PERSON"))
	var supplies:=HBoxContainer.new()
	stack.add_child(supplies)
	var packed:=0
	for item in gear.slice(0,24):
		if not item.is_empty():
			packed+=1
			if packed<=7:
				supplies.add_child(_tile(item,52))
	if packed==0:
		supplies.add_child(_body_label("No supplies packed"))
	elif packed>7:
		var more:=Button.new()
		more.text="+%d"%(packed-7)
		more.pressed.connect(_equip)
		supplies.add_child(more)
	stack.add_child(_section_label("STASH    /    RESERVES"))
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	var stash:=GridContainer.new()
	stash.columns=6
	stash.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(stash)
	for category in ["weapon","ammunition","key","mod","loose","empty_mag","ear","band","mask","eyes","melee","medical","armor","helmet","pack","rig","ordnance","quest","weapon_part","barter"]:
		for item in GameManager.stash.slots:
			if item.get("type","")==category:
				var entry:=_tile(item,64)
				if category=="weapon":
					entry.pressed.disconnect(_equip)
					entry.pressed.connect(_choose_weapon.bind(item.id))
					entry.tooltip_text+="\nClick to equip and pack ammunition"
				stash.add_child(entry)
	if stash.get_child_count()==0:
		stash.add_child(_section_label("EMPTY"))

func _tile(item:Dictionary,side:int)->Button:
	var tile:=Button.new()
	tile.custom_minimum_size=Vector2(side,side)
	tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not item.is_empty():
		tile.text=str(Armory.count(item)) if item.type=="ammunition" else ("×%s"%int(item.quantity) if item.quantity>1 else "")
		FieldArt.decorate(tile,item,side-8)
		tile.tooltip_text=Armory.description(item)
	tile.pressed.connect(_equip)
	return tile

func _settings():
	_clear_page()
	current_page="settings"
	page_root.add_child(_section_label("AUDIO & EFFECTS    /    PERSONAL SETTINGS"))
	var song:=Label.new()
	song.text="WAREHOUSE    /    Raid mix    ·    00:43" if AudioManager.options.file=="res://assets/audio/raid.ogg" else AudioManager.options.file.get_file()
	song.clip_text=true
	page_root.add_child(song)
	var choices:=HBoxContainer.new()
	page_root.add_child(choices)
	var pick:=Button.new()
	pick.text="CHOOSE LOCAL TRACK"
	pick.custom_minimum_size=Vector2(220,38)
	choices.add_child(pick)
	var listen:=Button.new()
	listen.text="PREVIEW"
	listen.toggle_mode=true
	listen.disabled=not AudioManager.score.stream
	listen.custom_minimum_size.x=140
	choices.add_child(listen)
	listen.toggled.connect(func(on):
		AudioManager.monitor=on
		listen.text="STOP" if on else "PREVIEW")
	var reset:=Button.new()
	reset.text="RESTORE RAID MIX"
	reset.custom_minimum_size.x=168
	reset.pressed.connect(func():
		if AudioManager.load_music("res://assets/audio/raid.ogg"):
			AudioManager.persist()
			_settings())
	choices.add_child(reset)
	var dialog:=FileDialog.new()
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters=PackedStringArray(["*.mp3,*.wav,*.ogg ; Music"])
	dialog.title="Choose your raid music"
	page_root.add_child(dialog)
	pick.pressed.connect(func():dialog.popup_centered_ratio(.72))
	dialog.file_selected.connect(func(path):
		if AudioManager.load_music(path):
			AudioManager.persist()
			song.text=path.get_file()
			listen.disabled=false
			listen.button_pressed=true
			message_label.text="Selected on this device. Keep the file in its current location."
		else:
			message_label.text="Cannot load this recording. Choose a valid MP3, WAV or Ogg Vorbis file.")
	page_root.add_child(_body_label("Raid music loops and dips automatically for footsteps, warnings and gunfire. Press M in a raid to mute it."))
	for setting in ["music","shake"]:
		var row:=HBoxContainer.new()
		page_root.add_child(row)
		var title:=_section_label("RAID MUSIC" if setting=="music" else "CAMERA SHAKE")
		title.custom_minimum_size.x=198
		row.add_child(title)
		var slider:=HSlider.new()
		slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.y=34
		slider.value=roundf(AudioManager.options[setting]*100)
		row.add_child(slider)
		var pct:=Label.new()
		pct.custom_minimum_size.x=60
		pct.text="%d%%"%int(slider.value)
		row.add_child(pct)
		slider.value_changed.connect(func(value):
			AudioManager.options[setting]=value*.01
			pct.text="%d%%"%int(value)
			AudioManager.persist())
	var numbers:=CheckButton.new()
	numbers.text="Show damage, hit location and critical hits"
	numbers.button_pressed=AudioManager.options.numbers
	numbers.toggled.connect(func(on):AudioManager.options.numbers=on;AudioManager.persist())
	page_root.add_child(numbers)
	page_root.add_child(HSeparator.new())
	page_root.add_child(_section_label("IDENTIFY A THREAT    /    PLAY A WARNING"))
	var alerts:=HBoxContainer.new()
	page_root.add_child(alerts)
	for role in ["Scav","PMC","Raider","Guard","Boss"]:
		var sample:=Button.new()
		sample.text=role.to_upper()
		sample.custom_minimum_size=Vector2(112,38)
		sample.pressed.connect(func():
			AudioManager.duck(.8)
			var voice:=AudioStreamPlayer.new()
			add_child(voice)
			voice.stream=AudioManager.alert_clips[role]
			voice.volume_db=-6
			voice.finished.connect(voice.queue_free)
			voice.play())
		alerts.add_child(sample)
	page_root.add_child(_body_label("Red means wounded. A black limb with a cross has zero health. Open Health with H and drag medicine onto the body."))

func _session():
	_clear_page()
	page_root.add_child(_section_label("LOCAL WORLD    /    "+SaveManager.folder.trim_suffix("/").get_file()))
	var world:=LineEdit.new()
	world.placeholder_text="World name"
	world.text=SaveManager.folder.trim_suffix("/").get_file()
	page_root.add_child(world)
	var load_button:=Button.new()
	load_button.text="LOAD OR CREATE WORLD"
	load_button.custom_minimum_size.y=38
	load_button.pressed.connect(func():
		if multiplayer.multiplayer_peer is OfflineMultiplayerPeer and world.text.is_valid_identifier():
			GameManager.select_world(world.text)
			_update_money()
			message_label.text="Selected "+world.text
			_show_character()
		else:
			message_label.text="Disconnect first and enter a name without spaces.")
	page_root.add_child(load_button)
	page_root.add_child(_section_label("CO-OP    /    UDP 27840"))
	page_root.add_child(_body_label("Host a world or join with its IP address. The guest readies up before the host deploys."))
	var ip:=LineEdit.new()
	ip.placeholder_text="Host IP address"
	page_root.add_child(ip)
	var row:=HBoxContainer.new()
	page_root.add_child(row)
	for action in ["HOST","JOIN","DISCONNECT"]:
		var b:=Button.new()
		b.text=action
		b.custom_minimum_size=Vector2(150,40)
		b.pressed.connect(func():
			if action=="DISCONNECT":
				NetworkManager.leave()
			elif action=="HOST":
				NetworkManager.connect_world("")
			elif not ip.text.strip_edges().is_empty():
				NetworkManager.connect_world(ip.text.strip_edges()))
		row.add_child(b)

func _guide():
	_clear_page()
	page_root.add_child(_section_label("FIELD GUIDE   /   WAREHOUSE"))
	for line in [
		"01    PREPARE    •    Select a weapon and customise it in Armoury. Start The Last Shift in Map & contracts. Press J in raid to see the map and your objectives. Use F at the marked panels.",
		"02    MOVE    •    You enter in the southwest. North is up. WASD moves, Shift sprints, Ctrl or C crouches, Q / E leans. Hold right mouse to aim.",
		"03    ENGAGE    •    Left mouse fires. B switches auto / semi. Empty weapons reload automatically. R reloads early, Shift + R drops the old load, Alt + R checks it. G throws a grenade.",
		"04    CLOSE QUARTERS    •    V or middle mouse instantly drops a nearby enemy, even mid-reload. Arcs show the direction of footsteps, alerts and shots. Chain kills within six seconds for bonus XP.",
		"05    SEARCH    •    Scroll for actions and press F. Space breaches timber. T toggles the light, L the laser. Tab opens gear. Ctrl + click transfers. H opens health. M toggles music.",
		"06    TREAT    •    Drag supplies to a limb or use 4–9. Bandages stop light bleeding, tourniquets stop heavy bleeding and splints treat fractures. A trauma kit restores health.",
		"07    LEAVE    •    Stand still at the selected green exit for four seconds. The pouch, armband and scabbard stay with you on death. Check Hideout for insurance returns."]:
		page_root.add_child(_body_label(line))

func _show_report():
	var r:=GameManager.raid_report
	message_label.text="%s     /     %d kills     ·     %d shots     ·     %d items secured"%[r.result,r.kills,r.shots,r.secured]

func _debrief():
	_clear_page()
	var r:=GameManager.raid_report
	page_root.add_child(_section_label(r.result+"    /    %d m %02d s    /    +%d XP    ·    %d total"%[int(r.get("seconds",0))/60,int(r.get("seconds",0))%60,int(r.get("xp",0)),GameManager.xp]))
	var summary:="%d shots    /    %d kills    /    %d items secured"%[r.shots,r.kills,r.secured]
	if r.get("chain",0)>1:
		summary+="    /    %d× best chain    ·    +%d bonus XP"%[r.chain,r.chain_xp]
	page_root.add_child(_body_label(summary))
	var columns:=HBoxContainer.new()
	columns.size_flags_vertical=Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",36)
	page_root.add_child(columns)
	var left:=VBoxContainer.new()
	columns.add_child(left)
	left.custom_minimum_size.x=268
	left.add_child(_section_label("DAMAGE RECEIVED"))
	var parts=preload("res://scripts/player_3d.gd").PARTS
	var damage:Array=r.get("damage",[0,0,0,0,0,0,0])
	for k in 7:
		left.add_child(_body_label("%s     /     %d"%[parts[k],damage[k]]))
		var bar:=ProgressBar.new()
		bar.value=damage[k]
		bar.show_percentage=false
		bar.custom_minimum_size.y=7
		left.add_child(bar)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",11)
	scroll.add_child(list)
	if r.get("cause","")!="":
		list.add_child(_section_label("FATAL HIT"))
		list.add_child(_body_label(r.cause))
	if not r.get("orders",[]).is_empty():
		list.add_child(_section_label("FIELD ORDERS"))
		for line in r.orders:
			list.add_child(_body_label(line))
	var contacts:=[]
	for faction in r.get("hits",{}):
		contacts.append("%s × %d"%[faction,r.hits[faction]])
	var standings:=[]
	for trader in GameManager.TRADERS:
		standings.append("%s  %.2f"%[trader.name,r.get("rep",{}).get(trader.name,0)])
	for group in [["HITS BY FACTION",contacts],["FOUND IN RAID",r.get("found",[])],["INSURANCE   /   COLLECT AT HIDEOUT",r.get("insured",[])],["REPUTATION",standings]]:
		list.add_child(_section_label(group[0]))
		list.add_child(_body_label("   ·   ".join(group[1]) if not group[1].is_empty() else "None"))
	var back:=Button.new()
	back.text="RETURN TO CHARACTER"
	back.custom_minimum_size.y=37
	back.pressed.connect(_show_character)
	page_root.add_child(back)

func _choose_station(id:String):
	station_id=id
	_show_hideout()

func _show_hideout():
	_clear_page()
	current_page="hideout"
	var station:Dictionary=GameManager.STATIONS[station_id]
	var tier:int=GameManager.station_levels.get(station_id,0)
	var gen:int=GameManager.station_levels.get("generator",0)
	var solar:bool=GameManager.station_levels.get("solar",0)>0
	var source:="SOLAR   /   ONLINE" if solar else ("GENERATOR    /    LEVEL %d"%gen if gen else "EMERGENCY POWER")
	page_root.add_child(_section_label("HIDEOUT     /     "+source))
	var row:=HBoxContainer.new()
	row.size_flags_vertical=Control.SIZE_EXPAND_FILL
	page_root.add_child(row)
	var tabs:=VBoxContainer.new()
	tabs.custom_minimum_size.x=197
	row.add_child(tabs)
	for id in GameManager.STATIONS:
		var tab:=Button.new()
		tab.text="  "+GameManager.STATIONS[id].name.to_upper()+"    "+str(int(GameManager.station_levels.get(id,0)))+("/1" if id=="solar" else "/3")
		tab.alignment=HORIZONTAL_ALIGNMENT_LEFT
		tab.size_flags_vertical=Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y=30
		if id==station_id:
			tab.add_theme_stylebox_override("normal",_button_style(Color("514128")))
		tab.pressed.connect(_choose_station.bind(id))
		tabs.add_child(tab)
	var room:=preload("res://scripts/ui/safehouse.gd").new()
	if station_id in ["generator","salvage","solar"]:
		room.IDs=["generator","salvage","solar"]
	room.active=room.IDs.find(station_id)
	room.selected.connect(_choose_station)
	room.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(room)
	page_root.add_child(_body_label(station.description))
	var plan:=GameManager.station_plan(station_id)
	if not plan.is_empty() and plan.list!="":
		var req:=_body_label("NEXT    /    "+plan.list)
		req.modulate=Color("acd7b1") if plan.ready else Color("efbc82")
		page_root.add_child(req)
	var bar:=HBoxContainer.new()
	page_root.add_child(bar)
	var upgrade:=Button.new()
	upgrade.text="FULLY BUILT" if plan.is_empty() else "BUILD   LV %d    /    %d"%[plan.next,plan.cost]
	upgrade.disabled=plan.is_empty() or not plan.ready
	upgrade.pressed.connect(_upgrade_station.bind(station_id))
	bar.add_child(upgrade)
	if GameManager.RECIPES.has(station_id):
		var recipes:=OptionButton.new()
		var make:=Button.new()
		make.text="CRAFT"
		var keys:Array=GameManager.RECIPES[station_id].keys()
		for key in keys:
			var r:=GameManager.recipe(station_id,key)
			recipes.add_item("L%d   %s   /   %s + %d   ·   %ds"%[r.tier,LootDatabase.ITEMS[key].name,LootDatabase.ITEMS[r.input].name,r.cost,r.delay])
		recipes.item_selected.connect(func(n):make.disabled=not GameManager.recipe(station_id,keys[n]).ready)
		make.disabled=not GameManager.recipe(station_id,keys[0]).ready
		make.pressed.connect(func():_craft(station_id,keys[recipes.selected]))
		bar.add_child(recipes)
		bar.add_child(make)
	deliveries=Button.new()
	deliveries.pressed.connect(_collect)
	bar.add_child(deliveries)
	for b in bar.get_children():
		b.custom_minimum_size.y=37
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_refresh_jobs()

func _refresh_jobs():
	var due:=INF
	for task in GameManager.jobs+GameManager.returns:
		due=minf(due,task.end-Time.get_unix_time_from_system())
	deliveries.disabled=due>0
	deliveries.text="NO DELIVERIES" if due==INF else ("COLLECT DELIVERY" if due<=0 else "DELIVERY   %ds"%ceili(due))

func _collect():
	NetworkManager.mirror("collect")
	message_label.text="Delivered to stash    /    %d"%GameManager.collect_jobs()
	_show_hideout()

func _show_traders() -> void:
	_clear_page()
	current_page="traders"
	var trader:=GameManager.get_trader(selected_trader_id)
	var roster:=HBoxContainer.new()
	roster.add_theme_constant_override("separation",10)
	page_root.add_child(roster)
	for entry in GameManager.get_traders():
		var b:=Button.new()
		b.text=entry.name+"\nLoyalty %d   ·   Rep %.2f"%[GameManager.trader_loyalty(entry.name),GameManager.reputation.get(entry.name,0)]
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size=Vector2(210,86)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.icon=FieldArt.icon(entry.id)
		b.expand_icon=true
		b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width",74)
		b.add_theme_constant_override("h_separation",12)
		b.tooltip_text=entry.role
		if entry.id==selected_trader_id:
			b.add_theme_stylebox_override("normal",_button_style(Color("514128")))
			b.add_theme_color_override("font_color",Color("ffe1ad"))
		b.pressed.connect(_pick_trader.bind(entry.id))
		roster.add_child(b)
	var tabs:=HBoxContainer.new()
	page_root.add_child(tabs)
	var titles:={"trade":"BUY","sell":"SELL","work":"CONTRACTS","turn_in":"TURN IN","talk":"TALK"}
	for key in titles:
		var b:=Button.new()
		b.text=titles[key]
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size=Vector2(106,37)
		b.pressed.connect(_select_topic.bind(key))
		if key==trader_topic:
			b.add_theme_stylebox_override("normal",_button_style(Color("786039")))
		tabs.add_child(b)
	page_root.add_child(HSeparator.new())
	match trader_topic:
		"work":_build_trader_work(trader)
		"turn_in":_build_trader_turn_in(trader)
		"trade","sell":_build_trader_trade(trader)
		_:_build_dialogue(trader)
	_update_money()

func _pick_trader(id:String):
	selected_trader_id=id
	dialogue_response=""
	trade_scroll=0
	_show_traders()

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

func _build_trader_work(trader:Dictionary):
	_job_list(page_root,trader.name,false)

func _build_trader_turn_in(trader:Dictionary):
	_job_list(page_root,trader.name,true)

func _job_list(parent:Control,who:String,turn:bool):
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",7)
	scroll.add_child(list)
	var p:=GameManager.profile()
	var chapter:=""
	for q in GameManager.QUESTS:
		var active:bool=q.id in p.active and q.id not in p.done
		if (who!="" and q.trader!=who) or (turn and not active):
			continue
		var story:bool=q.get("story",false)
		if who=="" and ((job_filter==1 and not story) or (job_filter==2 and story) or (job_filter==3 and not active)):
			continue
		var heading:="THE LAST SHIFT    /    STORY" if story else "SIDE CONTRACTS"
		if chapter!=heading:
			chapter=heading
			list.add_child(_section_label(heading))
		var done:bool=q.id in p.done
		var unlocked:=GameManager.unlocked(q)
		var ready:bool=active and GameManager.has_quest_item(q.id)
		var line:=HBoxContainer.new()
		list.add_child(line)
		var title:=_body_label(q.name+"    ·    "+_format_money(q.reward))
		title.add_theme_font_size_override("font_size",16)
		title.modulate=Color("f6ce8b") if unlocked else Color("939887")
		line.add_child(title)
		var btn:=Button.new()
		btn.custom_minimum_size=Vector2(101,30)
		btn.text="COMPLETE" if done else ("LOCKED" if not unlocked else ("TURN IN" if ready else ("ACTIVE" if active else "ACCEPT")))
		btn.disabled=done or not unlocked or (active and not ready)
		btn.pressed.connect(_contract_action.bind(q,active))
		line.add_child(btn)
		if done and story:
			var entry:=_body_label("LOG   /   "+GameManager.Shift.EVIDENCE[q.id][1])
			entry.modulate=Color("acc3af")
			list.add_child(entry)
		if unlocked and not done:
			list.add_child(_body_label((q.trader+"   /   " if who=="" else "")+q.description))
			if story:
				var reward:=_body_label("+   "+LootDatabase.ITEMS[GameManager.Shift.EVIDENCE[q.id][0]].name+" on completion")
				reward.modulate=Color("afbb97")
				list.add_child(reward)
			if active:
				var goal:=_body_label("›   "+GameManager.Shift.goal(p,q))
				goal.modulate=Color("8fd3ac") if ready else Color("ffd584")
				list.add_child(goal)
		list.add_child(HSeparator.new())
	if list.get_child_count()==0:
		list.add_child(_body_label("Accept a contract first. Your progress will appear here."))

func _build_trader_trade(trader:Dictionary):
	var buy:=trader_topic=="trade"
	page_root.add_child(_body_label("Purchases go to your stash. Equip guns on Character. Hale includes two spare magazines with a K-47." if buy else "Hale pays more for guns, Varga for medicine and Rook for parts and barter goods."))
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	page_root.add_child(scroll)
	var rows:=GridContainer.new()
	rows.columns=2
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("h_separation",14)
	rows.add_theme_constant_override("v_separation",6)
	scroll.add_child(rows)
	for i in (trader.stock.size() if buy else GameManager.stash.slots.size()):
		var it:Dictionary=LootDatabase.make_item(trader.stock[i]) if buy else GameManager.stash.get_item(i)
		if it.is_empty():
			continue
		var price:int=GameManager.trader_price(trader.id,it.id) if buy else GameManager.sale_value(trader.id,it)
		if price<=0:
			continue
		var card:=PanelContainer.new()
		card.add_theme_stylebox_override("panel",_button_style(Color("202421")))
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rows.add_child(card)
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		card.add_child(row)
		row.add_child(FieldArt.picture(it.id,58))
		var details:=VBoxContainer.new()
		details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		details.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row.add_child(details)
		var name_label:=Label.new()
		name_label.text=it.name+("  ×%d"%it.quantity if it.quantity>1 else "")
		name_label.clip_text=true
		name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.tooltip_text=Armory.description(it)
		details.add_child(name_label)
		var line:=Label.new()
		line.clip_text=true
		line.text="%s   ·   %.1f kg"%[str(it.type).capitalize(),it.weight*it.quantity]
		if it.type=="weapon":
			line.text="%s   ·   %d loaded"%[Armory.AMMO_NAMES[Armory.specs[it.id][0]],Armory.count(it)]
		elif it.type=="ammunition":
			line.text="%d rounds"%Armory.count(it)
		line.modulate=Color("abb2a0")
		line.add_theme_font_size_override("font_size",12)
		details.add_child(line)
		var button:=Button.new()
		button.custom_minimum_size=Vector2(112,38)
		button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		button.text=("BUY   " if buy else "SELL   ")+_format_money(price)
		button.disabled=buy and (price>GameManager.money or Grid.space(GameManager.stash.slots,it,0,GameManager.stash.slots.size())<0)
		if button.disabled:
			button.tooltip_text="Insufficient funds" if price>GameManager.money else "No space for this item"
		button.pressed.connect(_deal.bind(scroll,buy,it.id,i))
		row.add_child(button)
	if rows.get_child_count()==0:
		page_root.add_child(_body_label("No items available to sell. Move equipment to the stash first."))
	scroll.set_deferred("scroll_vertical",trade_scroll)

func _deal(scroll:ScrollContainer,buy:bool,id:String,index:int):
	trade_scroll=scroll.scroll_vertical
	if buy:
		_buy_item(id)
	else:
		_sell_item(index)

func _show_contracts():
	_clear_page()
	current_page="contracts"
	var filters:=HBoxContainer.new()
	page_root.add_child(filters)
	var plant_title:=_section_label("KESTREL WORKS    /    "+("WEST GATE" if location.selected else "EAST GATE"))
	plant_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(plant_title)
	for n in 4:
		var chip:=Button.new()
		chip.text=["ALL","STORY","SIDE JOBS","ACTIVE"][n]
		chip.custom_minimum_size=Vector2(95,29)
		if job_filter==n:
			chip.add_theme_stylebox_override("normal",_button_style(Color("514128")))
		chip.pressed.connect(func():
			job_filter=n
			_show_contracts())
		filters.add_child(chip)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",20)
	row.size_flags_vertical=Control.SIZE_EXPAND_FILL
	page_root.add_child(row)
	var plan:=preload("res://scripts/ui/briefing.gd").new()
	plan.west=location.selected==1
	row.add_child(plan)
	_job_list(row,"",false)
	page_root.add_child(_body_label("J   /   Map and objectives in raid.    F   /   Use a terminal.    Practice leaves your campaign unchanged."))

func _contract_action(quest:Dictionary,active:bool):
	var stay:=current_page=="contracts"
	for trader in GameManager.get_traders():
		if trader.name==quest.trader:
			selected_trader_id=trader.id
	if active:
		_turn_in_quest(quest.id)
	else:
		_accept_quest(quest.id)
	if stay:
		_show_contracts()

func _select_topic(topic: String) -> void:
	trade_scroll=0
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
	if GameManager.is_quest_accepted(quest_id) or not GameManager.unlocked(GameManager.get_quest(quest_id)):
		return
	NetworkManager.mirror("accept",quest_id)
	GameManager.accept_quest(quest_id)
	AudioManager.confirm("accept")
	message_label.text = "Contract accepted. Press J in raid to review your objectives."
	_show_traders()

func _turn_in_quest(quest_id: String) -> void:
	NetworkManager.mirror("turn",quest_id)
	if GameManager.turn_in_quest(quest_id):
		AudioManager.confirm("paid")
		message_label.text = "Contract complete. Payment and trader reputation received."
	else:
		message_label.text = "The contract requirements are incomplete."
	_show_traders()

func _buy_item(item_id: String) -> void:
	NetworkManager.mirror("buy",selected_trader_id,item_id)
	message_label.text = "Purchase complete." if GameManager.buy_from_trader(selected_trader_id, item_id) else "Insufficient funds or stash space."
	_show_traders()

func _sell_item(slot: int) -> void:
	NetworkManager.mirror("sell",selected_trader_id,"",slot)
	message_label.text = "Item sold." if GameManager.sell_to_trader(selected_trader_id, slot) else "This item cannot be sold here."
	_show_traders()

func _pack_item(slot: int) -> void:
	message_label.text = "Item packed for the next raid." if GameManager.prepare_stash_item(slot) else "Packed supplies are full."
	_show_character()

func _upgrade_station(station_id: String) -> void:
	NetworkManager.mirror("upgrade",station_id)
	message_label.text = "Station upgraded." if GameManager.upgrade_station(station_id) else "Not enough currency or station already at maximum level."
	_show_hideout()
	_update_money()

func _craft(station_id: String, item_id: String) -> void:
	NetworkManager.mirror("craft",station_id,item_id)
	message_label.text = "Crafting started. Collect the delivery here." if GameManager.craft_item(station_id, item_id) else "Station level, materials, stash space, or currency is insufficient."
	_show_hideout()
	_update_money()

func _equip():
	equipment.visible=true
	equipment.sync(GameManager.prepared_inventory.slots,GameManager.stash.slots,[],[])

func _input(event):
	if staging and staging.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			NetworkManager.cancel_queue()
			get_viewport().set_input_as_handled()
		return
	if equipment.visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			equipment.exit_grid()
		else:
			equipment.key(event.keycode)

func _notice(message:String):
	message_label.text=message
	_update_money()
	_show_character()

func _deploy() -> void:
	if Armory.select(GameManager.prepared_inventory.slots,GameManager.selected_loadout)<0:
		_supply()
		return
	NetworkManager.launch(location.selected,mode.selected)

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
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_content_margin_all(10)
	return style


func _refresh_equipment():
	_update_money()
	if current_page=="hideout":
		_show_hideout()
	elif current_page=="smith":
		_gunsmith(work_index)
	if equipment.visible:
		_equip()
	_refresh_deploy()

func _build_stage():
	staging=CanvasLayer.new()
	staging.layer=12
	add_child(staging)
	var shade:=ColorRect.new()
	shade.color=Color(.02,.028,.021,.95)
	staging.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var list:=VBoxContainer.new()
	list.custom_minimum_size.x=495
	list.add_theme_constant_override("separation",19)
	center.add_child(list)
	list.add_child(_section_label("WAREHOUSE   /   DEPLOYMENT"))
	phase=Label.new()
	list.add_child(phase)
	progress=ProgressBar.new()
	progress.custom_minimum_size.y=15
	progress.show_percentage=false
	list.add_child(progress)
	var cancel:=Button.new()
	cancel.text="CANCEL    /    RETURN TO EQUIPMENT"
	cancel.custom_minimum_size.y=45
	cancel.pressed.connect(NetworkManager.cancel_queue)
	list.add_child(cancel)
	NetworkManager.stage_changed.connect(_stage)
	_stage()

func _stage():
	staging.visible=NetworkManager.waiting or NetworkManager.staging
	if staging.visible:
		get_viewport().gui_release_focus()
	AudioManager.lobby(not NetworkManager.staging)

func _process(_dt):
	refresh_time-=_dt
	if current_page=="hideout" and refresh_time<=0:
		refresh_time=.3
		_refresh_jobs()
	if not staging or not staging.visible:
		return
	var pct:=1.0-NetworkManager.clock/NetworkManager.STAGE_TIME
	progress.value=0.0 if NetworkManager.waiting else pct*100.0
	var state:="Waiting for host" if NetworkManager.waiting else ("Checking equipment" if pct<.35 else ("Preparing squad and patrols" if pct<.7 else "Synchronizing raid"))
	phase.text=state+"     /     "+("West gate" if NetworkManager.location else "East gate")

var work_index:=-1
var mount:="Muzzle"
var memory_slot:="A"

func _gunsmith(index:=-1):
	_clear_page()
	current_page="smith"
	var top:=HBoxContainer.new()
	page_root.add_child(top)
	top.add_child(_section_label("ARMOURY    /    "))
	var select:=OptionButton.new()
	top.add_child(select)
	select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var gear:=GameManager.prepared_inventory.slots
	var store:=GameManager.stash.slots
	var indices:=[]
	for i in range(gear.size())+range(100,100+store.size()):
		var it:Dictionary=gear[i] if i<100 else store[i-100]
		if it.get("type","")=="weapon":
			select.add_item(("KIT   " if i<100 else "STASH   ")+it.name+"   ·   "+str(Armory.count(it))+" rounds",i)
			indices.append(i)
	if indices.is_empty():
		page_root.add_child(_body_label("No weapon in storage. Visit Hale to buy a receiver."))
		return
	if index<0:
		index=Armory.select(gear,GameManager.selected_loadout,false)
	work_index=index if index in indices else indices[0]
	select.select(indices.find(work_index))
	select.item_selected.connect(func(n):_gunsmith(indices[n]))
	var w:Dictionary=gear[work_index] if work_index<100 else store[work_index-100]
	var choices:=OptionButton.new()
	for name in ["Preset A","Preset B"]:
		choices.add_item(name)
	choices.selected=0 if memory_slot=="A" else 1
	choices.item_selected.connect(func(n):
		memory_slot="A" if n==0 else "B"
		_gunsmith(work_index))
	top.add_child(choices)
	for op in ["save_build","apply_build"]:
		var button:=Button.new()
		button.text="SAVE" if op=="save_build" else "ASSEMBLE"
		var key:String=w.id+"_"+memory_slot
		if op=="apply_build":
			button.disabled=not GameManager.presets.has(key)
			button.tooltip_text="Uses your stash. Missing parts leave your weapon unchanged."
			if not button.disabled:
				var parts:PackedStringArray=[]
				for part in GameManager.presets[key]:
					parts.append(LootDatabase.ITEMS[part].name)
				button.tooltip_text+="\n"+", ".join(parts)
		button.pressed.connect(_smith_order.bind(op,memory_slot))
		top.add_child(button)
	for b in top.get_children():
		b.custom_minimum_size.y=34
	var layout:=HBoxContainer.new()
	layout.size_flags_vertical=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",16)
	page_root.add_child(layout)
	var view:=preload("res://scripts/ui/blueprint.gd").new()
	view.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(view)
	view.setup(w,mount)
	view.choose.connect(func(key):
		mount=key
		_gunsmith(work_index))
	var right:=VBoxContainer.new()
	right.custom_minimum_size.x=227
	right.add_theme_constant_override("separation",7)
	layout.add_child(right)
	right.add_child(_section_label("PERFORMANCE"))
	var stats:=Armory.stats(w)
	var spec:Array=Armory.specs[w.id]
	for row in [["Damage",str(spec[1])+"   ×   "+str(spec[5])],["Ergonomics",str(stats.ergo)],["Recoil","%d%%"%roundi(100*stats.recoil)],["Aimed spread","%d%%"%roundi(stats.accuracy*stats.handling*100)],["Reload","%.2f s"%Armory.reload_seconds(w)],["Weight","%.2f kg"%w.weight]]:
		var line:=HBoxContainer.new()
		right.add_child(line)
		line.add_child(_body_label(row[0]))
		var val:=Label.new()
		val.text=row[1]
		val.modulate=Color("f1cb85")
		line.add_child(val)
	right.add_child(HSeparator.new())
	right.add_child(_section_label(mount.to_upper()+"    /    ROOK"))
	for bit in Armory.SLOTS[mount]:
		var installed:bool=bit in w.mods
		var owned:=GameManager.stash.contains(bit)
		var btn:=Button.new()
		right.add_child(btn)
		btn.text=LootDatabase.ITEMS[bit].name+"   ·   "+("Remove" if installed else ("Fit" if owned else "Buy %d"%GameManager.trader_price("fixer",bit)))
		btn.disabled=not installed and not Armory.supports(w.id,bit)
		btn.custom_minimum_size.y=34
		btn.pressed.connect(_smith_order.bind("mod" if installed or owned else "buy",bit))
		var desc:=_body_label(Armory.EFFECTS[bit])
		desc.add_theme_font_size_override("font_size",13)
		right.add_child(desc)
	page_root.add_child(_body_label("Select a mount to inspect parts. Fitting a replacement returns the old part to storage. Presets are saved per weapon model."))

func _smith_order(op:String,bit:String):
	if op=="buy":
		if GameManager.buy_from_trader("fixer",bit):
			NetworkManager.mirror("buy","fixer",bit)
			message_label.text="Purchased. Choose Fit to install."
		else:
			message_label.text="Check your balance and free space in storage."
	elif GameManager.workshop(op,work_index,bit):
		NetworkManager.mirror(op,bit,"",work_index)
		message_label.text={"mod":"Weapon updated.","save_build":"Saved preset "+memory_slot,"apply_build":"Preset assembled from storage."}[op]
	else:
		message_label.text="Parts missing or incompatible. Check the preset and Rook's stock."
	_update_money()
	_gunsmith(work_index)

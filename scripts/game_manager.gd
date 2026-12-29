extends Node

const Armory=preload("res://scripts/armory.gd")
const Grid=preload("res://scripts/field_grid.gd")
var raid_report:Dictionary={}
var first_issue:=false
var xp:=0
var jobs:Array=[]
var returns:Array=[]

var LOADOUTS = preload("res://data/loadouts.tres").records

const Shift=preload("res://scripts/shift.gd")
var logbook:Dictionary={}
var presets:Dictionary={}
var QUESTS = Shift.catalog()+preload("res://data/quests.tres").entries

var TRADERS = preload("res://data/traders.tres").entries

const STATIONS := {
	"generator":{"name":"Generator","description":"Powers higher tiers. Each level cuts production time by 12%.","upgrade_cost":1500},
	"workbench":{"name":"Workbench","description":"Load 5.56, 7.62 and fabricate suppressors. Higher levels cut costs.","upgrade_cost":2100},
	"med_station":{"name":"Infirmary","description":"Treat supplies in batches. Higher levels unlock tourniquets and splints.","upgrade_cost":1700},
	"intel_desk":{"name":"Intelligence","description":"I marks search areas. II narrows caches. III shows battery lockers on the map.","upgrade_cost":2600},
	"salvage":{"name":"Salvage","description":"Strip electronics for parts. Insurance fees drop 3 percentage points per tier.","upgrade_cost":1900},
	"solar":{"name":"Solar array","description":"Permanent solar power reduces recipe cost by 40% and production time by 25%.","upgrade_cost":7600}
}
# [minimum level, component, roubles]
const RECIPES={
	"workbench":{"ammo_556":[1,"weapon_part",400],"ammo_762":[2,"weapon_part",440],"suppressor":[3,"weapon_part",710]},
	"med_station":{"medkit":[1,"bandage",650],"tourniquet":[2,"bandage",280],"splint":[3,"wire_spool",125]},
	"salvage":{"wire_spool":[1,"radio",80],"weapon_part":[2,"wire_spool",160],"reflex":[3,"radio",320]}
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
	prepared_inventory = InventoryModel.new(Armory.SIZE)
	select_world("Depot")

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

func unlocked(q:Dictionary)->bool:
	return not q.is_empty() and (q.get("requires","")=="" or q.requires in completed_quests)

func accept_quest(quest_id: String) -> void:
	if not unlocked(get_quest(quest_id)):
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
	var q:=get_quest(quest_id)
	if q.is_empty():
		return false
	var req:=Shift.requirement(q)
	if not req.is_empty():
		return Shift.item_count(stash.slots,req[0])>=req[1]
	return int(logbook.get(quest_id,0))>=Shift.limit(q)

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
		store_item(item)
	raid_inventory = InventoryModel.new(24)
	save_state()

func fail_raid() -> void:
	for slot in range(20, raid_inventory.slots.size()):
		var secure_item: Dictionary = raid_inventory.remove_item(slot)
		if slot < 24 and not secure_item.is_empty():
			store_item(secure_item)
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
	if not active_quests().has(quest_id) or not has_quest_item(quest_id):
		return false
	var quest:=get_quest(quest_id)
	var req:=Shift.requirement(quest)
	if not req.is_empty():
		var left:int=req[1]
		for i in stash.slots.size():
			var item:=stash.get_item(i)
			if item.get("id","")==req[0] and item.get("fir",false):
				var count:=mini(left,item.quantity)
				item.quantity-=count
				left-=count
				if item.quantity==0:
					stash.remove_item(i)
				if left==0:
					break
	completed_quests.append(quest_id)
	if Shift.EVIDENCE.has(quest_id):
		store_item(LootDatabase.make_item(Shift.EVIDENCE[quest_id][0]))
	money+=int(quest.reward)
	reputation[quest.trader]=float(reputation.get(quest.trader,0.0))+.2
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
	var item:=LootDatabase.make_item(item_id)
	var slot:=preload("res://scripts/field_grid.gd").space(stash.slots,item,0,stash.slots.size())
	if slot>=0:
		stash.set_item(slot,item)
	if slot < 0:
		return false
	money -= price
	if item_id=="K47":
		store_item(LootDatabase.make_item("ammo_762",2))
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
	if base_price <= 0 or item.get("issued",false):
		return false
	var payout := sale_value(trader_id,item)
	stash.remove_item(stash_slot)
	money += payout
	save_state()
	return true

func sale_value(trader_id:String,item:Dictionary) -> int:
	if item.get("issued",false) or item.get("type","")=="quest":
		return 0
	var base:=float(LootDatabase.ITEMS[item.id].price)
	var ratio:=.45+trader_loyalty(get_trader(trader_id).name)*.04
	if (trader_id=="fixer" and item.type in ["barter","weapon_part"]) or (trader_id=="medic" and item.type=="medical") or (trader_id=="quartermaster" and item.type=="weapon"):
		ratio+=.11
	if item.type=="ammunition":
		return int(base*ratio*Armory.count(item)/Armory.capacity(item.id))
	return int(base*ratio)*int(item.quantity)

func station_plan(id:String)->Dictionary:
	if not STATIONS.has(id):
		return {}
	var next:=int(station_levels.get(id,0))+1
	if next>(1 if id=="solar" else 3):
		return {}
	var cost:=int(STATIONS[id].upgrade_cost)*next
	var needs:Dictionary={}
	var inputs:Dictionary={}
	if id=="generator":
		inputs=[{},{"wire_spool":2,"weapon_part":1},{"battery":2,"wire_spool":2}][next-1]
	elif id=="solar":
		needs={"generator":3,"intel_desk":2,"salvage":2}
		inputs={"battery":3,"wire_spool":4,"radio":1}
	else:
		if next>=2:
			needs.generator=next-1
			inputs={"wire_spool":next-1,("radio" if id=="intel_desk" else "weapon_part"):next-1}
		if next==3:
			inputs.battery=1
			needs.generator=3
	var ready:=money>=cost
	var list:PackedStringArray=[]
	for other in needs:
		list.append("%s %d/%d"%[STATIONS[other].name,station_levels.get(other,0),needs[other]])
		if station_levels.get(other,0)<needs[other]:
			ready=false
	for bit in inputs:
		var have:=0
		for it in stash.slots:
			if it.get("id","")==bit:
				have+=int(it.quantity)
		list.append("%s %d/%d"%[LootDatabase.ITEMS[bit].name,have,inputs[bit]])
		if have<inputs[bit]:
			ready=false
	return {"cost":cost,"inputs":inputs,"ready":ready,"next":next,"list":"   ·   ".join(list)}

func spend_component(id:String,amount:int):
	# Prefer bought parts. Keep found-in-raid supplies for hand-ins when possible.
	for fresh in [false,true]:
		for i in stash.slots.size():
			var it:=stash.get_item(i)
			if it.get("id","")!=id or it.get("fir",false)!=fresh:
				continue
			var count:=mini(amount,it.quantity)
			it.quantity-=count
			amount-=count
			if it.quantity==0:
				stash.remove_item(i)
			if amount<=0:
				return

func upgrade_station(station_id:String)->bool:
	var plan:=station_plan(station_id)
	if plan.is_empty() or not plan.ready:
		return false
	for bit in plan.inputs:
		spend_component(bit,plan.inputs[bit])
	station_levels[station_id]=plan.next
	money-=plan.cost
	save_state()
	if multiplayer.is_server() and NetworkManager.guest and not editing_guest:
		NetworkManager.confirm_profile.rpc_id(NetworkManager.guest,NetworkManager.guest_profile,station_levels)
	return true

func recipe(id:String,item:String)->Dictionary:
	if not RECIPES.get(id,{}).has(item):
		return {}
	var rule:Array=RECIPES[id][item]
	var tier:=int(station_levels.get(id,0))
	var solar:bool=station_levels.get("solar",0)>0
	var cost:=roundi(rule[2]*[1.,1.,.75,.57][tier]*(.6 if solar else 1.))
	var delay:=roundi([40.,40.,28.,21.][tier]*(1.-.12*station_levels.get("generator",0))*(.75 if solar else 1.))
	var slot:=_find_stash_item(rule[1])
	for i in stash.slots.size():
		if stash.slots[i].get("id","")==rule[1] and stash.slots[i].get("fir",false):
			slot=i
			cost=roundi(cost*.75)
			break
	return {"tier":rule[0],"cost":cost,"delay":delay,"input":rule[1],"slot":slot,
		"ready":tier>=rule[0] and money>=cost and slot>=0 and not jobs.any(func(job):return job.station==id)}

func craft_item(station_id:String,item_id:String)->bool:
	var job:=recipe(station_id,item_id)
	if job.is_empty() or not job.ready:
		return false
	var slot:int=job.slot
	if stash.slots[slot].quantity>1:
		stash.slots[slot].quantity-=1
	else:
		stash.remove_item(slot)
	jobs.append({"station":station_id,"id":item_id,"end":Time.get_unix_time_from_system()+job.delay})
	money-=job.cost
	save_state()
	return true

func _find_stash_item(item_id: String) -> int:
	for slot in stash.slots.size():
		if stash.get_item(slot).get("id", "") == item_id:
			return slot
	return -1


func store_item(item: Dictionary):
	preload("res://scripts/field_grid.gd").store(stash.slots,item)

func profile() -> Dictionary:
	return {"logbook":logbook,"presets":presets,"issue_version":2,"xp":xp,"jobs":jobs,"returns":returns,"report":raid_report,"money":money,"reputation":reputation,"active":accepted_quests,"done":completed_quests,
		"stash":stash.export_data(),"gear":prepared_inventory.export_data(),"kit":selected_loadout}.duplicate(true)

func restore(data: Dictionary):
	logbook=data.get("logbook",{}).duplicate(true)
	presets=data.get("presets",{}).duplicate(true)
	xp=int(data.get("xp",0))
	jobs=data.get("jobs",[]).duplicate(true)
	returns=data.get("returns",[]).duplicate(true)
	money = int(data.get("money",12000))
	reputation = data.get("reputation",{})
	accepted_quests.assign(data.get("active",[]))
	completed_quests.assign(data.get("done",[]))
	selected_loadout = data.get("kit","Rifleman")
	stash = InventoryModel.new(48)
	prepared_inventory = InventoryModel.new(Armory.SIZE)
	raid_inventory = InventoryModel.new(Armory.SIZE)
	raid_report=data.get("report",{})
	stash.import_data(data.get("stash",[]))
	prepared_inventory.import_data(data.get("gear",[]))
	for gun in stash.slots+prepared_inventory.slots:
		if gun.get("type","")=="weapon" and not gun.has("mods"):
			gun.mods=["device"]
	_repair_layout()
	var version:=int(data.get("issue_version",0))
	first_issue=version<1 or (version==1 and _candidate("")<0)
	if version<2:
		for pair in [[31,"earset"],[32,"mask"],[33,"armband"],[34,"glasses"],[35,"knife"],[36,"west_key"]]:
			prepared_inventory.set_item(pair[0],LootDatabase.make_item(pair[1]))
		if not prepared_inventory.slots[30].is_empty() and prepared_inventory.slots[30].id!="Sidearm":
			store_item(prepared_inventory.remove_item(30))
		for id in ["Sidearm","grip","suppressor","loose_556","empty_556","east_key"]:
			store_item(LootDatabase.make_item(id))
		for item in stash.slots+prepared_inventory.slots:
			if item.get("type","")=="quest":
				item.fir=true
	if first_issue:
		# Grant once, including profiles saved after a loss on the previous build.
		if data.is_empty():
			for id in ["wire_spool","weapon_part"]:
				store_item(LootDatabase.make_item(id))
		if Armory.select(prepared_inventory.slots,"",false)<0:
			prepared_inventory.set_item(24,LootDatabase.make_item("Rifleman"))
			selected_loadout="Rifleman"
		for slot in [26,27,28,29]:
			if prepared_inventory.get_item(slot).is_empty():
				prepared_inventory.set_item(slot,LootDatabase.make_item(["helmet","plate","rig","pack"][slot-26]))
		var primary:=Armory.select(prepared_inventory.slots,selected_loadout,false)
		if primary>=0:
			var gun:=prepared_inventory.get_item(primary)
			issue_supply(Armory.specs[gun.id][0],2)
		for id in ["bandage","medkit","tourniquet","splint","grenade"]:
			issue_supply(id,1)
		for id in ["Scout","Breacher","Rifleman","ammo_556","ammo_9","ammo_12","bandage","medkit","plate","helmet","pack","rig"]:
			store_item(LootDatabase.make_item(id,3 if id.begins_with("ammo_") else 1))
		prepare_kit(selected_loadout,false)

func _repair_layout():
	# Older builds stored one dictionary per item even when a footprint spanned cells.
	for slots in [stash.slots,prepared_inventory.slots]:
		var displaced:=[]
		var limit:int=24 if slots.size()==Armory.SIZE else slots.size()
		for index in limit:
			var it:Dictionary=slots[index]
			if it.is_empty():
				continue
			var width:int=4 if slots.size()==Armory.SIZE else 6
			var shape:=Grid.footprint(it)
			var end:int=limit
			if width==4:
				end=8 if index<8 else (20 if index<20 else 24)
			var conflict:bool=index%width+shape.x>width or index+(shape.y-1)*width+shape.x>end
			for earlier in index:
				if slots[earlier].is_empty():
					continue
				var bounds:=Rect2i(Vector2i(earlier%width,earlier/width),Grid.footprint(slots[earlier]))
				if bounds.intersects(Rect2i(Vector2i(index%width,index/width),shape)):
					conflict=true
					break
			if conflict:
				displaced.append([it,index>=20])
				slots[index]={}
		for pair in displaced:
			var spot:=-1
			if slots.size()==Armory.SIZE:
				spot=Grid.space(slots,pair[0],20 if pair[1] else 0,24 if pair[1] else 20)
			if spot<0:
				store_item(pair[0])
			else:
				slots[spot]=pair[0]

func issue_supply(id:String,qty:int):
	var it:=LootDatabase.make_item(id,qty)
	var slot:=Grid.space(prepared_inventory.slots,it,0,20)
	if not prepared_inventory.set_item(slot,it):
		store_item(it)

func pack_supply(id:String) -> bool:
	var gear:=prepared_inventory.slots
	for k in 20:
		if gear[k].get("id","")==id:
			return true
	var i:=_find_stash_item(id)
	if i<0:
		return false
	var item:=stash.get_item(i)
	var slot:=Grid.space(gear,item,0,20)
	if slot<0:
		return false
	gear[slot]=stash.remove_item(i)
	return true

# Search equipped slots first, then loose guns and stash. A dry gun must
# never hide the last usable copy of that model.
func _candidate(wanted:String,allow_dry:=false)->int:
	var gear:=prepared_inventory.slots
	var fallback:=-1
	var order:=Armory.WEAPONS.duplicate()
	order.append_array(range(24))
	order.append_array(range(100,100+stash.slots.size()))
	for index in order:
		var it:Dictionary=gear[index] if index<100 else stash.slots[index-100]
		if it.get("type","")!="weapon" or (wanted!="" and it.id!=wanted):
			continue
		if fallback<0:
			fallback=index
		var ammo:String=Armory.specs[it.id][0]
		if Armory.count(it)>0 or Armory.ammo_slot(gear,it)>=0 or stash.contains(ammo):
			return index
	return fallback if allow_dry else -1

func prepare_kit(wanted:String,persist:=true) -> String:
	var gear:=prepared_inventory.slots
	var equipped:=_candidate(wanted if wanted!="" else selected_loadout,wanted!="")
	if wanted=="" and Armory.select(gear,selected_loadout)>=0:
		equipped=Armory.select(gear,selected_loadout)
	if equipped<0 and wanted=="":
		equipped=_candidate("")
	if equipped<0:
		return "No usable weapon in storage. Request a recovery kit." if wanted=="" else "No weapon of that type in storage. Visit Hale."
	if equipped not in Armory.WEAPONS:
		var dest:=30 if (stash.get_item(equipped-100) if equipped>=100 else gear[equipped]).get("id","")=="Sidearm" else 24
		var old:=gear[dest]
		if equipped>=100:
			gear[dest]=stash.remove_item(equipped-100)
		else:
			gear[dest]=gear[equipped]
			gear[equipped]={}
		if not old.is_empty():
			store_item(old)
		equipped=dest
	var choice:String=gear[equipped].id
	selected_loadout=choice
	for i in [26,27,28,29]:
		if gear[i].is_empty():
			var slot:=_find_stash_item(["helmet","plate","rig","pack"][i-26])
			if slot>=0:
				gear[i]=stash.remove_item(slot)
	var gun:=gear[equipped]
	var caliber:String=Armory.specs[choice][0]
	var ammo:=Armory.ammo_slot(gear,gun)
	if ammo<0 and not pack_supply(caliber):
		# A completely full backpack can still be topped up at the bench.
		Armory.load_magazine(gun,stash.slots,_find_stash_item(caliber))
	while Armory.load_magazine(gun,gear,Armory.ammo_slot(gear,gun)):
		if Armory.count(gun)>=Armory.capacity(choice):
			break
	if Armory.reserve(gear,gun)==0:
		pack_supply(caliber)
	pack_supply("bandage")
	pack_supply("medkit")
	if persist:
		save_state()
	return "%s   /   %d loaded   ·   %d spare"%[gun.name,Armory.count(gun),Armory.reserve(gear,gun)]

func recovery_available()->bool:
	return _candidate("")<0

func recover() -> String:
	if not recovery_available():
		return prepare_kit("")
	for id in ["Scout","ammo_9","bandage"]:
		var loan:=LootDatabase.make_item(id)
		loan["issued"]=true
		store_item(loan)
	return prepare_kit("Scout")

func select_world(id: String):
	SaveManager.select(id)
	station_levels = SaveManager.world.stations
	for key in STATIONS:
		if not station_levels.has(key):
			station_levels[key]=0
	restore(SaveManager.read_player("host"))
	save_state()

var editing_guest:=false

func save_state():
	if editing_guest or not multiplayer.is_server():
		return
	SaveManager.write_player("host",profile())
	SaveManager.save_world()

func safe_contents(gear:Array)->Array:
	var kept:=InventoryModel.new(Armory.SIZE)
	for i in Armory.PROTECTED:
		kept.set_item(i,gear[i])
	return kept.export_data()

func deploy():
	raid_inventory = prepared_inventory
	prepared_inventory = InventoryModel.new(Armory.SIZE)
	prepared_inventory.import_data(safe_contents(raid_inventory.slots))
	save_state()

func collect_jobs()->int:
	var count:=0
	var now:=Time.get_unix_time_from_system()
	for job in jobs.duplicate():
		if now>=job.end:
			store_item(LootDatabase.make_item(job.id))
			jobs.erase(job)
			count+=1
	for delivery in returns.duplicate():
		if now>=delivery.end:
			store_item(delivery.item)
			returns.erase(delivery)
			count+=1
	if count:
		save_state()
	return count

func premium(item:Dictionary)->int:
	return ceili(float(item.price)*(.18-.03*int(station_levels.get("salvage",0))))

func workshop(op:String,index:int,part:="")->bool:
	var source:=prepared_inventory if index<100 else stash
	var it:=source.get_item(index if index<100 else index-100)
	if it.is_empty():
		return false
	if op=="insure":
		if it.type not in ["weapon","armor","helmet","pack","rig","ear","eyes","mask"] or it.has("policy") or it.get("issued",false) or premium(it)>money:
			return false
		money-=premium(it)
		it.policy=str(Time.get_ticks_usec())+"-"+str(randi())
	elif it.type=="weapon" and op in ["mod","save_build","apply_build"]:
		var mods:Array=it.get("mods",["device"])
		var key:String=it.id+"_"+part
		if op=="save_build" and part in ["A","B"]:
			presets[key]=mods.duplicate()
			save_state()
			return true
		var goal:Array
		if op=="mod" and (Armory.supports(it.id,part) or part in mods):
			goal=Armory.with_part(mods,part)
		elif op=="apply_build" and part in ["A","B"] and presets.has(key):
			goal=presets[key].duplicate()
		else:
			return false
		# Validate the complete bill before changing the stash.
		var used:=[]
		for bit in goal:
			var mount:=Armory.socket(bit)
			if mount in used or not Armory.supports(it.id,bit):
				return false
			used.append(mount)
			if bit not in mods and _find_stash_item(bit)<0:
				return false
		for bit in goal:
			if bit not in mods:
				var slot:=_find_stash_item(bit)
				if stash.slots[slot].quantity>1:
					stash.slots[slot].quantity-=1
				else:
					stash.remove_item(slot)
		for bit in mods:
			if bit not in goal:
				store_item(LootDatabase.make_item(bit))
		it.mods=goal
		it.weight=LootDatabase.ITEMS[it.id].weight
		for bit in goal:
			if bit!="device":
				it.weight+=LootDatabase.ITEMS[bit].weight
	else:
		return false
	save_state()
	return true

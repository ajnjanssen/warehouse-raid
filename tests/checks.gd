extends Node

const Armory=preload("res://scripts/armory.gd")
const Grid=preload("res://scripts/field_grid.gd")
const Plan=preload("res://scripts/raid_plan.gd")
const Raid=preload("res://scenes/raid_3d.tscn")
var failed:=false

func check(ok:bool,label:String):
	if not ok:
		failed=true
		push_error(label)
	else:
		print("PASS ",label)

func _ready():
	run.call_deferred()

func frames(count:int):
	for i in count:
		await get_tree().physics_frame

func run():
	# Operate on fresh in-memory profiles. Disable writes and live settlements.
	GameManager.editing_guest=true
	GameManager.restore({"issue_version":1,"money":7150,"gear":[],"stash":[]})
	var p:=GameManager.profile()
	check(p.money==7150 and p.gear.size()==40 and Armory.select(p.gear,p.kit)==24,"Recover empty legacy gear without changing wallet")
	check(Armory.count(p.gear[24])==30 and Armory.reserve(p.gear,p.gear[24])==60,"Loaded starter rifle and two reserve loads")
	check(GameManager.stash.contains("Sidearm") and GameManager.stash.contains("ammo_9"),"Stash has secondary and matching ammunition")
	GameManager.restore(p)
	check(GameManager.profile()==p,"Repeat profile load never duplicates a kit")
	var price:=GameManager.trader_price("fixer","keyring")
	check(GameManager.buy_from_trader("fixer","keyring") and GameManager.money==7150-price,"Purchase keyring")
	check(GameManager.sell_to_trader("fixer",GameManager._find_stash_item("keyring")) and GameManager.money>7150-price,"Sell keyring")
	var slot:=GameManager._find_stash_item("empty_556")
	var stash:=GameManager.stash.slots
	check(Grid.bench(GameManager.prepared_inventory.slots,stash,"pack",100+slot) and Armory.count(stash[slot])==30,"Pack a magazine from loose cartridges")
	check(GameManager.workshop("mod",24,"suppressor") and Armory.stats(GameManager.prepared_inventory.slots[24]).quiet,"Install suppressor from stash")
	NetworkManager.launch(0,2)
	check(NetworkManager.staging,"Enter solo queue")
	NetworkManager.cancel_queue()
	check(not NetworkManager.staging and NetworkManager.raid_plan.is_empty(),"Cancel without committing equipment")
	check(QuestManager.objectives([GameManager.profile()]).is_empty(),"No quest objects before acceptance")
	GameManager.accept_quest("medical_case")
	p=GameManager.profile()
	NetworkManager.practice=2
	NetworkManager.pending=p.duplicate(true)
	NetworkManager.raid_plan=Plan.create([p],2)
	var world=Raid.instantiate()
	add_child(world)
	await frames(9)
	var actor=world.player
	world.send("shot")
	await frames(18)
	check(actor.shot_index==1 and Armory.count(actor.bag[24])==29,"One round consumed")
	world.send("reload")
	await frames(162)
	check(Armory.count(actor.bag[24])==30 and Armory.reserve(actor.bag,actor.bag[24])==59,"Reload conserves rounds")
	var found:=0
	for k in world.crates:
		if world.crates[k].kind=="quest_medical_case":
			found+=1
			actor.position=world.crates[k].pos+Vector3.BACK*.73
			await frames(4)
			world.send("context_search",k)
			await frames(135)
	check(found==1 and world.find(actor,"quest_medical_case")>=0,"Search active medical objective")
	world.set_physics_process(false)
	world.resolve(actor,true)
	GameManager.restore(actor.profile)
	var cash:=GameManager.money
	check(GameManager.turn_in_quest("medical_case") and GameManager.money==cash+5200,"Extract and deliver Found in Raid case")
	check(not GameManager.turn_in_quest("medical_case"),"No duplicate payment")
	world.spawn(2,Vector3.ZERO,"Operator",p)
	var casualty=world.actors[2]
	var item:=LootDatabase.make_item("quest_medical_case")
	item.fresh=true
	casualty.bag[20]=item
	world.resolve(casualty,false)
	GameManager.restore(casualty.profile)
	check(GameManager.stash.contains("quest_medical_case") and not GameManager.turn_in_quest("medical_case"),"Secured items survive death without fresh FiR credit")
	check(casualty.bag[24].is_empty() and casualty.bag[33].id=="armband" and casualty.bag[35].id=="knife","Loss preserves armband and knife")
	world.queue_free()
	await frames(100)
	get_tree().quit(1 if failed else 0)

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
	check(world.insertion_safe(actor) and actor.automatic,"Spawn starts protected in automatic mode")
	world.send("shot")
	await frames(18)
	check(not world.insertion_safe(actor),"Firing ends spawn protection")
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
	check(world.acquired.has("1/medical_case"),"Report quest pickup once per operator")
	world.set_physics_process(false)
	presentation(world,actor)
	await arcade(world,actor)
	world.resolve(actor,true)
	check(actor.profile.report.chain==actor.peak_chain and actor.profile.report.chain_xp==actor.chain_xp and actor.chain_xp>0,"Chain bonus and best streak reach the report")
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
	factory_run(world)
	campaign(world)
	progression()
	world.queue_free()
	await frames(100)
	get_tree().quit(1 if failed else 0)
func presentation(world,actor):
	check(AudioManager.score.stream!=null and AudioManager.score.stream.loop,"Loopable raid music loaded")
	check(AudioManager.alert_clips.size()==6 and AudioManager.previews.has_all(["accept","objective","extract","paid","kill","down"]),"Warning and objective cues loaded")
	actor.position=Vector3(-2,0,3.8)
	actor.rotation.y=0
	world.spawn(-90,Vector3(-2,0,0),"PMC")
	var enemy=world.actors[-90]
	enemy.rotation.y=PI
	enemy.state="COMBAT"
	enemy.memory=actor.position
	enemy.contact_id=actor.peer
	world.factory.cutaway(actor.position,1.0)
	check(world.factory.alpha<.11 and world.sees(actor,enemy),"Ground sight reaches beneath the catwalk")
	world.camera.position=Vector3(24,24,10)
	world.check_exposure(1.0)
	world.Brain.volley(world,enemy,actor.position,world.Brain.STYLE.PMC)
	check(enemy.flags==0 and not world.fair_shot(enemy,actor.peer),"Off-camera shooter cannot fire")
	world.camera.position=actor.position+Vector3.UP*24
	world.check_exposure(.43)
	check(not world.fair_shot(enemy,actor.peer),"Reaction window before incoming fire")
	world.check_exposure(.25)
	world.Brain.volley(world,enemy,actor.position,world.Brain.STYLE.PMC)
	check(enemy.flags==64 and world.fair_shot(enemy,actor.peer),"Visible hostile can return fire")
	world.camera.position=Vector3(24,24,10)
	world.check_exposure(.017)
	check(not world.fair_shot(enemy,actor.peer),"Breaking sight resets the reaction timer")
	world.factory.cutaway(Vector3(0,3.2,0),1.0)
	check(world.factory.alpha>.99,"Deck returns when climbing upstairs")
	AudioManager.options.numbers=true
	AudioManager.options.shake=1.0
	world.inflict(actor,enemy,0,95,true)
	world.inflict(actor,enemy,0,19,true)
	var numbers:Array=world.hud.impacts.numbers
	check(numbers.size()==1 and numbers[0].amount==100 and numbers[0].critical and numbers[0].down,"Hit numbers combine pellets and cap overkill")
	world.inflict(enemy,actor,3,33)
	check(world.hud.impacts.sample(.016).length()>0 and actor.limbs[3]==67,"Wounds apply directional camera impulse")
	var chart:=preload("res://scripts/ui/trauma_chart.gd").new()
	chart.size=Vector2(248,410)
	chart.sync(actor.limbs,actor.wounds)
	var all_parts:=true
	for i in 7:
		var point:Vector2=(chart.CENTERS[i]-Vector2(80,159))*chart.ratio()+chart.size*.5
		all_parts=all_parts and chart.part_at(point)==i
	check(all_parts,"Seven independent body regions accept targeted treatment")
	chart.free()
	world.spawn(-91,Vector3(-2,0,-3.3),"Raider")
	var raider=world.actors[-91]
	raider.shot_index=2
	world.next_grenade=0
	var armed:bool=world.try_grenade(raider,actor,7.1)
	check(armed and raider.job=="throw","Raider arms grenade before release")
	if armed:
		world.complete(raider)
		var bomb:Dictionary=world.charges[0]
		world.advance_grenade(bomb,.87)
		check(bomb.bounced and bomb.time>1.3 and world.find(raider,"grenade")==-1,"Grenade lands once and gives time to evade")
		actor.position=Vector3(-2,0,12)
		world.advance_grenade(bomb,2)
		check(world.charges.is_empty() and actor.active,"Leaving the blast zone avoids damage")

func arcade(world,actor):
	actor.position=Vector3(-2,0,3.8)
	actor.rotation.y=0
	actor.lean=.48
	actor.flags=2
	actor.travel=Vector3.ZERO
	actor.wounds[3]=""
	actor.suppression=0
	world.power=false
	world.spawn(-92,Vector3(-2,0,1.9),"Scav")
	await frames(2) # Physics needs to register the new capsule before the first ray.
	var close=world.actors[-92]
	var far=world.actors[-91]
	for bot in [close,far]:
		bot.state="COMBAT"
		bot.contact_id=actor.peer
	actor.aim=close.eye()+Vector3.RIGHT*.39
	check(world.sees(actor,far) and world.shot_point(actor).distance_to(close.position+Vector3.UP*1.25)<.01,"Unpowered hall and lean still allow a clear shot")
	world.elapsed=16
	check(world.has_opening(far,actor.peer),"Two enemies can engage outside the opening grace period")
	world.start(actor,"reload",1,0)
	check(world.has_opening(close,actor.peer) and not world.has_opening(far,actor.peer),"Only closest aggressor can attack during reload")
	actor.busy=0
	actor.job=""
	world.hud.impacts.sounds.clear()
	world.sound(far.position,"step/concrete/Raider/walk",5,far.peer)
	world.sound(far.position,"rifle",35,far.peer)
	check(world.hud.impacts.sounds.size()==1 and world.hud.impacts.sounds[6].priority==2,"Gunfire takes priority over footsteps in the same sector")
	var kills:int=actor.kills
	actor.bag[24].rounds=2
	world.fire(actor)
	world.fire(actor)
	check(not close.active and actor.kills==kills+1 and "SCAV DOWN" in world.hud.kill_text,"Two aimed carbine shots kill a Scav and confirm the kill")
	actor.input=Vector2.ZERO
	world.simulate(actor,.016)
	check(actor.job=="reload" and actor.busy>0 and actor.busy<1.25,"Last round triggers a short automatic reload")
	world.spawn(-93,actor.position+Vector3.BACK*.91,"Boss")
	var boss=world.actors[-93]
	var knife=actor.bag[35]
	actor.bag[35]={}
	world.apply_order(actor.peer,"melee",-1,-1,false)
	check(not boss.active and actor.job=="melee" and actor.kills==kills+2 and "MELEE" in world.hud.kill_text,"Close melee interrupts reload and kills even without a knife")
	actor.bag[35]=knife
	world.simulate(actor,.25)
	check(actor.job=="reload","Empty magazine resumes reload after melee")
	world.simulate(actor,1.32)
	check(Armory.count(actor.bag[24])==30 and actor.job=="","Reload picks a full magazine over a partial one")
	world.spawn(-94,actor.position+Vector3.FORWARD*.87,"Boss")
	var wounded=world.actors[-94]
	world.inflict(actor,wounded,5,110)
	world.inflict(actor,wounded,5,48)
	world.resolve(wounded,false)
	check(not wounded.active and actor.kills==kills+3 and actor.chain_xp>0,"Hits to disabled limbs count and each death pays only once")
	world.spawn(-95,Vector3(-14,0,-.52),"PMC")
	actor.position=Vector3(-14,0,.52)
	actor.lean=0.0
	var behind=world.actors[-95]
	world.apply_order(actor.peer,"melee",-1,-1,false)
	check(behind.active and not world.sees(actor,behind),"Closed doors block both takedowns and enemy visibility")
	world.elapsed+=7
	world.inflict(actor,far,1,200)
	check(actor.chain==1,"Kill chain expires after six seconds")

const Shift=preload("res://scripts/shift.gd")
const Plant=preload("res://scripts/plant.gd")

func path_ok(world,p:Vector3)->bool:
	return not world.grid.get_id_path(Vector2i(-28,24),Vector2i(roundi(2*p.x),roundi(2*p.z))).is_empty()

func factory_run(world):
	var plan:=Plan.create([GameManager.profile()],0)
	var roles:={}
	var blocked:=[]
	for patrol in plan.patrols:
		roles[patrol[1]]=roles.get(patrol[1],0)+1
		if patrol[0].y==0 and not path_ok(world,patrol[0]):
			blocked.append(patrol)
	check(roles=={"PMC":12,"Scav":27,"Boss":1,"Guard":2,"Raider":3},"Factory roster contains all 45 patrols")
	check(blocked.is_empty(),"Ground patrols reachable from loading bay "+str(blocked))
	check(Plan.create([GameManager.profile()],2).patrols.is_empty(),"No-AI mode stays empty")
	blocked.clear()
	for point in Shift.NODES:
		if not path_ok(world,point[0]):
			blocked.append(point[1])
	check(blocked.is_empty() and path_ok(world,Plant.WEST) and path_ok(world,Plant.EAST),"Routes to both gates and all terminals "+str(blocked))
	var batteries:=0
	for box in plan.loot:
		for item in box[2]:
			if item.id=="battery" and item.fresh and path_ok(world,box[0]):
				batteries+=1
	check(batteries==6,"All six battery toolboxes can be reached")
	blocked.clear()
	for choices in QuestManager.POINTS.values():
		for point in choices:
			if not path_ok(world,point):
				blocked.append(point)
	check(blocked.is_empty(),"All legacy mission caches reachable "+str(blocked))

func terminal(world,a,n:int):
	a.position=Shift.NODES[n][0]+Vector3.BACK*.74
	world.apply_order(a.peer,"context_task",n,-1,false)

func campaign(world):
	GameManager.restore({})
	GameManager.accept_quest("flood")
	check(not GameManager.is_quest_accepted("flood"),"Campaign requires the preceding chapter")
	GameManager.accept_quest("timecard")
	GameManager.accept_quest("cells")
	GameManager.accept_quest("cold_bore")
	world.spawn(31,Vector3.ZERO,"Operator",GameManager.profile())
	var a=world.actors[31]
	terminal(world,a,1)
	check(Shift.progress(a.profile,"timecard")==0,"Out of sequence interaction rejected")
	terminal(world,a,0)
	terminal(world,a,1)
	check(Shift.progress(a.profile,"timecard")==2,"Two distinct terminals complete a chapter")
	world.spawn(-161,Vector3(-2,0,2),"Scav")
	world.inflict(a,world.actors[-161],1,100)
	check(Shift.progress(a.profile,"cold_bore")==0,"Regular rifle excluded from build challenge")
	a.bag[24]=LootDatabase.make_item("K47")
	a.bag[24].mods=["device","reflex","brake"]
	world.spawn(-162,Vector3(-2,0,2),"Scav")
	world.inflict(a,world.actors[-162],1,100)
	check(Shift.progress(a.profile,"cold_bore")==1,"K-47 kill with both attachments earns credit")
	world.resolve(a,true)
	GameManager.restore(JSON.parse_string(JSON.stringify(a.profile)))
	check(GameManager.turn_in_quest("timecard") and not GameManager.turn_in_quest("timecard"),"Story survives JSON round trip and pays once")
	GameManager.accept_quest("flood")
	check(GameManager.is_quest_accepted("flood"),"Next chapter unlocked")
	GameManager.store_item(LootDatabase.make_item("battery",3))
	check(not GameManager.turn_in_quest("cells"),"Bought materials do not count as raid loot")
	var b:=LootDatabase.make_item("battery",4)
	b.fir=true
	GameManager.store_item(b)
	check(GameManager.turn_in_quest("cells") and Shift.item_count(GameManager.stash.slots,"battery")==1,"Hand-in consumes exactly three extracted units")
	world.spawn(32,Vector3.ZERO,"Operator",GameManager.profile())
	a=world.actors[32]
	terminal(world,a,2)
	terminal(world,a,3)
	Shift.settle(a,false)
	check(Shift.progress(a.profile,"flood")==0,"Failed escape resets a same-raid chapter")
	terminal(world,a,2)
	terminal(world,a,3)
	Shift.settle(a,true)
	check(Shift.progress(a.profile,"flood")==3,"Both pump controls plus exit complete recovery")
	a.profile.active.append("static")
	terminal(world,a,4)
	a.position+=Vector3.RIGHT*5
	Shift.update(world,a,.1)
	check(a.hold_id<0 and Shift.progress(a.profile,"static")==0,"Defence timer resets outside the marked radius")
	terminal(world,a,4)
	Shift.update(world,a,23)
	check(a.hold_id<0 and Shift.progress(a.profile,"static")==1,"Successful radio hold recorded")
	a.profile.active.append("triage")
	a.bag[0]=LootDatabase.make_item("bandage")
	terminal(world,a,9)
	check(Shift.progress(a.profile,"triage")==1 and a.bag[0].is_empty(),"Clinic drop consumes the supplied bandage")
	a.profile.active.append("mercy")
	terminal(world,a,11)
	world.spawn(-163,Vector3(-2,0,2),"PMC")
	world.inflict(a,world.actors[-163],1,110)
	check(Shift.progress(a.profile,"mercy")==0,"No-kill contract invalidated on kill")

	a.profile.active.append("escort")
	a.profile.active.append("foreman")
	a.profile.active.append("broadcast")
	a.position=Vector3(45,0,-12)
	for k in 3:
		world.spawn(-170-k,Vector3(45,0,-15),"PMC")
		world.inflict(a,world.actors[-170-k],1,150)
	check(Shift.progress(a.profile,"escort")==3,"Sector and faction challenge counts PMC kills")
	world.spawn(-180,Vector3(63,0,-44),"Boss")
	var foreman=world.actors[-180]
	check("brake" in foreman.bag[24].mods and foreman.bag[24].id=="K47","Foreman carries a recoverable custom K-47")
	world.inflict(a,foreman,1,200)
	terminal(world,a,5)
	check(Shift.progress(a.profile,"foreman")==2,"Boss kill unlocks the gate interlock")
	terminal(world,a,6)
	Shift.update(world,a,31)
	world.resolve(a,true)
	check(Shift.progress(a.profile,"broadcast")==2 and a.profile.report.orders.size()>0,"Final transmission requires extraction and appears in report")

func progression():
	GameManager.restore({})
	GameManager.money=180000
	GameManager.station_levels={}
	check(not GameManager.upgrade_station("solar"),"Solar locked without grid and materials")
	for id in ["wire_spool","radio","weapon_part","battery"]:
		GameManager.store_item(LootDatabase.make_item(id,30))
	check(GameManager.upgrade_station("generator") and GameManager.upgrade_station("generator") and GameManager.upgrade_station("generator") and not GameManager.upgrade_station("generator"),"Generator builds through level three")
	for id in ["workbench","intel_desk","med_station","salvage"]:
		for n in 3:
			GameManager.upgrade_station(id)
	check(GameManager.station_levels.values().all(func(t):return t==3) and GameManager.station_levels.size()==5,"All production rooms reach their final tier")
	var r:=GameManager.recipe("workbench","ammo_762")
	check(GameManager.upgrade_station("solar") and GameManager.recipe("workbench","ammo_762").cost<r.cost and GameManager.recipe("workbench","ammo_762").delay<r.delay,"Solar cuts both job time and price")
	check(GameManager.craft_item("workbench","ammo_762") and not GameManager.craft_item("workbench","ammo_762"),"Craft job occupies its station")
	GameManager.jobs[0].end=0
	check(GameManager.collect_jobs()==1 and GameManager.stash.contains("ammo_762"),"Completed recipe delivers one magazine")
	GameManager.store_item(LootDatabase.make_item("brake"))
	GameManager.store_item(LootDatabase.make_item("reflex"))
	GameManager.workshop("mod",24,"reflex")
	GameManager.workshop("mod",24,"brake")
	GameManager.workshop("save_build",24,"A")
	GameManager.workshop("mod",24,"suppressor")
	var gun:Dictionary=GameManager.prepared_inventory.slots[24]
	check("suppressor" in gun.mods and "brake" not in gun.mods and GameManager.stash.contains("brake"),"Swapping muzzle parts returns the old part")
	check(GameManager.workshop("apply_build",24,"A") and "brake" in gun.mods and "reflex" in gun.mods and not Armory.stats(gun).quiet,"Reassemble saved configuration")
	GameManager.workshop("mod",24,"brake")
	GameManager.stash.remove_item(GameManager._find_stash_item("brake"))
	check(not GameManager.workshop("apply_build",24,"A") and "brake" not in gun.mods,"Missing parts leave the assembly untouched")

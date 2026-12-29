extends RefCounted
const Grid=preload("res://scripts/field_grid.gd")
const Armory=preload("res://scripts/armory.gd")

static func init_actor(a):
	if a.peer>0 and not a.profile.has("logbook"):
		a.profile.logbook={}
	for item in a.bag:
		if item.has("policy"):
			a.policy_ids.append(item.policy)
		if a.peer<0 and not item.is_empty():
			item.fir=true
			item.fresh=true

static func resolve(world,a,escaped:bool):
	if a.state=="FINISHED":
		return
	a.active=false
	a.state="FINISHED"
	a.collision_layer=0
	a.visible=false
	var drops:Array=[]
	var secured:=0
	var found:=[]
	if a.peer<0:
		drops=LootDatabase.roll_container("scav_body",world.rng)
		for loot in drops:
			loot.fresh=true
	for i in a.bag.size():
		var item:Dictionary=a.bag[i]
		if item.is_empty():
			continue
		if a.peer>0 and (escaped or i in Armory.PROTECTED):
			if item.get("fresh",false):
				item.fir=escaped
				item.erase("fresh")
				if escaped:
					found.append(item.name)
			if item.has("policy") and not a.policy_ids.has(item.policy):
				item.erase("policy")
			if i<24 or i in Armory.POCKETS:
				Grid.store(a.profile.stash,item)
				secured+=int(item.quantity)
				a.bag[i]={}
		else:
			drops.append(item)
			a.bag[i]={}
	if not escaped:
		world.add_box(a.position,"scav_body",drops,[a.role,a.rotation.y,a.outfit])
	if a.peer<0:
		return
	preload("res://scripts/shift.gd").settle(a,escaped)
	a.profile.gear=a.bag
	var reward:int=a.kills*105+a.chain_xp+(230 if escaped else 0)+found.size()*20
	a.profile.xp=int(a.profile.get("xp",0))+reward
	a.profile.report={"result":"EXTRACTED" if escaped else "LOST IN ACTION","kills":a.kills,"shots":a.shot_index,"secured":secured,
		"xp":reward,"chain":a.peak_chain,"chain_xp":a.chain_xp,"cause":a.cause,"abandoned":a.abandoned,"found":found,"hits":a.hits,"damage":a.damage,"insured":[],"seconds":int(world.elapsed),"rep":a.profile.reputation.duplicate()}
	a.profile.report.orders=[]
	for task in preload("res://scripts/shift.gd").tasks(a.profile,[]):
		a.profile.report.orders.append(task[0]+"    /    "+task[1])
	if not NetworkManager.practice:
		save(a)
		SaveManager.world.flags.last_exit="extracted" if escaped else "lost"
		SaveManager.save_world()

static func save(a):
	SaveManager.write_player("host" if a.peer==1 else NetworkManager.guest_key,a.profile)

# Resolve claims once both squad members are out. Only items physically
# left in a container can return, even after several transfers or drops.
static func settle(world):
	if NetworkManager.practice:
		return
	for p in world.actors.values():
		if p.peer<0:
			continue
		for box in world.crates.values():
			for item in box.items:
				if not item.has("policy") or item.policy not in p.policy_ids:
					continue
				p.policy_ids.erase(item.policy)
				var recovered:Dictionary=item.duplicate(true)
				recovered.erase("policy")
				recovered.fir=false
				p.profile.returns.append({"item":recovered,"end":Time.get_unix_time_from_system()+90.0})
				p.profile.report.insured.append(item.name)
		save(p)

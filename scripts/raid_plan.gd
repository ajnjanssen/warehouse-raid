extends RefCounted

const CACHE=[Vector3(-10,0,9),Vector3(-16,0,4),Vector3(-12,0,-7),Vector3(-4,0,6),Vector3(2,0,2),Vector3(3,0,-8),Vector3(13,0,6),Vector3(9,0,-9),Vector3(17,0,-5),Vector3(0,0,19),Vector3(14,0,22),Vector3(-4,0,-12),Vector3(18,0,4),Vector3(-19,0,-11)]
const ZONES=[Vector3(-14,0,-6),Vector3(-2,0,-6),Vector3(12,0,10),Vector3(14,0,-6),Vector3(2,0,6),Vector3(3,0,-12)]
const KINDS=["weapon_crate","duffle","toolbox","filing_cabinet"]

static func shuffle_copy(list:Array,rng:RandomNumberGenerator)->Array:
	var result:=list.duplicate()
	for i in range(result.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var prev=result[j]
		result[j]=result[i]
		result[i]=prev
	return result

static func create(profiles:Array,mode:int)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(SaveManager.world.seed)^int(Time.get_ticks_usec())^randi()
	var spawn:Vector3=[Vector3(-13,0,12),Vector3(-15,0,13),Vector3(-12,0,14)][rng.randi_range(0,2)]
	var data:={"seed":rng.seed,"spawn":spawn,"loot":[],"patrols":[]}
	var points:=shuffle_copy(CACHE,rng)
	var types:=shuffle_copy(KINDS,rng)
	for i in 11:
		var kind:String=types[i%4]
		var items:=LootDatabase.roll_container(kind,rng)
		for item in items:
			item.fresh=true
		data.loot.append([points[i],kind,items])
	var goals:=QuestManager.objectives(profiles,rng)
	for id in goals:
		var prop:=LootDatabase.make_item(id)
		prop.fir=true
		prop.fresh=true
		data.loot.append([goals[id],id,[prop]])
	var cache:=LootDatabase.make_item("radio")
	cache.fresh=true
	cache.fir=true
	var grip:=LootDatabase.make_item("grip")
	grip.fresh=true
	grip.fir=true
	data.loot.append([Vector3(-1,3.2,2),"weapon_crate",[cache,grip]])
	for p in [Vector3(26.5,0,-12),Vector3(30,0,12),Vector3(32,0,-6)]:
		var contents:=LootDatabase.roll_container("toolbox",rng)
		for it in contents:
			it.fresh=true
		data.loot.append([p,"toolbox",contents])
	if mode!=2:
		data.patrols.append([Vector3(28,0,-6),"Raider"])
		data.patrols.append([Vector3(3.5,3.2,0),"Raider"])
		var areas:=shuffle_copy(ZONES,rng)
		for i in 5:
			data.patrols.append([areas[i]+Vector3.RIGHT*rng.randf_range(-.5,.5),"PMC" if i<2 else "Scav"])
		data.patrols.append([Vector3(5,0,21),"Raider"])
		if rng.randf()<.17:
			for i in 3:
				data.patrols.append([areas[5]+Vector3.RIGHT*(i-1),"Boss" if i==1 else "Guard"])
	return data

extends RefCounted

static func message(a,text:String):
	a.note=text
	a.note_left=3.0

static func has_key(a,key:String)->bool:
	for item in a.bag:
		if item.get("id","") in [key,"keyring"]:
			return true
	return false

static func options(world,a)->Array:
	var rows:=[]
	if a.peer>0 and a.hold_id<0:
		var tasks:Dictionary=world.Shift.available(a)
		for index in tasks:
			var node:Array=world.Shift.NODES[index]
			if world.clear(a.eye(),node[0]+Vector3.UP*1.1):
				rows.append(["Task   /   "+("Check survivor list" if tasks[index][1].begins_with("peace") else node[1]),"task",index])
	for b in world.actors.values():
		if b.peer<0 and b.active and b.stunned>0 and b.position.distance_to(a.position)<1.76 and world.clear(a.eye(),b.eye()):
			rows.append(["Finish  ·  "+b.role,"finish",b.peer])
	for k in world.doors.size():
		var door=world.doors[k]
		if door.has_meta("breached") or a.eye().distance_to(door.position)>2.07:
			continue
		if door.get_meta("locked"):
			var id:String=door.get_meta("key_id")
			rows.append(["Unlock  ·  "+LootDatabase.ITEMS[id].name+("" if has_key(a,id) else " required"),"unlock",k])
		else:
			rows.append(["Open" if door.visible else "Close","toggle",k])
		if door.visible and door.get_meta("breachable"):
			rows.append(["Breach  ·  Space","breach",k])
		rows.append(["Inspect door","door_info",k])
	if a.position.distance_to(world.switch_at)<1.6:
		rows.append(["Cut power" if world.power else "Restore power","power",0])
	var key:=-1
	var closest:=2.0
	for k in world.crates:
		var obj=world.crates[k]
		var d:float=a.position.distance_to(obj.pos)
		if d<closest and world.near(a,k) and obj.items.any(func(it):return not it.is_empty()):
			closest=d
			key=k
	if key>0:
		var c=world.crates[key]
		var quest:bool=c.kind.begins_with("quest_")
		var name:String=LootDatabase.ITEMS[c.kind].name if quest else c.kind.capitalize()
		if c.kind=="scav_body":
			name=c.pose[0]+" gear"
		if c.kind=="ground":
			name=c.items[0].name
		rows.append([("Pick up  ·  " if quest or c.kind=="ground" else "Search  ·  ")+name,"search",key])
		if c.kind=="ground" or c.mesh.has_meta("unlatched"):
			rows.append(["Take to rig","take_rig",key])
			rows.append(["Take to backpack","take_pack",key])
			rows.append(["Store in pouch","secure",key])
			if c.items.any(func(it):return it.get("type","")=="medical"):
				rows.append(["Use medicine","treat",key])
		rows.append(["Inspect "+name,"inspect",key])
	return rows

static func execute(world,a,op:String,id:int):
	var valid:=false
	for row in options(world,a):
		if row[1]==op and row[2]==id:
			valid=true
			break
	if not valid:
		return
	match op:
		"task":world.Shift.interact(world,a,id)
		"finish":
			world.start(a,"finish",.54,id)
		"power":
			world.power=not world.power
			world.sound(a.position,"empty",4,a.peer)
		"unlock","breach","toggle","door_info":
			var door=world.doors[id]
			if op=="door_info":
				message(a,("Locked" if door.get_meta("locked") else "Unlocked")+"   /   "+("Timber, breachable" if door.get_meta("breachable") else "Reinforced"))
			elif op=="unlock":
				if not has_key(a,door.get_meta("key_id")):
					world.sound(door.position,"rattle",7,a.peer)
					message(a,"Missing "+LootDatabase.ITEMS[door.get_meta("key_id")].name)
				else:
					door.set_meta("locked",false)
					world.sound(door.position,"case/steel/Operator",4,a.peer)
					message(a,"Unlocked")
			elif op=="breach":
				world.start(a,"breach",.48,id)
			else:
				if not door.visible:
					for b in world.actors.values():
						if b.active and b.eye().distance_to(door.position)<1.36:
							message(a,"Door obstructed")
							return
				world.toggle(door)
				world.sound(door.position,"door",8,a.peer)
		"inspect":
			var c=world.crates[id]
			message(a,"Searched" if c.mesh.has_meta("unlatched") else ("Sealed contract item" if c.kind.begins_with("quest_") else "Unsearched"))
		"search":
			var c=world.crates[id]
			if c.mesh.has_meta("unlatched"):
				a.opened=id
			else:
				world.start(a,"search",.5 if c.kind=="ground" else 2.1,id)
		"take_rig","take_pack","secure","treat":
			var box=world.crates[id]
			for i in box.items.size():
				var it:Dictionary=box.items[i]
				if it.is_empty() or (op=="treat" and it.type!="medical"):
					continue
				var bounds:Array={"take_rig":[0,8],"take_pack":[8,20],"secure":[20,24],"treat":[0,20]}[op]
				var spot:=preload("res://scripts/field_grid.gd").space(a.bag,it,bounds[0],bounds[1])
				if spot>=0:
					a.bag[spot]=it
					box.items[i]={}
					world.sound(a.position,"lid",3,a.peer)
					message(a,"Packed  ·  "+it.name)
					if op=="treat":
						world.use(a,spot,-1)
					if box.kind=="ground":
						box.mesh.queue_free()
						world.crates.erase(id)
					return
			message(a,"No free space")

static func close_target(world,a,finish:=false):
	var target=null
	var best:=1.85
	for b in world.actors.values():
		if b.peer>=0 or not b.active:
			continue
		var delta:Vector3=b.position-a.position
		var d:=delta.length()
		if d>=best or absf(delta.y)>.8:
			continue
		if finish and (b.peer!=a.source or b.stunned<=0):
			continue
		if not finish and d>1.45 and -a.basis.z.dot(delta.normalized())<.38:
			continue
		if world.clear(a.position+Vector3.UP*1.25,b.position+Vector3.UP*1.25):
			best=d
			target=b
	return target

static func strike(world,a,finish:bool):
	var target=close_target(world,a,finish)
	if not target:
		return
	var delta:Vector3=target.position-a.position
	a.rotation.y=atan2(-delta.x,-delta.z)
	world.sound(target.position,"impact",8,a.peer)
	world.mark(target.position,"611c15",.54)
	world.inflict(a,target,1,target.vitality,true,null,"Takedown" if finish else "Melee")

static func knockdown(world,door,a):
	var forward:=signf(door.position.z-a.position.z)
	for b in world.actors.values():
		if b.peer>=0 or not b.active:
			continue
		var delta:Vector3=b.position-door.position
		if absf(delta.x)<1.41 and delta.z*forward>0 and delta.z*forward<2.55:
			b.stunned=3.2
			b.impulse=Vector3(0,0,forward*5.7)
			b.busy=0
			b.job=""
			b.flags=0
			b.state="SUSPICIOUS"
			b.timer=.52
			world.sound(b.position,"impact",8,a.peer)

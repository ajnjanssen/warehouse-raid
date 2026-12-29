extends RefCounted
const Art=preload("res://scripts/industrial.gd")
const Shift=preload("res://scripts/shift.gd")
const EAST=Vector3(70,0,-6)
const WEST=Vector3(-16,0,-50)
# Survey in metres. Four passages lead out of the old shed. Gaps in the
# separator walls keep a second way out of each production bay.
const WALLS=[
	[-18.5,-16,5,.46],[-7,-16,10,.46],[7,-16,10,.46],[21,-16,10,.46],[32,-16,4,.46],
	[34,-14.5,.46,3],[34,-1.5,.46,13],[34,13,.46,6],
	[27,-55,96,.55],[-21,-35.5,.55,39],[75,-14.5,.55,81],[54.5,26,41,.55],[34,21,.45,10],
	[-7,-49,.47,12],[-7,-34,.47,10],[-7,-21,.47,10],
	[12,-47,.47,16],[12,-28,.47,12],[12,-17,.47,2],
	[34,-50,.47,10],[34,-36,.47,9],[34,-22,.47,12],
	[-17,-36,8,.45],[-1,-36,12,.45],[16,-36,13,.45],[30,-36,8,.45],
	[41,-31,14,.48],[63,-31,24,.48],[53,-50,.48,10],[53,-37,.48,7],
	[44,-23,.43,9],[59,-22,.45,11],[70,-16,10,.48],
	[47,-2,18,.48],[66.5,-2,17,.48],[54,4,.46,12],[54,20,.46,12],
	[39,16,10,.48],[54,16,9,.48],[69,10,12,.48],[63,18,.48,8],
	[60,-48,6,.45],[69,-39,6,.45],[65,-26,7,.45],[42,5,7,.45],
	[19,-46,7,.45],[5,-23,8,.45],[-15,-44,7,.45],[27,-24,8,.45]
]
const PMC=[[-13,-7],[17,7],[27,-7],[-12,-40],[9,-32],[21,-41],[39,-40],[49,-22],[68,-20],[48,5],[58,20],[71,4]]
const SCAV=[[1,8],[4,-9],[16,-8],[27,11],[11,22],[-10,22],[-17,-22],[-11,-32],[-18,-47],[-3,-50],[5,-47],[1,-28],[17,-26],[26,-20],[29,-32],[30,-50],[44,-49],[39,-25],[52,-26],[53,-9],[62,-12],[72,-26],[41,11],[46,20],[60,5],[66,21],[70,13]]
const LOCKERS=[[-16,-25],[-11,-48],[-2,-38],[6,-19],[18,-49],[29,-38],[30,-29],[42,-38],[50,-50],[68,-46],[57,-19],[70,-9],[60,12],[41,23],[66,14],[38,-14],[50,3]]
const BATTERIES=[[-18,-31],[9,-44],[25,-28],[50,-14],[70,6],[39,19]]
const SIGNS=[["05   INTAKE",-14,-19],["06   BOILERS",3,-39],["07   FOUNDRY",23,-49],["08   EXCHANGE",24,-33],["09   RESCUE",44,-42],["10   VAULT",64,-34],["11   FREIGHT",52,-7],["12   RELAY",46,15],["13   CLINIC",69,24],["GATE  N",-16,-52],["GATE  E",70,-4]]
const MACHINES=[[-11,-25,"pump"],[-17,-39,"locker"],[-2,-44,"pump"],[6,-49,"pump"],[6,-29,"press"],[18,-31,"locker"],[25,-41,"truck"],[30,-45,"press"],[18,-20,"lift"],[39,-48,"locker"],[48,-38,"truck"],[65,-50,"pump"],[57,-42,"press"],[70,-36,"locker"],[39,-20,"pump"],[52,-19,"truck"],[65,-20,"truck"],[41,-9,"lift"],[57,-6,"press"],[48,8,"pump"],[41,21,"lift"],[59,15,"truck"],[68,3,"locker"],[70,21,"locker"],[-18,4,"locker"],[10,6,"lift"],[2,-12,"lift"],[-10,11.8,"lift"]]

static func pos(p:Array)->Vector3:
	return Vector3(p[0],0,p[1])

static func size_of(kind:String)->Vector3:
	match kind:
		"truck":return Vector3(2.65,2.1,5.3)
		"locker":return Vector3(3.4,1.8,.82)
		"press":return Vector3(3.3,1.8,2.4)
		"lift":return Vector3(1.48,1.65,2.02)
	return Vector3(2.42,2.45,2.42)

static func populate(plan:Dictionary,rng:RandomNumberGenerator,mode:int):
	for p in LOCKERS+BATTERIES:
		var kind:String="toolbox" if p in BATTERIES else ["filing_cabinet","weapon_crate","duffle"][rng.randi_range(0,2)]
		var loot:=LootDatabase.roll_container(kind,rng)
		var choice:String=["reflex","scope","handguard","pad","short_barrel","weapon_part","speedwell","wire_spool","brake","angle","ammo_762","K47","radio"].pick_random()
		loot.append(LootDatabase.make_item("battery" if p in BATTERIES else choice))
		for item in loot:
			item.fresh=true
			item.fir=true
		plan.loot.append([pos(p),kind,loot])
	if mode==2:
		return
	for p in PMC:
		plan.patrols.append([pos(p),"PMC"])
	for p in SCAV:
		plan.patrols.append([pos(p),"Scav"])
	plan.patrols.append([Vector3(63,0,-44),"Boss"])
	for x in [57,69]:
		plan.patrols.append([Vector3(x,0,-34),"Guard"])
	for p in [[3.5,0],[22,-26],[40,2]]:
		plan.patrols.append([Vector3(p[0],3.2 if p[0]==3.5 else 0,p[1]),"Raider"])

static func cylinder(node,p:Vector3,r:float,h:float,ink:String):
	var mesh:=CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r
	mesh.height=h
	mesh.radial_segments=24
	var m:=MeshInstance3D.new()
	node.add_child(m)
	m.mesh=mesh
	m.position=p
	m.material_override=Art.finish(ink,true)
	return m

static func machine(root,data:Array):
	var kind:String=data[2]
	var s:=size_of(kind)
	var base:=pos(data)
	var b:=Art.solid(root,base+Vector3.UP*s.y*.5,s)
	b.set_meta("surface","steel")
	Art.contact(b,Vector3(0,.026-s.y*.5,0),s.x+1.6,s.z+1.6)
	var tint:String=["665844","704536","445553","645c38","54583d"][absi(int(data[0]+data[1]))%5]
	match kind:
		"pump":
			cylinder(b,Vector3.ZERO,1.2,2.36,tint)
			for k in [-.93,.56,1.18]:
				cylinder(b,Vector3.UP*k,1.235,.065,"352f28")
			cylinder(b,Vector3.UP*1.22,1.1,.07,"60554a")
			cylinder(b,Vector3(.34,1.32,0),.48,.13,"34332c")
			for i in 12:
				cylinder(b,Vector3(.34,1.42,0)+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)*.39,.039,.08,"a29478")
			Art.part(b,Vector3(-.57,1.4,0),Vector3(.18,.19,1.92),"985837",true)
		"truck":
			Art.part(b,Vector3(0,-.55,0),Vector3(2.52,.72,5.2),"292921",true)
			Art.part(b,Vector3(0,.23,-1.65),Vector3(2.6,1.54,1.77),tint,true)
			Art.part(b,Vector3(0,.99,-2.16),Vector3(2.36,.1,.57),"172021",true)
			for x in [-1,1]:
				Art.part(b,Vector3(x*1.22,.25,1),Vector3(.16,1.3,3.32),tint,true)
				Art.part(b,Vector3(x*.92,.05,-2.63),Vector3(.33,.19,.09),"af8a58")
			for i in 12:
				Art.part(b,Vector3(0,-.164,-.47+i*.26),Vector3(2.3,.19,.234),"685039" if i%2 else "594532")
			Art.top(b,Vector3(.29,.2,.6),1.32,1.85,1)
		"lift":
			Art.part(b,Vector3(0,-.29,0),Vector3(1.48,1.04,1.98),"ab742f",true)
			Art.part(b,Vector3(0,.26,.1),Vector3(1.14,.42,1.05),"222722",true)
			for x in [-.55,.55]:
				Art.part(b,Vector3(x,.3,-.89),Vector3(.14,1.89,.18),"262924",true)
				Art.part(b,Vector3(x,-.71,-1.44),Vector3(.16,.11,1.21),"403e36",true)
				Art.part(b,Vector3(x,.8,0),Vector3(.11,.11,1.27),"9b692d",true)
			for i in 5:
				Art.part(b,Vector3(0,.86,-.61+i*.26),Vector3(1.27,.1,.11),"413e31",true)
			cylinder(b,Vector3(0,.2,.78),.2,1.03,"aaa38c").rotation.z=PI*.5
		"locker":
			for i in 5:
				var p:=Vector3(-1.36+i*.68,0,0)
				Art.part(b,p,Vector3(.647,1.8,.82),tint,true)
				Art.part(b,p+Vector3(0,0,.43),Vector3(.59,1.71,.045),"424c43",true)
				for k in 3:
					Art.part(b,p+Vector3(0,.91,-.22+.1*k),Vector3(.39,.024,.044),"242821")
		"press":
			Art.part(b,Vector3.ZERO,s,"343c39",true)
			for i in 14:
				Art.part(b,Vector3(-1.47+.217*i,.96,0),Vector3(.092,.21,2.2),tint,true)
			for z in [-.72,.72]:
				cylinder(b,Vector3(1,1.18,z),.38,.36,"925339")
				cylinder(b,Vector3(1,1.39,z),.15,.09,"32342e")

static func build(root):
	for rect in [[6.5,-35.5,55,39],[54.5,-14.5,41,81]]:
		var s:=Vector3(rect[2],.4,rect[3])
		var slab:=Art.solid(root,Vector3(rect[0],-.2,rect[1]),s)
		Art.part(slab,Vector3.ZERO,s,"504c43")
	for w in WALLS:
		Art.wall(root,w)
	for data in MACHINES:
		machine(root,data)
	for sign in SIGNS:
		root.factory.signage(sign[0],Vector3(sign[1],.035,sign[2]))
	for n in Shift.NODES:
		var box:=Node3D.new()
		root.add_child(box)
		box.position=n[0]
		Art.part(box,Vector3(0,.46,0),Vector3(.84,.9,.52),"333c3b",true)
		Art.part(box,Vector3(0,.93,0),Vector3(.71,.09,.43),"766751",true)
		Art.part(box,Vector3(-.13,.99,0),Vector3(.34,.035,.23),"8eaa82",false,false,true)
		for i in 3:
			cylinder(box,Vector3(.19,1,.12-i*.12),.043,.05,"a54930")
	for x in [-14,3,23,43,64]:
		for z in [-46,-24,-8,8,21]:
			if x<34 and z> -16:
				continue
			var lamp:=OmniLight3D.new()
			root.add_child(lamp)
			lamp.position=Vector3(x,5,z)
			lamp.light_color=Color("f7c38a") if (x+z)%3 else Color("acd1cd")
			lamp.omni_range=13
			root.lights.append(lamp)
	preload("res://scripts/battlefield.gd").dress(root)

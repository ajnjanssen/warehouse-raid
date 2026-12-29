extends RefCounted

# The first six entries form a serial investigation. Other jobs can run alongside it.
const NODES=[
	[Vector3(-10,0,3),"Copy timecards","Clock room"],
	[Vector3(14,0,-12),"Read lockout log","Dispatch office"],
	[Vector3(-15,0,-28),"Open intake valve","West pumps"],
	[Vector3(3,0,-42),"Restart pressure line","Boiler house"],
	[Vector3(28,0,-31),"Decode radio traffic","Exchange"],
	[Vector3(63,0,-40),"Release gate interlock","Foundry vault"],
	[Vector3(48,0,13),"Transmit shift tape","Relay yard"],
	[Vector3(26,0,10),"Tag stolen press","Press hall"],
	[Vector3(52,0,-12),"Tag freight chassis","Truck pit"],
	[Vector3(69,0,17),"Leave a bandage","Field clinic"],
	[Vector3(43,0,-46),"Leave a trauma kit","Rescue lift"],
	[Vector3(65,0,23),"Check survivor list","Field clinic"]
]
const STORY=[
	["timecard","01   The thirteenth name",0,"Twelve clocked out. A thirteenth punch came after the gates were welded shut. Copy the cards near loading, then read the dispatch log.",4800,["node:0","node:1"]],
	["flood","02   Water under steel",1,"A medic tapped a pipe from below. Open the west intake, restart the boilers and get out alive, all in one raid.",6700,["node:2","node:3","escape"]],
	["static","03   Open channel",2,"Someone is jamming the rescue frequency. Start the decoder at Exchange and hold within 4 m for 22 seconds. The alarm will draw patrols.",7400,["hold:4:22"]],
	["escort","04   Red armbands",0,"The voice on the tape belongs to a hostage. Stop three PMC escorts in the northern works or the east yard. Progress carries across raids.",8800,["escort:3"]],
	["foreman","05   No overtime",2,"The Foreman signed the lockout. Kill him in the northeast vault and release the vault interlock. Your squad can take the shot.",12000,["boss:1","node:5"]],
	["broadcast","06   A list of names",1,"The survivors want the names broadcast. Hold the relay yard transmitter for 30 seconds, then extract in that raid with the recording intact.",15000,["hold:6:30","escape"]]
]
# These entries are shown in the case file only after hand-in.
const EVIDENCE={
	"timecard":["wire_spool","Hale found a manual override at 02:13. The extra card belongs to Ina Vale, the shift medic. Her last call came from the flooded maintenance shaft."],
	"flood":["medkit","Varga heard twelve taps on the dry line. Then a voice through the pipe asked her to switch to channel seventeen. Someone is transmitting over it."],
	"static":["reflex","The decoder caught Ina counting out twelve names. A second voice ordered the escorts in red to move the witnesses before sunrise."],
	"escort":["brake","The escort orders carry a thumbprint and a single job title. The Foreman has the only manual release for the rescue lift."],
	"foreman":["K47","The lift came up with thirteen people. Ina was last out, holding a tape. The order to seal the gates came from outside the plant."],
	"broadcast":["scope","At dawn, families answered the roll call on channel seventeen. All thirteen made it home. The gates are open. Rook kept a copy of the order."],
}
const SIDE=[
	["cells","Dead starter",2,"Recover three car batteries from factory toolboxes. Only units brought home from raids count. Deliver all three together.",6200,["item:battery:3"]],
	["cold_bore","Cold bore",0,"Get five kills with a K-47 fitted with both a brake and a reflex sight. Hale sells the rifle. Rook stocks both parts.",8700,["build:5"]],
	["triage","Leave a light on",1,"Leave a bandage at the field clinic, then a trauma kit at the rescue lift. Bring supplies from your rig or pack.",6100,["give:9:bandage","give:10:medkit"]],
	["trace","Serial numbers",2,"Stamp the stolen press, then trace its chassis to the truck pit. An intact serial is worth more than scrap.",5300,["node:7","node:8"]],
	["close","In the noise",0,"Get three melee takedowns on hostile patrols. V or middle mouse works even when the magazine is empty.",4700,["blade:3"]],
	["watch","Long watch",0,"Kill four enemies from at least 8 metres with a suppressed weapon. Only direct gunfire counts.",7300,["quiet:4"]],
	["mercy","Do no harm",1,"Reach the field clinic without killing anyone, then extract with zero personal kills in the same raid.",7900,["peace:11","escape"]]
]
const NAMES=["Quartermaster Hale","Medic Varga","Fixer Rook"]

static func catalog()->Array:
	var result:=[]
	var previous:=""
	for row in STORY+SIDE:
		var main:bool=row in STORY
		result.append({"id":row[0],"name":row[1],"trader":NAMES[row[2]],"description":row[3],"reward":row[4],"steps":row[5],"story":main,"requires":previous if main else "","item_id":""})
		if main:
			previous=row[0]
	return result

static func steps(q:Dictionary)->Array:
	return q.get("steps",["item:"+q.item_id+":1"])

static func progress(p:Dictionary,id:String)->int:
	return int(p.get("logbook",{}).get(id,0))

static func item_count(arr:Array,id:String,fresh:=false)->int:
	var total:=0
	for it in arr:
		if it.get("id","")==id and it.get("fresh" if fresh else "fir",false):
			total+=int(it.quantity)
	return total

static func requirement(q:Dictionary)->Array:
	var op:String=steps(q)[0]
	return [op.get_slice(":",1),int(op.get_slice(":",2))] if op.begins_with("item:") else []

static func limit(q:Dictionary)->int:
	var op:String=steps(q)[0]
	if op.get_slice(":",0) in ["build","escort","blade","quiet"]:
		return int(op.get_slice(":",1))
	return steps(q).size()

static func current(p:Dictionary,q:Dictionary)->String:
	var n:=progress(p,q.id)
	if n>=limit(q):
		return ""
	return steps(q)[mini(n,steps(q).size()-1)]

static func terminal(op:String)->int:
	return int(op.get_slice(":",1)) if op.get_slice(":",0) in ["node","hold","give","peace"] else -1

static func goal(p:Dictionary,q:Dictionary,bag:=[])->String:
	var op:=current(p,q)
	if op=="":
		return "Ready to report"
	var t:=terminal(op)
	if t>=0:
		return ("Check survivor list" if op.begins_with("peace") else NODES[t][1])+"  /  "+NODES[t][2]
	var n:=progress(p,q.id)
	var req:=requirement(q)
	if not req.is_empty():
		var count:=item_count(p.stash,req[0])
		if count>=req[1]:
			return "Ready to deliver"
		return "%s   %d/%d"%[LootDatabase.ITEMS[req[0]].name,mini(count+item_count(bag,req[0],true),req[1]),req[1]]
	if op=="escape":
		return "Extract without a kill" if q.id=="mercy" else "Extract this raid"
	var title:String={"escort":"PMC kills in north / east","boss":"Foreman   /   NE vault","quiet":"Suppressed kills at 8 m","blade":"Melee kills","build":"K-47   /   brake + reflex"}[op.get_slice(":",0)]
	return "%s   %d/%d"%[title,n,limit(q)]

static func tasks(p:Dictionary,bag:Array)->Array:
	var result:=[]
	for id in p.active:
		if id in p.done:
			continue
		var q:=GameManager.get_quest(id)
		if q.is_empty():
			continue
		var op:=current(p,q)
		var t:=terminal(op)
		var where:Vector3=NODES[t][0] if t>=0 else Vector3.INF
		if op=="boss:1":
			where=NODES[5][0]
		var line:=[q.name,goal(p,q,bag),where]
		if q.get("story",false):
			result.push_front(line)
		else:
			result.append(line)
	result.sort_custom(func(x,y):return not str(x[1]).begins_with("Ready") and str(y[1]).begins_with("Ready"))
	return result

static func available(a)->Dictionary:
	var options:={}
	for id in a.profile.active:
		if id in a.profile.done:
			continue
		var q:=GameManager.get_quest(id)
		if q.is_empty():
			continue
		var op:=current(a.profile,q)
		var t:=terminal(op)
		if t>=0 and a.position.distance_to(NODES[t][0])<2.1:
			options[t]=[q,op]
	return options

static func advance(world,a,q:Dictionary):
	a.profile.logbook[q.id]=progress(a.profile,q.id)+1
	world.feedback(a.peer,"objective",[])
	world.Actions.message(a,q.name+"    /    "+goal(a.profile,q,a.bag))

static func interact(world,a,t:int):
	if not available(a).has(t) or not world.clear(a.eye(),NODES[t][0]+Vector3.UP*1.1):
		return
	var pair:Array=available(a)[t]
	var op:String=pair[1]
	if op.begins_with("peace") and a.kills:
		world.Actions.message(a,"No kills allowed. Retry next raid.")
		return
	if op.begins_with("give"):
		var slot:int=world.find(a,op.get_slice(":",2))
		if slot<0:
			world.Actions.message(a,"Bring "+LootDatabase.ITEMS[op.get_slice(":",2)].name)
			return
		world.consume(a,slot)
	if op.begins_with("hold"):
		if a.hold_id>=0:
			return
		a.hold_id=t
		a.hold_time=float(op.get_slice(":",2))
		a.hold_key=pair[0].id
		world.sound(a.position,"beep",12,a.peer)
		divert(world,a)
		for bot in world.actors.values():
			if bot.peer<0 and bot.active and bot.post.distance_to(a.position)<13:
				world.Brain.investigate(bot,a.position,1.0)
		return
	advance(world,a,pair[0])

# Divert one existing patrol at each alarm, without spawning behind the operator.
static func divert(world,a):
	var closest=null
	var distance:=18.0
	for bot in world.actors.values():
		if bot.peer>=0 or not bot.active or bot.role in ["Guard","Boss"] or bot.state not in ["PATROL","SEARCH","SUSPICIOUS"]:
			continue
		var d:float=a.position.distance_to(bot.position)
		if d<5 or d>=distance or absf(a.position.y-bot.position.y)>1:
			continue
		closest=bot
		distance=d
	if closest!=null:
		closest.post=NODES[a.hold_id][0]
		closest.state="INVESTIGATE"
		closest.timer=14
		closest.next_path=0
		closest.memory=closest.post
		world.sound(closest.position,"alert/concrete/"+closest.role,8,closest.peer)

static func update(world,a,dt:float):
	if a.hold_id<0:
		return
	if a.position.distance_to(NODES[a.hold_id][0])>4:
		a.hold_id=-1
		world.Actions.message(a,"Signal lost    /    Restart at console")
		return
	var halfway:=11. if a.hold_id==4 else 15.
	if a.hold_time>halfway and a.hold_time-dt<=halfway:
		divert(world,a)
	a.hold_time-=dt
	if a.hold_time<=0:
		advance(world,a,GameManager.get_quest(a.hold_key))
		a.hold_id=-1
	elif world.tick%60==0:
		world.sound(a.position,"beep",10,a.peer)

static func kill(world,a,victim):
	for id in a.profile.active:
		if id in a.profile.done:
			continue
		var q:=GameManager.get_quest(id)
		if q.is_empty():
			continue
		var op:=current(a.profile,q).get_slice(":",0)
		var gun:Dictionary=victim.fatal_gun
		var mods:Array=gun.get("mods",[])
		var ok:=false
		match op:
			"boss":ok=victim.role=="Boss"
			"escort":ok=victim.role=="PMC" and (victim.position.x>34 or victim.position.z< -16)
			"blade":ok=victim.last_hit_weapon in ["Melee","Takedown"]
			"quiet":ok="suppressor" in mods and victim.kill_range>=8
			"build":ok=gun.get("id","")=="K47" and "brake" in mods and "reflex" in mods
		if id=="mercy" and op=="escape":
			a.profile.logbook[id]=0
			world.Actions.message(a,"Do no harm    /    Retry next raid")
		if ok:
			advance(world,a,q)
	if victim.role=="Boss":
		for ally in world.actors.values():
			if ally.peer>0 and ally!=a and ally.active and "foreman" in ally.profile.active and progress(ally.profile,"foreman")==0:
				advance(world,ally,GameManager.get_quest("foreman"))

static func settle(a,escaped:bool):
	for id in ["flood","broadcast","mercy"]:
		if id not in a.profile.active or id in a.profile.done:
			continue
		var q:=GameManager.get_quest(id)
		if current(a.profile,q)=="":
			continue
		if escaped and current(a.profile,q)=="escape" and (id!="mercy" or a.kills==0):
			a.profile.logbook[id]=limit(q)
		else:
			a.profile.logbook[id]=0

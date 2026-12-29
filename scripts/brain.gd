extends RefCounted

# Reaction delay, maximum burst, pause between volleys, cone half angle.
const STYLE={
	"Scav":[.92,2,1.31,.155],"PMC":[.68,3,1.07,.098],"Raider":[.63,3,.94,.096],
	"Guard":[.65,3,1.01,.094],"Boss":[.57,4,.87,.084]
}

const FACTIONS={"Operator":"team","PMC":"contract","Scav":"local","Guard":"local","Boss":"local","Raider":"raiders"}

static func hostile(a,b)->bool:
	return a!=b and FACTIONS[a.role]!=FACTIONS[b.role]

static func investigate(a,noise:Vector3,strength:float):
	if a.post.distance_to(noise)>10.0 or a.state not in ["PATROL","SEARCH","INVESTIGATE","SUSPICIOUS"]:
		return
	if a.state=="SEARCH" and a.timer>3 and strength<.5:
		return
	var error:float=(1.0-strength)*2.1
	a.memory=Vector3(noise.x+randf_range(-error,error),noise.y,noise.z+randf_range(-error,error))
	if a.state!="SUSPICIOUS" and a.state!="INVESTIGATE":
		a.state="SUSPICIOUS"
		a.timer=randf_range(.27,.58)
		a.next_path=0

static func volley(world,a,aim:Vector3,profile:Array):
	if a.cooldown>0 or a.busy>0 or a.stagger>0 or a.volley_delay>0:
		return
	if a.contact_id>0 and (not world.fair_shot(a,a.contact_id) or not world.has_opening(a,a.contact_id)):
		return
	var line:Vector3=aim+Vector3.UP*1.25-a.eye()
	line.y=0
	if -a.basis.z.dot(line.normalized())<.986:
		return
	var ignore:Array[RID]=[a.get_rid()]
	var first:Dictionary=world.ray(a.eye(),a.eye()+line,2,ignore)
	if not first.is_empty() and not hostile(a,first.collider):
		return
	if a.burst==0:
		a.burst=randi_range(1 if a.role=="Scav" else 2,profile[1])
	a.flags=64
	a.burst-=1
	if a.burst==0:
		a.volley_delay=profile[2]*randf_range(.77,1.34)+a.suppression*.36

static func update(world,a,dt:float):
	var scav:bool=a.role=="Scav"
	var profile:Array=STYLE[a.role]
	a.volley_delay=maxf(0,a.volley_delay-dt)
	var target=null
	var best:=11.5 if scav else 14.0
	a.timer-=dt
	a.next_path-=dt
	a.flags=0
	a.fatigue=maxf(0,a.fatigue-dt)
	a.velocity=Vector3.ZERO
	for p in world.actors.values():
		if not p.active or not hostile(a,p) or (p.peer>0 and world.insertion_safe(p)):
			continue
		if p.peer<0 and (a.role=="Boss" or p.role=="Boss" or a.position.distance_squared_to(p.position)>100):
			continue
		var delta:Vector3=p.eye()-a.eye()
		var d:=delta.length()
		if p.peer>0 and d>9.2 and p.post.distance_to(p.position)<5.5 and p.shot_index==0:
			continue
		if d>=best or not world.clear(a.eye(),p.eye()):
			continue
		var dot:float=-a.basis.z.dot(delta.normalized())
		if not world.power and not p.lamp and not a.lamp and d>4.5:
			continue
		if dot>.38 or d<1.6:
			best=d
			target=p
		elif (dot>-.5 or p.lamp) and a.state=="PATROL":
			a.state="SUSPICIOUS"
			a.memory=p.position+Vector3(randf_range(-1,1),0,randf_range(-1,1))
			a.timer=.65
	if target and a.state!="RETREAT":
		a.memory=target.position
		if a.role=="Boss" or a.role=="Guard":
			for ally in world.actors.values():
				if ally!=a and ally.role in ["Guard","Boss"] and ally.state=="PATROL" and ally.position.distance_to(a.position)<16:
					ally.state="SUSPICIOUS"
					ally.timer=.3
					ally.memory=a.memory+a.basis.x*(1.8 if ally.peer%2==0 else -1.8)
		if a.contact_id!=target.peer or a.state not in ["COMBAT","ALERT"]:
			if a.contact_id!=target.peer or world.elapsed>a.alert_until:
				world.sound(a.position,"alert/concrete/"+a.role,10,a.peer)
				a.alert_until=world.elapsed+3.0
			a.contact_id=target.peer
			a.detection=minf(.25,a.detection)
			a.state="ALERT"
			a.timer=profile[0]*.78
		var light:=1.6 if target.lamp else (1.0 if world.power else .53)
		a.detection+=dt*light*(.55 if target.sneaking else 1.0)/((1+best*.065)*profile[0])
		if a.state not in ["COMBAT","ALERT"]:
			a.state="ALERT"
			a.timer=profile[0]*.69
		if a.timer<=0 and a.detection>=1 and a.state=="ALERT":
			a.state="COMBAT"
			world.sound(a.position,"gear/concrete/"+a.role,4,a.peer)
			a.timer=0
			a.volley_delay=maxf(.12,a.volley_delay)
	elif a.state=="COMBAT":
		a.state="SEARCH"
		a.timer=5
		a.burst=0
		a.detection=.65
	elif a.state=="ALERT":
		a.state="SUSPICIOUS"
		a.timer=.52
		a.burst=0
	else:
		a.detection=move_toward(a.detection,0,dt*.47)
	if a.state!="COMBAT":
		a.lean=0
	if scav and a.limbs.min()<35 and a.state=="COMBAT" and a.fatigue<=0:
		a.fatigue=12
		a.state="RETREAT"
		a.timer=4
		a.destination=a.position+(a.position-a.memory).normalized()*6
	a.lamp=(not scav and a.state=="COMBAT") or (a.state=="PATROL" and sin(Time.get_ticks_msec()*.001+a.peer)>.73)
	a.laser=not scav and a.state=="COMBAT"
	match a.state:
		"PATROL":
			if a.timer<=0:
				a.destination=a.post+Vector3(randf_range(-4.3,4.3),0,randf_range(-4.1,4.1))
				if a.post.y>2.9:
					a.destination=Vector3(randf_range(-4.4,4.4),3.2,0)
				a.timer=randf_range(4,8)
			if a.destination.distance_to(a.position)<.8 or (a.timer>4 and sin(a.timer*1.6+a.peer)>.93):
				a.rotate_y(dt*.72)
			else:
				walk(world,a,a.destination,1.35,dt)
		"SUSPICIOUS":
			face(a,a.memory,dt)
			if a.timer<=0:
				a.state="INVESTIGATE"
				a.timer=6
		"ALERT": face(a,a.memory,dt)
		"COMBAT":
			var engaging:bool=target!=null and target.peer>0
			var holding:bool=engaging and (target.job in ["reload","emergency"] or not world.has_opening(a,target.peer))
			if a.timer<=0:
				a.timer=randf_range(2,4)
				a.destination=a.position
				var side:Vector3=a.basis.x*(1 if a.peer%2==0 else -1)
				for k in [3,-3,5,-5]:
					var point:Vector3=a.position+side*k
					if world.clear(a.eye(),point+Vector3.UP) and not world.clear(point+Vector3.UP,a.memory+Vector3.UP):
						a.destination=point
						break
				if not scav and a.destination==a.position:
					a.destination=a.position+side*1.65
			if not holding and a.stagger<=0 and best>3.5 and a.timer>1.3 and (a.role!="Guard" or (int(world.tick)/120)%2==(absi(a.peer)/2)%2):
				walk(world,a,a.destination,2.1,dt,false)
			face(a,a.memory,dt)
			var lean:float=.4 if a.peer%2==0 else -.4
			var origin:Vector3=a.position+Vector3.UP*1.25
			a.lean=lean if not scav and world.clear(origin,origin+a.basis.x*lean) else 0
			if target and world.clear(a.eye(),target.eye()):
				if holding:
					a.velocity=Vector3.ZERO
					if world.has_opening(a,target.peer) and world.fair_shot(a,target.peer):
						volley(world,a,a.memory,profile)
				elif engaging and not world.fair_shot(a,target.peer):
					if best>6.0 and a.post.distance_to(a.position)<5.0 and a.stagger<=0:
						walk(world,a,target.position,1.08,dt,false)
				elif not world.try_grenade(a,target,best):
					volley(world,a,a.memory,profile)
		"SEARCH","INVESTIGATE","RETREAT":
			a.lean=0
			if a.state=="SEARCH" and a.timer>4:
				face(a,a.memory,dt)
				if not scav and a.timer>4.68 and a.suppression<.5:
					volley(world,a,a.memory,profile)
			else:
				if a.state=="RETREAT":
					walk(world,a,a.destination,2.65,dt)
				elif a.position.distance_to(a.memory)>2.7 and (a.position.distance_to(a.post)<6.2 or a.memory==a.post):
					walk(world,a,a.memory,1.34,dt)
				else:
					face(a,a.memory,dt)
			if a.timer<=0:
				a.state="PATROL"

static func face(a,p:Vector3,dt):
	var offset:Vector3=p-a.position
	offset.y=0
	if offset.length_squared()<.001:
		return
	a.rotation.y=rotate_toward(a.rotation.y,atan2(-offset.x,-offset.z),dt*3.4)

static func approach(a,goal:Vector3,speed:float,dt:float,turn:bool):
	var offset:Vector3=goal-a.position
	offset.y=0
	if offset.length()>.12:
		a.velocity=offset.normalized()*speed
		if turn:
			face(a,goal,dt)

static func walk(world,a,goal:Vector3,speed:float,dt:float,turn:=true):
	if a.state!="RETREAT" and a.post.y<1.0 and goal.y<1.0:
		goal=a.post+(goal-a.post).limit_length(6.5)
	var on_deck:bool=a.position.y>3.04
	var high:=goal.y>1.7
	if on_deck:
		var next:=Vector3(-5,3.2,0)
		if high:
			next=Vector3(clampf(goal.x,-5.45,5.45),3.2,clampf(goal.z,-.85,.85))
		elif absf(a.position.x+5)<.25:
			next=Vector3(-5,0,9.7)
		approach(a,next,speed,dt,turn)
		a.route.clear()
		a.next_path=0
		return
	if a.position.y>.055 and absf(absf(a.position.x)-5)<1.17:
		var left:bool=a.position.x<0
		var waypoint:=Vector3(-5 if left else 5,0,0 if high else (9.65 if left else -8))
		approach(a,waypoint,speed,dt,turn)
		a.next_path=0
		return
	if high:
		goal=Vector3(-5,0,9.6)
		if a.position.distance_to(goal)<.81:
			approach(a,Vector3(-5,3.2,2),speed,dt,turn)
			return
	if a.next_path<=0:
		a.next_path=.36
		var start:=Vector2i(roundi(a.position.x*2),roundi(a.position.z*2))
		var end:=Vector2i(clampi(roundi(goal.x*2),-40,148),clampi(roundi(goal.z*2),-108,50))
		if world.grid.is_in_boundsv(start):
			a.route=world.grid.get_point_path(start,end,true)
	while not a.route.is_empty():
		var p:=Vector3(a.route[0].x,0,a.route[0].y)
		if a.position.distance_to(p)<.38:
			a.route.remove_at(0)
			continue
		a.velocity=(p-a.position).normalized()*speed
		if turn:
			face(a,p,dt)
		break

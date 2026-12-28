extends Node3D
const Art = preload("res://scripts/industrial.gd")
const Armory=preload("res://scripts/armory.gd")
const Actor = preload("res://scripts/player_3d.gd")
const Grid = preload("res://scripts/field_grid.gd")
const Outcome=preload("res://scripts/raid_outcome.gd")
const Brain = preload("res://scripts/brain.gd")
var Ammo = preload("res://data/ammo.tres").records
var actors := {}
var crates := {}
var doors := []
var open_doors:=[]
var lights := []
var grid := AStarGrid2D.new()
const Impact=preload('res://scripts/impact.gd')
const Actions=preload("res://scripts/context_actions.gd")
var hud:=preload("res://scripts/ui/raid_hud.gd").new()
var remote_options:Array=[]
var chime_at:=0.0
var ui: Grid = preload("res://scenes/field_grid.tscn").instantiate()
var camera := Camera3D.new()
var sight := ShaderMaterial.new()
var player
var local := 1
var evac := Vector3(17,0,-12)
var beacon := OmniLight3D.new()
var rng := RandomNumberGenerator.new()
var sequence := 0
var events := []
var charges := []
var tick := 0
var ending := false
var last_open := -1
var aim_point := Vector3.ZERO
var look:=Vector3.ZERO
var aim_zoom:=0.0
var ignore_trigger:=false
var elapsed:=0.0
var factory:=preload("res://scripts/factory.gd").new()
var fog:=preload("res://scripts/fog_memory.gd").new()
var power := true
var switch_at := Vector3(-8,0,3)
var blocks := PackedVector4Array()
var remote_grenades := []
var input_queue := []
var alert_light := false
var incoming_sounds: Array=[]
var last_gear_state:Array=[]
var received_gear:Array=[]
var received_loot:Array=[]
var received_container:=-1

func _ready():
	local = multiplayer.get_unique_id()
	rng.seed = int(SaveManager.world.seed)+int(Time.get_unix_time_from_system())
	if NetworkManager.location:
		evac = Vector3(-17,0,-12)
	Art.warehouse(self)
	factory.build(self)
	AudioManager.start(self)
	for x in [-14,14]:
		var door := Art.solid(self,Vector3(x,1.2,0),Vector3(2,.0+2.4,.24),4)
		door.set_meta("locked",true)
		door.set_meta("key_id","west_key" if x<0 else "east_key")
		door.set_meta("breachable",x<0)
		door.set_meta("surface","wood" if x<0 else "steel")
		Art.door_leaf(door)
		var swung:=Node3D.new()
		add_child(swung)
		swung.position=door.position+Vector3(-2,0,.37)
		swung.rotation.y=PI
		Art.door_leaf(swung)
		swung.visible=false
		open_doors.append(swung)
		doors.append(door)
	Art.part(self,switch_at+Vector3.UP*.8,Vector3(.44,1.6,.38),"a2894e",true)
	setup_lights()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.55
	camera.rotation_degrees.x = -90
	camera.current = true
	var mask := ColorRect.new()
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sight.shader = preload("res://shaders/sight.gdshader")
	mask.material = sight
	add_child(mask)
	add_child(hud)
	add_child(ui)
	ui.setup(self)
	rebuild()
	if multiplayer.is_server():
		if NetworkManager.pending.is_empty():
			NetworkManager.pending = GameManager.profile()
		var plan:=NetworkManager.raid_plan
		if plan.is_empty():
			plan=NetworkManager.Plan.create([NetworkManager.pending],NetworkManager.practice)
		rng.seed=plan.seed
		spawn(1,plan.spawn,"Operator",NetworkManager.pending)
		if NetworkManager.guest:
			spawn(NetworkManager.guest,plan.spawn+Vector3.RIGHT*1.6,"Operator",NetworkManager.guest_profile)
		for loot in plan.loot:
			add_box(loot[0],loot[1],loot[2])
		var bot:=-1
		for patrol in plan.patrols:
			spawn(bot,patrol[0],patrol[1])
			if patrol[1]=="Boss":
				sound(patrol[0],"boss",20,bot)
			bot-=1
	else:
		mask.color = Color.BLACK
	player = actors.get(local)
	if player:
		camera.position = player.position+Vector3.UP*24
		aim_point=player.eye()+Vector3.FORWARD*2

func setup_lights():
	var sky:=DirectionalLight3D.new()
	sky.light_energy=.48
	sky.light_color=Color("e5e3d7")
	sky.rotation_degrees=Vector3(-42,-35,0)
	sky.shadow_enabled=true
	add_child(sky)
	for x in [-12,12]:
		var wash:=SpotLight3D.new()
		add_child(wash)
		wash.position=Vector3(x,4,16)
		wash.rotation_degrees.x=-44
		wash.spot_range=9
		wash.spot_angle=29
		wash.light_color=Color("ffe7bf")
		wash.light_energy=2.2
		wash.shadow_enabled=true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6adb0")
	env.ambient_light_energy = .32
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	for x in [-14,0,14]:
		for z in [-6,6]:
			var light := OmniLight3D.new()
			add_child(light)
			light.position = Vector3(x,4,z)
			light.omni_range = 10
			light.shadow_enabled = true
			light.light_color = Color("e0e1d7")
			lights.append(light)
			Art.fixture(self, -20.95 if x<0 else (-7 if x==0 else 7),signf(z)*9.25)
	for i in 8:
		Art.part(self,evac+Vector3(i*.54-2,.025,0),Vector3(.24,.02,3),"c4a452").rotation.y = .26
	add_child(beacon)
	beacon.position = evac+Vector3.UP*2
	beacon.light_color = Color("71b874")
	beacon.omni_range = 5
	Art.part(self,evac+Vector3(0,.8,-1.7),Vector3(.14,1.6,.14),"414a42",true)
	Art.part(self,evac+Vector3(0,1.7,-1.7),Vector3(.33,.22,.33),"68aa68",false,true,true)

func rebuild():
	grid.region = Rect2i(-42,-32,111,85)
	grid.cell_size = Vector2(.5,.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region,false)
	blocks.clear()
	for node in get_children():
		if node is StaticBody3D and node.collision_layer and node.position.y>0:
			var half: Vector3 = node.get_child(0).shape.size*.5
			var a: Vector3 = node.position-half
			var b: Vector3 = node.position+half
			blocks.append(Vector4(a.x,a.z,b.x,b.z))
			for x in range(ceili((a.x-.35)*2),floori((b.x+.35)*2)+1):
				for z in range(ceili((a.z-.35)*2),floori((b.z+.35)*2)+1):
					if grid.is_in_bounds(x,z):
						grid.set_point_solid(Vector2i(x,z))
	grid.fill_solid_region(Rect2i(-12,6,5,13))
	grid.fill_solid_region(Rect2i(8,-15,5,13))
	sight.set_shader_parameter("count",mini(blocks.size(),80))
	var padded := blocks.duplicate()
	padded.resize(80)
	sight.set_shader_parameter("obstacles",padded)

func spawn(id:int,p:Vector3,role:String,data:Dictionary={}):
	var a: Actor = preload("res://scenes/operator.tscn").instantiate()
	a.role = role
	a.position = p
	a.peer = id
	a.profile = data
	a.bag = data.get("gear",[]).duplicate(true)
	if a.bag.is_empty():
		a.bag.resize(Armory.SIZE)
		a.bag.fill({})
		a.bag[24] = LootDatabase.make_item("Scout" if role=="Scav" else "Rifleman")
		if role!="Scav":
			a.bag[27] = LootDatabase.make_item("plate")
			a.bag[26] = LootDatabase.make_item("helmet")
		a.bag[0]=LootDatabase.make_item(Ammo[a.bag[24].id][0],2 if role=="Scav" else 4)
		a.bag[1]=LootDatabase.make_item("bandage")
	else:
		var chosen:=Armory.select(a.bag,data.kit)
		if chosen>=0:
			a.selected=chosen
			var w:Dictionary=a.bag[chosen]
			if Armory.count(w)==0:
				Armory.load_magazine(w,a.bag,Armory.ammo_slot(a.bag,w))
	Outcome.init_actor(a)
	a.destination = p
	actors[id] = a
	a.update_gear()
	add_child(a)
	if id == local:
		var ears:=AudioListener3D.new()
		add_child(ears)
		ears.name="Ears"
		ears.position=p+Vector3.UP*1.35
		ears.make_current()

func add_box(pos: Vector3,kind: String,items: Array,pose:Array=[]):
	sequence+=1
	var mesh := Art.crate(self,pos,kind,pose)
	crates[sequence] = {"mesh":mesh,"kind":kind,"items":items,"pos":pos,"pose":pose}

func ray(a: Vector3,b: Vector3,mask:=13,exclude:Array[RID]=[]) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,mask,exclude))

func clear(a:Vector3,b:Vector3) -> bool:
	return ray(a,b).is_empty()

func sees(a,b) -> bool:
	if a==b:
		return true
	var offset: Vector3 = b.eye()-a.eye()
	var facing:float=-a.basis.z.dot(offset.normalized())
	var lit:bool=power or b.lamp or (a.lamp and facing>.92) or offset.length()<2.8
	return lit and offset.length()<17 and clear(a.eye(),b.eye()) and clear(a.eye(),b.position+Vector3.UP) and (offset.length()<2 or facing>-.15)

func _physics_process(dt:float):
	if ending:
		return
	tick+=1
	elapsed+=dt
	for event in incoming_sounds:
		play_event(event[0],event[1])
	incoming_sounds.clear()
	if player and player.active:
		read_input()
	if multiplayer.is_server():
		for args in input_queue:
			apply_order.callv(args)
		input_queue.clear()
		for id in actors.keys():
			var a = actors[id]
			if not a.active:
				continue
			if id>1 and NetworkManager.guest!=id:
				resolve(a,false)
				continue
			if id<0:
				if a.stunned>0:
					a.flags=0
					a.velocity=a.impulse
					a.impulse=a.impulse.move_toward(Vector3.ZERO,dt*22)
				else:
					Brain.update(self,a,dt)
			elif Time.get_ticks_msec()-a.last_input>450:
				a.flags=0
				a.input=Vector2.ZERO
			simulate(a,dt)
			a.update_gear()
			if not a.active:
				resolve(a,false)
		for bomb in charges.duplicate():
			bomb.time-=dt
			bomb.mesh.position=bomb.start.lerp(bomb.end,1-bomb.time/1.6)+Vector3.UP*sin(bomb.time*PI/1.6)*1.6
			if bomb.time<=0:
				sound(bomb.end,"blast",32)
				for a in actors.values():
					if a.active and clear(bomb.end,a.eye()):
						var amount := int(170-35*bomb.end.distance_to(a.eye()))
						if amount>0:
							a.concussion=5.0
							a.wound(1,amount)
							if not a.active:
								resolve(a,false)
				bomb.mesh.queue_free()
				charges.erase(bomb)
		if tick%3==0:
			if NetworkManager.guest and actors.has(NetworkManager.guest):
				var frame:=var_to_bytes(snapshot(NetworkManager.guest))
				NetworkManager.frame.rpc_id(NetworkManager.guest,frame.compress(FileAccess.COMPRESSION_DEFLATE),frame.size())
			events.clear()
		if player:
			for a in actors.values():
				a.visible = a.active and sees(player,a)
			update_ui(player)
		check_end()
	for a in actors.values():
		a.animate(dt)
	if player:
		var under:=factory.cutaway(player.position,dt)
		if under:
			for agent in actors.values():
				if agent!=player and agent.position.y>2.85:
					agent.visible=false
		fog.update(self,player,dt)
		for crate in crates.values():
			if crate.pos.y>2 and (multiplayer.is_server() or crate.has("known")):
				crate.mesh.visible=not under and (multiplayer.is_server() or crate.known)
		var aim:=Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not ui.visible
		var ergonomics:Dictionary=Armory.stats(player.bag[player.selected])
		var shock:=clampf(player.concussion*.4,0,1)
		aim_zoom=lerpf(aim_zoom,float(aim),1-exp(-dt*9/ergonomics.handling))
		camera.size=9.55+aim_zoom*1.35
		var goal:Vector3=player.position+Vector3.UP*24+look*(2.15+aim_zoom*2.9)
		goal+=Vector3(sin(elapsed*7.7),0,cos(elapsed*5.2))*.135*shock
		camera.position=camera.position.lerp(goal,1-exp(-dt*11/ergonomics.handling))
		sight.set_shader_parameter("trauma",clampf(shock+player.pain*.6+maxf(0,40-player.limbs[1])*.016,0,1))
		var size := get_viewport().get_visible_rect().size
		sight.set_shader_parameter("span",size*camera.size/size.y)
		sight.set_shader_parameter("center",Vector2(camera.position.x,camera.position.z))
		sight.set_shader_parameter("eye",Vector2(player.eye().x,player.eye().z))
		sight.set_shader_parameter("pain",player.pain)
		sight.set_shader_parameter("stress",player.suppression)
		sight.set_shader_parameter("facing",Vector2(-player.basis.z.x,-player.basis.z.z))
		sight.set_shader_parameter("torch",player.lamp and player.busy<=0)
		$Ears.position=player.position+Vector3.UP*1.35
		AudioManager.listen(player,dt)
		hud.update(self,player,Actions.options(self,player) if multiplayer.is_server() else remote_options)
		if player.active and elapsed>chime_at:
			for c in crates.values():
				if c.kind.begins_with("quest_") and c.mesh.visible and player.position.distance_to(c.pos)<3.9 and clear(player.eye(),c.pos+Vector3.UP*.4):
					AudioManager.play(c.pos,"quest")
					chime_at=elapsed+2.7
					break
	for light in lights:
		light.light_energy = (3.7 if randf()>.003 else .6) if power else 0
	beacon.light_energy=3+sin(Time.get_ticks_msec()*(.018 if player and player.job=="extract" else .006))*2

func read_input():
	var move := Vector2.ZERO
	var flags := 0
	if not ui.visible:
		move = Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))).limit_length()
		var mouse:=get_viewport().get_mouse_position()
		var half_size:=get_viewport().get_visible_rect().size*.5
		var ratio:=(mouse-half_size)/half_size
		look=Vector3(ratio.x,0,ratio.y).limit_length()
		var cursor := camera.project_ray_origin(mouse)
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			ignore_trigger=false
		aim_point = Vector3(cursor.x,1.25,cursor.z)
		var walkable:=ray(cursor,cursor+Vector3.DOWN*35,8)
		if not walkable.is_empty() and factory.alpha>.5:
			aim_point.y=walkable.position.y+1.25
		flags = int(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not ignore_trigger)+2*int(Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))+4*int(Input.is_key_pressed(KEY_SHIFT))+8*int(Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C))+16*int(Input.is_key_pressed(KEY_Q))+32*int(Input.is_key_pressed(KEY_E))
	if local==1:
		control(local,move,aim_point,flags)
	else:
		NetworkManager.controls.rpc_id(1,move,aim_point,flags)

func control(id,move,aim,flags):
	if actors.has(id):
		var a = actors[id]
		a.input=move
		a.aim=aim
		a.flags=(flags&63)|(a.flags&64)
		a.last_input=Time.get_ticks_msec()

func _input(e):
	if not player or not player.active:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_TAB,KEY_ESCAPE]:
			if ui.abandon.visible:
				ui.abandon.hide()
				get_viewport().set_input_as_handled()
				return
			if ui.popup.visible:
				ui.popup.hide()
				return
			ignore_trigger=true
			if ui.visible:
				send("close")
			ui.visible=not ui.visible
			ui.refresh()
			get_viewport().set_input_as_handled()
			return
		if ui.visible:
			ui.key(e.keycode)
			return
		if e.keycode>=KEY_1 and e.keycode<=KEY_9:
			send("slot",e.keycode-KEY_1)
		if e.keycode==KEY_F and not hud.rows.is_empty():
			var selected:Array=hud.rows[hud.cursor]
			send("context_"+str(selected[1]),selected[2])
		var commands := {KEY_L:"laser",KEY_T:"light",KEY_V:"melee",KEY_SPACE:"kick",KEY_G:"grenade",KEY_B:"mode",KEY_R:"check" if e.alt_pressed else ("emergency" if e.shift_pressed else "reload")}
		if commands.has(e.keycode):
			send(commands[e.keycode])
	if e is InputEventMouseButton and e.pressed and not ui.visible and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		hud.scroll(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
	if e is InputEventMouseButton and e.pressed and e.button_index==1 and not ui.visible:
		ignore_trigger=false
		send("shot")

func send(action:String,a:=-1,b:=-1,r:=false):
	if local==1:
		command(1,action,a,b,r)
	else:
		NetworkManager.order.rpc_id(1,action,a,b,r)

func command(id:int,action:String,i:int,j:int,r:bool):
	if input_queue.size()<64:
		input_queue.append([id,action,i,j,r])

func apply_order(id:int,action:String,i:int,j:int,r:bool):
	if not actors.has(id):
		return
	var a = actors[id]
	if not a.active:
		return
	if action=="close":
		a.opened=-1
		return
	if action=="abort":
		resolve(a,false)
		return
	if a.busy>0:
		if a.job=="search" and action=="shot":
			a.busy=0
			a.job=""
		elif a.job!="extract":
			return
	if action.begins_with("context_"):
		Actions.execute(self,a,action.trim_prefix("context_"),i)
		return
	match action:
		"melee":
			if a.cooldown<=0:
				start(a,"melee",.34)
		"shot": a.trigger_wait=.105
		"laser": a.laser=not a.laser
		"mode":
			if a.weapon_id in ["","Breacher","Sidearm"]:
				return
			a.automatic=not a.automatic
			sound(a.position,"empty",2)
		"light": a.lamp=not a.lamp
		"kick":
			for row in Actions.options(self,a):
				if row[1]=="breach":
					Actions.execute(self,a,"breach",row[2])
					return
		"check":
			var w: Dictionary=a.bag[a.selected]
			if Ammo.has(w.get("id","")):
				start(a,"check",.85)
		"reload","emergency":
			var w: Dictionary=a.bag[a.selected]
			if Ammo.has(w.get("id","")):
				var spec: Array=Ammo[w.id]
				var slot := Armory.ammo_slot(a.bag,w)
				if slot>=0 and w.get("rounds",spec[3])<spec[3]:
					start(a,action,(1.1 if action=="emergency" else 2.1)*Armory.stats(w).handling,slot)
				elif slot<0:
					sound(a.position,"empty",2,a.peer)
		"grenade":
			var slot := find(a,"grenade")
			if slot>=0:
				start(a,"throw",.48,slot)
		"slot":
			if i in [0,1,2]:
				var choice:int=Armory.WEAPONS[i]
				if not a.bag[choice].is_empty() and choice!=a.selected:
					a.selected=choice
					a.automatic=false
					start(a,"draw",.34)
			elif i>=3 and i<=8:
				var n:=3
				for k in range(8)+Armory.POCKETS:
					if a.bag[k].get("type","") in ["medical","ordnance"]:
						if i==n:
							use(a,k,-1)
							break
						n+=1
		"pack":
			if i in Armory.carried(a.bag):
				Armory.pack_magazine(a.bag,[],i)
		"use": use(a,i,j)
		"move","discard","quick","equip":
			var items: Array=[]
			if near(a,a.opened):
				items=crates[a.opened].items
			if action=="discard" and i>=0 and i<Armory.SIZE and not a.bag[i].is_empty():
				add_box(a.position,"ground",[a.bag[i]])
				a.bag[i]={}
			else:
				Grid.transfer(a.bag,items,action,i,j,r)
			if a.bag[a.selected].is_empty():
				var chosen:=Armory.select(a.bag,"",false)
				if chosen>=0:
					a.selected=chosen
		"unload":
			if i>=0 and i<Armory.SIZE and Ammo.has(a.bag[i].get("id","")):
				var spec: Array=Ammo[a.bag[i].id]
				var count:int=a.bag[i].get("rounds",spec[3])
				var slot:int=Grid.space(a.bag,LootDatabase.make_item(spec[0]),0,24)
				if slot>=0 and slot<24 and count>0:
					a.bag[slot]=LootDatabase.make_item(spec[0])
					a.bag[slot].rounds=count
					a.bag[slot].issued=a.bag[i].get("issued",false)
					a.bag[i].rounds=0

func toggle(d):
	d.collision_layer=4 if d.collision_layer==0 else 0
	d.visible=d.collision_layer!=0
	open_doors[doors.find(d)].visible=not d.visible and not d.has_meta("breached")
	rebuild()

func near(a,key) -> bool:
	return crates.has(key) and a.position.distance_to(crates[key].pos)<1.95 and clear(a.eye(),crates[key].pos+Vector3.UP*.45)

func find(a,id:String) -> int:
	for i in Armory.carried(a.bag):
		if a.bag[i].get("id","")==id:
			return i
	return -1

func use(a,i:int,j:int):
	if i<0 or i>=Armory.SIZE or a.bag[i].is_empty():
		return
	var item:Dictionary=a.bag[i]
	if item.type=="medical":
		if j<0:
			for k in 7:
				if can_treat(a,k,item.id) and (j<0 or a.limbs[k]<a.limbs[j]):
					j=k
		if j>=0 and j<7 and can_treat(a,j,item.id):
			start(a,"heal",2.5,i,j)
		else:
			sound(a.position,"empty",1,a.peer)
	elif item.type=="ordnance":
		start(a,"throw",.48,i)
	elif item.type=="ammunition":
		if Armory.can_load(a.bag[a.selected],item):
			start(a,"reload",2.1,i)
	elif item.type=="weapon" and i in [24,25,30]:
		a.selected=i
		a.automatic=false
		apply_order(a.peer,"reload",-1,-1,false)

func can_treat(a,j:int,id:String)->bool:
	if id=="medkit":
		return a.limbs[j]<100
	return a.wounds[j]=={"bandage":"Bleed","tourniquet":"Heavy bleed","splint":"Fracture"}.get(id,"-")

func start(a,job:String,time:float,i:=-1,j:=-1):
	a.busy=time
	a.job_length=time
	a.trigger_wait=0.0
	a.job=job
	a.source=i
	a.target=j
	if job not in ["extract","breach"]:
		sound(a.position,"reload" if job in ["reload","bot_reload","emergency","check","draw"] else "lid",4,a.peer)

func consume(a,i):
	if a.bag[i].quantity>1:
		a.bag[i].quantity-=1
	else:
		a.bag[i]={}

func complete(a):
	var i:int=a.source
	var j:int=a.target
	var w:Dictionary=a.bag[a.selected]
	match a.job:
		"melee","finish":
			Actions.strike(self,a,a.job=="finish")
		"breach":
			var d:StaticBody3D=doors[i]
			if d.visible and a.eye().distance_to(d.position)<2.15:
				d.set_meta("breached",true)
				d.set_meta("locked",false)
				toggle(d)
				Actions.knockdown(self,d,a)
				sound(d.position,"blast",24,a.peer)
		"search":
			if near(a,i):
				if crates[i].kind.begins_with("quest_") or crates[i].kind=="ground":
					var slot:=Grid.space(a.bag,crates[i].items[0],0,24)
					if slot>=0:
						a.bag[slot]=crates[i].items[0]
						Actions.message(a,"Recovered  ·  "+a.bag[slot].name)
						crates[i].mesh.queue_free()
						crates.erase(i)
					else:
						Actions.message(a,"Bag full")
				else:
					Art.searched(crates[i].mesh)
					a.opened=i
		"heal":
			var id:String=a.bag[i].id
			if can_treat(a,j,id):
				if id!="medkit":
					a.wounds[j]=""
				a.limbs[j]=mini(100,a.limbs[j]+(55 if id=="medkit" else 8))
				consume(a,i)
		"reload","emergency","bot_reload":
			if Armory.load_magazine(w,a.bag,i,a.job=="emergency"):
				sound(a.position,"gear/concrete/"+a.role,2,a.peer)
		"check":
			var ratio:=float(w.get("rounds",Ammo[w.id][3]))/float(Ammo[w.id][3])
			for n in maxi(1,ceili(3*ratio)):
				get_tree().create_timer(.14*n).timeout.connect(sound.bind(a.position,"empty",1))
		"throw":
			var end:Vector3=a.eye()+(a.aim-a.eye()).limit_length(12)
			var hit:=ray(a.eye(),end)
			end=hit.get("position",end)
			end=end.move_toward(a.eye(),.2)
			var ground:=ray(end+Vector3.UP*.4,end+Vector3.DOWN*7,9)
			end.y=ground.get("position",Vector3.ZERO).y+.2
			charges.append({"start":a.eye(),"end":end,"time":1.6,"mesh":Art.part(self,a.eye(),Vector3(.2,.13,.2),"545438",true,true)})
			consume(a,i)
		"extract": resolve(a,true)
	a.job=""

func simulate(a,dt):
	a.cooldown=maxf(0,a.cooldown-dt)
	a.recoil=move_toward(a.recoil,0,dt*.175)
	a.stagger=maxf(0,a.stagger-dt)
	a.stunned=maxf(0,a.stunned-dt)
	a.note_left=maxf(0,a.note_left-dt)
	a.concussion=maxf(0,a.concussion-dt)
	a.suppression=maxf(0,a.suppression-dt*.42)
	a.pain=maxf(0,a.pain-dt*.65)
	if tick%120==0:
		for i in 7:
			if "leed" in a.wounds[i]:
				a.wound(i,4 if a.wounds[i]=="Heavy bleed" else 2)
				mark(a.position,"581f18",.22)
	if not a.active:
		return
	if a.peer>0:
		if a.limbs[1]<45 and tick%150==0:
			sound(a.position,"breath",3,a.peer)
		var offset:Vector3=a.aim-a.position
		if Vector2(offset.x,offset.z).length()>.1:
			var sway:float=.0045*Armory.stats(a.bag[a.selected]).handling*(1.0+a.concussion*.43+(1-a.stamina)*2)
			a.rotation.y=atan2(-offset.x,-offset.z)+sin(elapsed*2.35)*sway
		a.sneaking=bool(a.flags&8)
		var lean:=.48*(int(bool(a.flags&32))-int(bool(a.flags&16)))
		var origin:Vector3=a.position+Vector3.UP*1.25
		a.lean=lean if clear(origin,origin+a.basis.x*lean) else 0
		var sprint:bool=(a.flags&4)!=0 and not a.sneaking and (a.flags&2)==0 and not a.winded and a.busy<=0 and not a.input.is_zero_approx() and a.trigger_wait<=0 and (a.flags&1)==0
		a.stamina=clampf(a.stamina+dt*(-.126 if sprint else .096),0,1)
		if a.stamina<=0:
			a.winded=true
		elif a.stamina>.3:
			a.winded=false
		if a.stamina<.23 and tick%78==0:
			sound(a.position,"breath",4,a.peer)
		var speed:=1.22 if a.sneaking else (5.45 if sprint else (1.72 if a.flags&2 else 2.62))
		if a.winded:
			speed*=.76
		if a.busy>0:
			speed*=.52
		if a.wounds[5]=="Fracture" or a.wounds[6]=="Fracture":
			speed*=.55
		if a.stagger>0:
			speed*=.65
		a.velocity=a.velocity.move_toward(Vector3(a.input.x,0,a.input.y)*speed,dt*(26 if not sprint else 16))
		if a.position.distance_to(evac)<1.8 and Vector2(a.velocity.x,a.velocity.z).is_zero_approx() and a.opened<0:
			if a.busy<=0:
				start(a,"extract",4)
			if tick%45==0:
				sound(evac,"beep",14)
		elif a.job=="extract":
			a.busy=0
			a.job=""
		if not near(a,a.opened):
			a.opened=-1
	a.velocity.y=-2.7 if not a.is_on_floor() else -.05
	var before:Vector3=a.position
	a.move_and_slide()
	a.travel=(a.position-before)/dt
	var distance:float=a.travel.length()*dt
	var previous_step:=floori(a.stride)
	var step_size:=lerpf(.86,1.52,smoothstep(1.25,5.45,a.travel.length()))
	if a.sneaking:
		step_size=.615
	a.stride+=distance/step_size
	if floori(a.stride)>previous_step:
		var surface:=floor_at(a.position)
		var gait:="quiet" if a.sneaking else ("run" if a.velocity.length()>4 else "walk")
		sound(a.position,"step/%s/%s/%s"%[surface,a.role,gait],a.velocity.length()*2,a.peer)
		if surface=="brush":
			sound(a.position,"brush/brush/"+a.role,7,a.peer)
		if surface=="glass":
			sound(a.position,"glass",7.5 if a.sneaking else 12.0,a.peer)
	if a.job=="search" and not near(a,a.source):
		a.busy=0
		a.job=""
	if a.busy>0:
		a.busy-=dt
		if a.busy<=0:
			complete(a)
			if not a.active:
				return
	if (a.busy<=0 or a.job=="extract") and a.cooldown<=0 and (a.trigger_wait>0 or (a.flags&64) or (a.flags&1 and a.automatic)):
		fire(a)
		a.trigger_wait=0
	a.trigger_wait=maxf(0,a.trigger_wait-dt)
	a.flags&=63

func fire(a):
	var w:Dictionary=a.bag[a.selected]
	if not Ammo.has(w.get("id","")):
		return
	var spec:Array=Ammo[w.id]
	a.cooldown=spec[4]
	w.rounds=int(w.get("rounds",spec[3]))
	if w.rounds<=0:
		if a.peer<0:
			var ammo:=Armory.ammo_slot(a.bag,w)
			if ammo>=0:
				start(a,"bot_reload",2.3,ammo)
			else:
				a.state="RETREAT"
				a.timer=4
				a.destination=a.position+a.basis.z*5
		else:
			sound(a.position,"empty",2)
		return
	w.rounds-=1
	a.shot_index+=1
	var stats:=Armory.stats(w)
	var effect:="carbine" if w.id in ["Scout","Sidearm"] else ("rifle" if spec[5]==1 else "shotgun")
	sound(a.position,"quiet" if stats.quiet else effect,11 if stats.quiet else 36,a.peer)
	if player and sees(player,a):
		Impact.eject(self,a.eye(),a.basis.x)
	var landing:Vector3=a.position+a.basis.x*randf_range(.4,1)
	var obstruction:=ray(a.eye(),landing+Vector3.UP*.1)
	if not obstruction.is_empty():
		landing=a.position
	get_tree().create_timer(.31).timeout.connect(drop_case.bind(landing,a.role))
	var spread:float=(.008 if a.flags&2 else .031)+a.recoil+a.travel.length()*.008+a.suppression*.03
	a.recoil=minf(.115,a.recoil+(.028 if w.id=="Scout" else .042)*float(stats.recoil))
	spread*=float(stats.handling)
	if a.sneaking:
		spread*=.7
	if a.wounds[3]=="Fracture" or a.wounds[4]=="Fracture":
		spread+=.039
	if a.peer<0:
		spread=Brain.STYLE[a.role][3]+a.suppression*.095+a.travel.length()*.02
	for pellet in spec[5]:
		var dir:Vector3=(-a.basis.z).rotated(Vector3.UP,randf_range(-spread,spread)+randf_range(-.012,.012)*spec[5])
		var pos:Vector3=a.eye()
		var aim:Vector3=a.memory+Vector3.UP*1.25 if a.peer<0 else a.aim
		var distance:=Vector2(pos.x-aim.x,pos.z-aim.z).length()
		if distance>.5:
			dir.y=clampf((aim.y-pos.y)/distance,-1.2,1.2)
			dir=dir.normalized()
		var excluded:Array[RID]=[a.get_rid()]
		var damage:float=spec[1]
		for bounce in 3:
			var hit:=ray(pos,pos+dir*36,15,excluded)
			if pellet==0 and bounce==0:
				var end:Vector3=hit.get("position",pos+dir*36)
				pressure(a,pos,end)
				var tracer_start:=pos+dir*minf(1.15,pos.distance_to(end)*.6)
				if player and sees(player,a):
					Impact.trace(self,tracer_start,end)
				events.append([tracer_start,"trace",end,0])
			if hit.is_empty():
				break
			var body=hit.collider
			if body is Actor:
				var limb:int=[0,1,1,1,2,3,4,5,6].pick_random()
				var armor:=0
				if limb==0 and not body.bag[26].is_empty():
					armor=2
				elif limb in [1,2] and not body.bag[27].is_empty():
					armor=3
				var protection:=.32 if armor>spec[2] else (.71 if armor>0 and armor==spec[2] else 1.0)
				a.hits[body.role]=int(a.hits.get(body.role,0))+1
				body.stagger=.124 if body.peer>0 else .19
				body.wound(limb,int(damage*protection*(2.5 if limb==0 else 1)))
				mark(body.position,"651e19",.42)
				if not body.active:
					if body.peer<0:
						a.kills+=1
					resolve(body,false)
				break
			if pellet==0:
				var material:String=body.get_meta("surface","wood" if body.collision_layer==4 else "concrete")
				sound(hit.position,"hit/"+material+"/"+a.role,10,a.peer)
				if material!="wood":
					Impact.sparks(self,hit.position,hit.normal)
					events.append([hit.position,"spark",hit.normal,0])
			mark(hit.position+hit.normal*.025,"1c1c19",.075)
			if body.collision_layer==4 and body.get_meta("surface","wood")=="wood":
				excluded.append(body.get_rid())
				damage*=.58
			elif absf(dir.dot(hit.normal))<.32 and randf()<.4:
				sound(hit.position,"deflect",16,a.peer)
				dir=dir.bounce(hit.normal)
				damage*=.45
			else:
				break
			pos=hit.position+dir*.035

func pressure(shooter,origin:Vector3,end:Vector3):
	for other in actors.values():
		if not other.active or other==shooter or not Brain.hostile(other,shooter):
			continue
		var point:=Geometry3D.get_closest_point_to_segment(other.eye(),origin,end)
		var d:float=point.distance_to(other.eye())
		if d<1.14 and clear(point,other.eye()):
			other.suppression=minf(1,other.suppression+.4*(1-d/1.14))
			if other.peer<0:
				Brain.investigate(other,origin,.65)

func floor_at(pos:Vector3)->String:
	if pos.y>.17:
		return "steel"
	for patch in factory.GLASS:
		if pos.distance_squared_to(patch)<.95:
			return "glass"
	if pos.z>=16:
		for bush in Art.BUSHES:
			if pos.distance_to(bush)<1.2:
				return "brush"
		return "soil"
	if absf(absf(pos.x)-12)<2 and absf(pos.z-13.4)<1.3:
		return "wood"
	if absf(pos.x+13.8)<1.3 and pos.z< -1.05 and pos.z> -5.5:
		return "steel"
	return "concrete"

func drop_case(pos:Vector3,role:String):
	mark(pos,"b88c41",.073)
	sound(pos,"case/"+floor_at(pos)+"/"+role,2)

func mark(pos:Vector3,color:String,size:float):
	pos.y=maxf(.04,pos.y)
	Art.part(self,pos,Vector3(size,size*.45,size),color,false,true)
	events.append([pos,color,size])

func sound(pos:Vector3,kind:String,radius:float,source:=0):
	play_event(pos,kind)
	events.append([pos,kind])
	for a in actors.values():
		if a.peer>=0 or not a.active or (actors.has(source) and not Brain.hostile(a,actors[source])) or a.position.distance_to(pos)>=radius:
			continue
		var reach:=radius
		if Engine.is_in_physics_frame() and not clear(a.eye(),pos+Vector3.UP*.85):
			reach*=.45
		if a.position.distance_to(pos)<reach:
			Brain.investigate(a,pos,1.0-a.position.distance_to(pos)/reach)

func play_event(pos:Vector3,kind:String):
	AudioManager.play(pos,kind)
	if kind not in ["rifle","carbine","shotgun","blast"] or not player or not clear(player.eye(),pos+Vector3.UP):
		return
	var wave:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(4,4)
	wave.mesh=plane
	wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.position=Vector3(pos.x,.085,pos.z)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/pressure.gdshader")
	wave.material_override=mat
	add_child(wave)
	var tween:=wave.create_tween()
	tween.tween_method(func(t:float):mat.set_shader_parameter("phase",t),0.0,1.0,.38)
	tween.tween_callback(wave.queue_free)

func resolve(a,escaped:bool):
	Outcome.resolve(self,a,escaped)

func check_end():
	for a in actors.values():
		if a.peer>0 and a.active:
			return
	ending=true
	Outcome.settle(self)
	if NetworkManager.guest and actors.has(NetworkManager.guest):
		NetworkManager.guest_profile=actors[NetworkManager.guest].profile.duplicate(true)
		NetworkManager.finish.rpc_id(NetworkManager.guest,NetworkManager.guest_profile)
	NetworkManager.pending={}
	NetworkManager.finish.call_deferred(player.profile)

func snapshot(id:int)->Dictionary:
	var p=actors[id]
	var contents:Array=crates[p.opened].items if crates.has(p.opened) else []
	var equipment:=[p.bag,p.opened,contents]
	if equipment!=last_gear_state:
		last_gear_state=equipment.duplicate(true)
		NetworkManager.equipment.rpc_id(id,p.bag,p.opened,contents)
	var views:={}
	var boxes:={}
	for a in actors.values():
		if a==p or (a.active and sees(p,a)):
			views[a.peer]=a.view()
	for k in crates:
		var c=crates[k]
		if c.pos.distance_to(p.position)<16 and clear(p.eye(),c.pos+Vector3.UP*.4):
			boxes[k]=[c.pos,c.kind,c.mesh.has_meta("unlatched"),c.pose]
	var fx:=[]
	for e in events:
		if e.size()==2 or clear(p.eye(),e[0]):
			fx.append(e)
	var grenades:=[]
	for bomb in charges:
		if clear(p.eye(),bomb.mesh.position):
			grenades.append(bomb.mesh.position)
	return {"actors":views,"boxes":boxes,"choices":Actions.options(self,p),"notice":[p.note,p.note_left],"locked":[doors[0].get_meta("locked"),doors[1].get_meta("locked")],"doors":[doors[0].visible,doors[1].visible],"breach":[doors[0].has_meta("breached"),doors[1].has_meta("breached")],"power":power,"events":fx,"active":p.active,"limbs":p.limbs,"wounds":p.wounds,"pain":p.pain,"stress":p.suppression,"grenades":grenades,"job":p.job}

func render_state(s:Dictionary):
	while remote_grenades.size()<s.grenades.size():
		remote_grenades.append(Art.part(self,Vector3.ZERO,Vector3(.2,.13,.2),"545438",true,true))
	for i in remote_grenades.size():
		remote_grenades[i].visible=i<s.grenades.size()
		if i<s.grenades.size():
			remote_grenades[i].position=s.grenades[i]
	for i in 2:
		doors[i].set_meta("locked",s.locked[i])
		if s.breach[i]:
			doors[i].set_meta("breached",true)
		if doors[i].visible!=s.doors[i]:
			toggle(doors[i])
	power=s.power
	for a in actors.values():
		a.visible=false
	for id in s.actors:
		var v=s.actors[id]
		if not actors.has(id):
			spawn(id,v[0],v[2])
			actors[id].collision_layer=0
		actors[id].display(v)
		actors[id].visible=true
	for k in crates:
		crates[k].known=s.boxes.has(k)
		crates[k].mesh.visible=crates[k].known
	for k in s.boxes:
		if not crates.has(k):
			var b=s.boxes[k]
			crates[k]={"mesh":Art.crate(self,b[0],b[1],b[3]),"items":[],"kind":b[1],"pos":b[0],"known":true}
		if s.boxes[k][2]:
			Art.searched(crates[k].mesh)
	player=actors[local]
	player.active=s.active
	remote_options=s.choices
	player.note=s.notice[0]
	player.note_left=s.notice[1]
	player.job=s.job
	if not received_gear.is_empty():
		player.bag=received_gear
	player.limbs=s.limbs
	player.wounds=s.wounds
	player.opened=received_container if crates.has(received_container) else -1
	player.pain=s.pain
	player.suppression=s.stress
	if player.opened>=0:
		crates[player.opened].items=received_loot
	for e in s.events:
		if e.size()==2:
			incoming_sounds.append(e)
		elif e.size()==4:
			if e[1]=="trace":
				Impact.trace(self,e[0],e[2])
			else:
				Impact.sparks(self,e[0],e[2])
		else:
			Art.part(self,e[0],Vector3(e[2],e[2]*.45,e[2]),e[1],false,true)
	update_ui(player)

func update_ui(a):
	if not a.active:
		ui.visible=false
		if not alert_light:
			alert_light=true
			var label:=Label.new()
			label.text="Raid ended for you. Waiting for partner."
			add_child(label)
			label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		return
	if a.opened!=last_open:
		last_open=a.opened
		if a.opened>=0:
			ui.page=0
			ui.visible=true
			ui.last=-1
	var items:Array=crates[a.opened].items if crates.has(a.opened) else []
	ui.container_title=str(crates[a.opened].kind).replace("_"," ").to_upper() if crates.has(a.opened) else "SEARCH"
	ui.sync(a.bag,items,a.limbs,a.wounds)

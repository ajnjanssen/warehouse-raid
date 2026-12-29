extends Node3D
# All joint positions are operator-local. The movement direction and aim are independent.
const Art=preload("res://scripts/industrial.gd")
const REGIONS=[
	Rect2(48,9,418,475),Rect2(551,6,429,490),Rect2(1045,28,459,459),
	Rect2(177,524,163,473),Rect2(610,561,315,412),Rect2(1181,523,190,490)]
const DYES={"Operator":"89997d","Scav":"d9906b","PMC":"9db6c6","Guard":"a79770","Raider":"c9a883","Boss":"ad6556"}
static var skins:Dictionary={}
static var molds:Dictionary={}
var torso:=Node3D.new()
var head:=Node3D.new()
var helmet:MeshInstance3D
var pack:MeshInstance3D
var carrier:MeshInstance3D
var gun:=Node3D.new()
var weapons:Dictionary={}
var arms:Array=[]
var legs:Array=[]
var stock:="Rifleman"
var kick:=0.0
var crouch:=0.0
var moving:=0.0
var running:=0.0
var aiming:=0.0
var action:=0.0
var direction:=Vector3.FORWARD
var elapsed:=0.0
var muzzle:=1.0
var band:MeshInstance3D
var muzzle_can:MeshInstance3D
var foregrip:MeshInstance3D
var rear:MeshInstance3D
var fall:=0.0
var headset:=Node3D.new()
var mask:MeshInstance3D
var goggles:MeshInstance3D

# Rounded volume with overhead projected UVs. Bake one shared mesh per garment.
static func shell(index:int)->ArrayMesh:
	if molds.has(index):
		return molds[index]
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rect:Rect2=REGIONS[index]
	var rings:=14
	var slices:=24
	var curve:=.88 if index in [0,5] else .64
	for j in range(rings+1):
		var theta:=PI*float(j)/rings
		for i in slices:
			var phi:=TAU*float(i)/slices
			var x:=cos(phi)*sin(theta)
			var y:=cos(theta)
			var z:=sin(phi)*sin(theta)
			var normal:=Vector3(x,y,z)
			var v:=Vector3(signf(x)*pow(absf(x),curve),signf(y)*pow(absf(y),curve),signf(z)*pow(absf(z),curve))
			if index==3:
				v.x*=.93+.09*cos(v.z*12.0)-.07*v.z
				v.y*=.94+.08*cos(v.z*16.0)
			if index==5:
				v.x*=.89-.11*v.z
			var uv:=rect.position+rect.size*(Vector2(.5,.5)+Vector2(v.x,v.z)*.50)
			surface.set_uv(uv/Vector2(1536,1024))
			surface.set_normal(normal)
			surface.add_vertex(v*.5)
	for j in rings:
		for i in slices:
			var a:=j*slices+i
			var b:=j*slices+(i+1)%slices
			for idx in [a,a+slices,b,b,a+slices,b+slices]:
				surface.add_index(idx)
	molds[index]=surface.commit()
	return molds[index]

static func garment(parent:Node3D,index:int,dye:String,size:Vector3,pos:=Vector3.ZERO)->MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	mesh.mesh=shell(index)
	var key:=str(index)+dye
	if not skins.has(key):
		var mat:=StandardMaterial3D.new()
		mat.albedo_texture=load("res://assets/operator.png")
		mat.albedo_color=Color(dye)
		mat.roughness=.87
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold=.43
		mat.emission_enabled=true
		mat.emission_texture=mat.albedo_texture
		mat.emission=Color(dye)
		mat.emission_energy_multiplier=.074
		skins[key]=mat
	mesh.material_override=skins[key]
	mesh.position=pos
	mesh.scale=size
	parent.add_child(mesh)
	return mesh

func build(role:String):
	var dye:String=DYES[role]
	scale=Vector3(1.14,1.0,1.14)
	Art.contact(self,Vector3(.025,.079,.075),1.45,1.8)
	add_child(torso)
	torso.add_child(head)
	head.add_child(headset)
	mask=Art.part(head,Vector3(0,-.045,-.145),Vector3(.302,.094,.186),"2b2b26",false,true)
	goggles=Art.part(head,Vector3(0,.073,-.207),Vector3(.323,.07,.092),"231e17",true)
	for side in [-1,1]:
		Art.part(headset,Vector3(side*.207,.047,0),Vector3(.101,.078,.167),"373933",true,true)
	add_child(gun)
	garment(torso,2,"665945",Vector3(.563,.42,.49),Vector3(0,-.08,.038))
	carrier=garment(torso,2,dye,Vector3(.68,.55,.57))
	pack=garment(torso,1,dye,Vector3(.545,.485,.36),Vector3(0,.01,.315))
	garment(head,0,"51473b" if role=="Scav" else "514d40",Vector3(.344,.313,.37))
	helmet=garment(head,0,dye,Vector3(.448,.34,.51),Vector3(0,.12,0))
	for side in [-1,1]:
		var upper:=garment(self,3,dye,Vector3(.26,.26,.4))
		var forearm:=garment(self,3,dye,Vector3(.195,.21,.4))
		var hand:=garment(self,4,"efefde",Vector3(.16,.155,.19))
		var shoulder:=garment(torso,3,dye,Vector3(.25,.275,.31),Vector3(side*.288,.09,-.02))
		shoulder.rotation.y=side*.16
		arms.append([upper,forearm,hand])
		var thigh:=garment(self,3,dye,Vector3(.24,.25,.5))
		var shin:=garment(self,3,"978e73",Vector3(.205,.215,.49))
		var boot:=garment(self,5,"ede5cf",Vector3(.217,.22,.41))
		var shadow:=Art.contact(self,Vector3.ZERO,.45,.68)
		legs.append([thigh,shin,boot,shadow])
		if role in ["PMC","Boss","Raider"]:
			Art.part(torso,Vector3(side*.316,.232,.0),Vector3(.14,.02,.062),"a34732" if role=="Boss" else "adb0a0")
	band=Art.part(torso,Vector3(-.338,.211,-.014),Vector3(.208,.055,.086),"b3a051")
	muzzle_can=Art.part(gun,Vector3.ZERO,Vector3(.117,.12,.258),"353530",true)
	foregrip=Art.part(gun,Vector3(0,-.021,-.51),Vector3(.163,.19,.148),"4a4937",true)
	rear=Art.part(gun,Vector3(0,0,.196),Vector3(.118,.107,.24),"746851",true)
	for id in ["Rifleman","Scout","Breacher","Sidearm","K47"]:
		weapons[id]=make_gun(id)

func make_gun(id:String)->Node3D:
	var root:=Node3D.new()
	gun.add_child(root)
	if id=="Sidearm":
		Art.part(root,Vector3(0,0,-.135),Vector3(.1,.135,.368),"333733",true)
		Art.part(root,Vector3(0,-.091,.02),Vector3(.098,.195,.112),"282622",true).rotation.x=.26
		Art.part(root,Vector3(0,.082,-.241),Vector3(.027,.038,.045),"ada78b",true)
		return root
	var length:=barrel_length(id)
	var wood:=id in ["Breacher","K47"]
	var short:=id=="Scout"
	var dark:="222522"
	Art.part(root,Vector3(0,.0,.13),Vector3(.108,.105,.32),"423c30" if wood else dark,true)
	Art.part(root,Vector3(0,0,-.14),Vector3(.135,.16,.34),"353935",true)
	Art.part(root,Vector3(0,-.13,-.22),Vector3(.096,.23,.12),dark,true).rotation.x=.18
	Art.part(root,Vector3(0,0,-length*.63),Vector3(.064,.07,length*.73),dark,true)
	Art.part(root,Vector3(0,0,-length*.52),Vector3(.112,.13,length*.37),"865235" if wood else "3b3d34",true)
	Art.part(root,Vector3(0,0,-length+.04),Vector3(.086,.08,.105),"191b19",true)
	if id=="K47":
		Art.part(root,Vector3(0,-.27,-.28),Vector3(.099,.19,.12),dark,true).rotation.x=.44
	elif wood:
		Art.part(root,Vector3(0,-.052,-.67),Vector3(.05,.06,.56),dark,true)
	else:
		Art.part(root,Vector3(0,.098,-.13),Vector3(.094,.075,.09 if short else .21),"131716",true)
		Art.part(root,Vector3(0,.141,-.15),Vector3(.055,.016,.06),"67685b",true)
	for i in 6:
		Art.part(root,Vector3(0,.065,-length*(.38+i*.052)),Vector3(.108,.014,.014),"5a5a4a",true)
	Art.part(root,Vector3(.083,0,-length*.63),Vector3(.062,.074,.165),"282820",true)
	return root

func barrel_length(id:String)->float:
	if id=="Sidearm":
		return .335
	return .69 if id=="Scout" else (1.04 if id=="Breacher" else .91)

static func link(limb:MeshInstance3D,a:Vector3,b:Vector3):
	var axis:=a-b
	var length:=axis.length()
	if length<.001:
		return
	var z:=axis/length
	var right:=Vector3.UP.cross(z)
	if right.length_squared()<.02:
		right=Vector3.RIGHT.slide(z)
	right=right.normalized()
	var up:=z.cross(right)
	limb.transform=Transform3D(Basis(right*limb.scale.x,up*limb.scale.y,z*(length+.102)),a.lerp(b,.5))

func pose(a,dt:float):
	elapsed+=dt
	var blend:=1.0-exp(-dt*14)
	var speed:float=a.travel.length()
	moving=lerpf(moving,clampf(speed*.94,0,1),blend)
	running=lerpf(running,clampf((speed-3.1)/2.3,0,1),blend)
	crouch=lerpf(crouch,float(a.sneaking),blend)
	aiming=lerpf(aiming,float(bool(a.flags&2)),blend)
	var handling:bool=a.busy>0 and a.job!="extract"
	action=lerpf(action,float(handling),blend)
	kick=maxf(0,kick-dt*7.7)
	if a.just_fired:
		kick=1.0
	if speed>.12:
		direction=(a.basis.inverse()*a.travel).normalized()
	var phase:float=a.stride*PI
	var bob:=cos(2*phase)*moving
	var shift:=sin(phase)*moving
	var breath:=sin(elapsed*2.35)*(.011-.008*aiming)
	var tilt:=.085*shift+.075*running
	var chest:=Vector3(a.lean/scale.x+.06*shift,1.23-.43*crouch-.045*bob+breath,-.04-.105*crouch-.055*running)
	torso.position=chest
	torso.rotation=Vector3(-.18-.27*crouch-.16*running+kick*.08,-.24+.12*shift-.16*aiming,-a.lean*.42+tilt)
	head.position=Vector3(-.062,.295,-.13-.048*aiming)
	head.rotation=Vector3(.18+.21*crouch+.1*kick,.25-.07*shift,.05*shift)
	helmet.visible=bool(a.outfit&1)
	carrier.visible=bool(a.outfit&2)
	pack.visible=bool(a.outfit&4)
	stock=a.weapon_id
	gun.visible=not stock.is_empty()
	for id in weapons:
		weapons[id].visible=id==stock
	muzzle=barrel_length(stock)+.12*int("barrel" in a.mods)
	muzzle_can.visible="suppressor" in a.mods or "barrel" in a.mods or "brake" in a.mods
	muzzle_can.position.z=-muzzle-.06
	muzzle+=.19*int("suppressor" in a.mods)
	foregrip.visible="angle" in a.mods or "grip" in a.mods or "handguard" in a.mods
	rear.visible="stock" in a.mods or "pad" in a.mods
	band.visible=bool(a.outfit&8)
	headset.visible=bool(a.outfit&16)
	mask.visible=bool(a.outfit&32)
	goggles.visible=bool(a.outfit&64)
	fall=move_toward(fall,1.0 if a.stunned>0 else 0.0,dt*5.5)
	rotation.x=-fall*1.44
	position.y=fall*.18
	var progress:float=clampf(1.0-a.busy/maxf(.01,a.job_length),0,1) if handling else 0.0
	var reach:=sin(PI*progress)
	var reload_action:bool=a.job in ["reload","bot_reload","emergency","check"]
	var takedown:bool=a.job in ["melee","finish"]
	if takedown:
		torso.position+=Vector3(0,-reach*.48,-reach*.37)
		torso.rotation.x-=reach*.74
	var lower:=action*(.48 if reload_action else .92)
	var aim_x:=.145-.118*aiming
	gun.position=chest+Vector3(aim_x+.03*shift, .09-.28*lower,-.305-.097*aiming+.097*kick+.10*running)
	if stock=="Sidearm":
		gun.position.z-=.21
	gun.rotation=Vector3(.155*kick-.48*running-lower,.045*shift+.62*running+lower*.8,-.52*action+.032*shift)
	for i in 2:
		var side:=float(i*2-1)
		var cycle:=phase+PI*i
		var forward:=cos(cycle)*moving*(.403+.17*running-.127*crouch)
		var lift:=maxf(0.0,-sin(cycle))*moving
		var hip:=Vector3(.145*side+.15*a.lean,.805-.31*crouch-.03*bob,.07)
		var foot:=Vector3((.264-.07*moving)*side,.11+lift*(.155+.12*running),.113+.355*side*(1.0-moving))+direction*forward
		var knee:=hip.lerp(foot,.5)+Vector3(side*(.108+crouch*.084),.07,-.14-.174*crouch-.11*lift)
		var leg:Array=legs[i]
		link(leg[0],hip,knee)
		link(leg[1],knee,foot)
		leg[2].position=foot
		leg[3].position=Vector3(foot.x,.081,foot.z)
		leg[3].scale=Vector3.ONE*(1.0-.33*lift)
		leg[2].rotation=Vector3(-lift*.35,-side*.14-clampf(direction.x*.43,-.5,.5)*moving,0)
		var arm:Array=arms[i]
		var shoulder:Vector3=torso.transform*Vector3(.285*side,.078,0)
		var hand:Vector3=gun.transform*Vector3(.029*side,.024,-.45*muzzle if i==0 else .015)
		if i==0 and handling:
			hand=hand.lerp(chest+Vector3(-.2,-.18,.075),reach)
		if not reload_action and handling:
			hand=hand.lerp(chest+Vector3(.11*side,-.125,-.38-.12*cos(progress*TAU*3)),action)
		if takedown:
			hand=chest+Vector3(side*.22,-.13-.87*reach,-.2-.86*reach)
		if stock.is_empty() and not handling:
			hand=chest+Vector3(.34*side,-.47,-.15+shift*side*.17)
		var elbow:=shoulder.lerp(hand,.46)+Vector3(.195*side,-.15,.135)
		link(arm[0],shoulder,elbow)
		link(arm[1],elbow,hand)
		arm[2].position=hand
		arm[2].rotation.y=atan2(elbow.x-hand.x,elbow.z-hand.z)

# Reuse the same uniform, helmet and pack after the actor drops its inventory.
static func fallen(body:Node3D,pose:Array):
	var dye:String=DYES[pose[0]]
	var kit:int=pose[2]
	body.rotation.y=pose[1]+.43
	Art.contact(body,Vector3(0,.067,.15),1.3,2.38)
	garment(body,2,dye,Vector3(.61,.32,.74),Vector3(0,.26,-.12))
	garment(body,0,dye if kit&1 else "624f3e",Vector3(.41,.34,.45),Vector3(-.083,.23,-.619)).rotation.y=-.63
	if kit&4:
		garment(body,1,dye,Vector3(.51,.25,.58),Vector3(.025,.43,-.11))
	for side in [-1,1]:
		var shoulder:=Vector3(.227*side,.23,-.324)
		var elbow:=Vector3(.497*side,.18,-.483 if side<0 else -.019)
		var hand:=Vector3(.368*side,.16,-.81 if side<0 else .307)
		link(garment(body,3,dye,Vector3(.245,.211,.46)),shoulder,elbow)
		link(garment(body,3,dye,Vector3(.187,.16,.41)),elbow,hand)
		garment(body,4,"beb8a8",Vector3(.16,.15,.19),hand)
		var hip:=Vector3(.128*side,.19,.154)
		var knee:=Vector3(.24*side,.21,.581)
		var foot:=Vector3(.387*side,.163,1.015)
		link(garment(body,3,dye,Vector3(.243,.244,.54)),hip,knee)
		link(garment(body,3,"827c62",Vector3(.214,.18,.51)),knee,foot)
		garment(body,5,"b6afa4",Vector3(.182,.206,.32),foot).rotation.y=side*2.7

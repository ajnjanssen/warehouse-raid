extends SubViewportContainer

signal selected(id:String)
const Art=preload("res://scripts/industrial.gd")
var IDs:=["workbench","med_station","intel_desk"]
var view:=SubViewport.new()
var room:=Node3D.new()
var eye:=Camera3D.new()
var centers:Array=[]
var lamps:Array=[]
var active:=0

func _ready():
	stretch=true
	custom_minimum_size=Vector2(480,224)
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	view.own_world_3d=true
	view.size=Vector2i(860,346)
	add_child(view)
	view.add_child(room)
	room.add_child(eye)
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.keep_aspect=Camera3D.KEEP_WIDTH
	eye.size=12.8
	eye.position=Vector3(0,7,9)
	eye.look_at(Vector3(0,.76,0))
	eye.current=true
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("111614")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy=.54
	environment.ambient_light_color=Color("c4c6b8")
	eye.environment=environment
	var floor_node:=Art.part(room,Vector3(0,-.12,0),Vector3(14,.23,7),"777264")
	var finish:StandardMaterial3D=floor_node.material_override.duplicate()
	finish.albedo_texture=load("res://assets/floor.png")
	finish.uv1_scale=Vector3.ONE*.32
	floor_node.material_override=finish
	Art.part(room,Vector3(0,1.8,-2.36),Vector3(14,3.8,.26),"494c43")
	for h in [2.4,2.63,2.8]:
		Art.part(room,Vector3(0,h,-2.08),Vector3(14,.125,.11),"80503b",true)
	for i in 3:
		var x:float=(i-1)*4.0
		var tier:int=GameManager.station_levels.get(IDs[i],0)
		var table:=Node3D.new()
		room.add_child(table)
		table.position.x=x
		centers.append(table.position+Vector3.UP*.96)
		for edge in [-1,1]:
			for z in [-.63,.63]:
				Art.part(table,Vector3(edge*1.41,.48,z),Vector3(.1,.96,.095),"364641",true)
		Art.part(table,Vector3(0,.964,0),Vector3(3.41,.12,1.67),"696456")
		Art.top(table,Vector3(0,1.032,0),3.41,1.67,2)
		Art.part(table,Vector3(-1.85,1.59,-1.98),Vector3(.18,3.2,.18),"393a35",true)
		Art.part(table,Vector3(0,2.26,-1.93),Vector3(2.91,.163,.26),"323532",true)
		Art.part(table,Vector3(0,2.26,-1.78),Vector3(2.64,.06,.048),"fae9c6",false,false,true)
		dress(table,i,tier)
		var light:=OmniLight3D.new()
		table.add_child(light)
		light.position=Vector3(0,2.82,-.26)
		light.omni_range=4.8
		light.light_energy=3.0
		light.light_color=[Color("ffcf92"),Color("e4f4ed"),Color("adc4b7")][i]
		light.shadow_enabled=true
		lamps.append(light)
		for shelf in tier:
			Art.part(table,Vector3(1-shelf*.69,.28,.6),Vector3(.63,.56,.61),"646455")
			Art.top(table,Vector3(1-shelf*.69,.565,.6),.65,.62,0)
		var plaque:=Label3D.new()
		table.add_child(plaque)
		plaque.text=GameManager.STATIONS[IDs[i]].name.to_upper()+"  /  "+str(tier)
		plaque.modulate=Color("edd196")
		plaque.font_size=29
		plaque.pixel_size=.009
		plaque.position=Vector3(0,.48,1.13)
		plaque.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		if IDs[0]=="generator":
			utility(table,i,tier)
		elif i==0:
			Art.part(table,Vector3(0,1.07,0),Vector3(2.91,.068,.92),"3b493d")
			Art.part(table,Vector3(-.25,1.19,.02),Vector3(1.75,.2,.26),"292a27",true)
			Art.part(table,Vector3(.99,1.19,.02),Vector3(.98,.074,.09),"1c201f",true)
			Art.part(table,Vector3(-.32,1.186,.297),Vector3(.26,.17,.465),"5c584c",true)
			for k in 6:
				Art.part(table,Vector3(.24+k*.077,1.137,-.3),Vector3(.036,.05,.22),"c1944e",true)
		elif i==1:
			Art.part(table,Vector3(-.54,1.22,0),Vector3(1.44,.38,1.04),"762c25")
			for pos in [-1.12,.04]:
				Art.part(table,Vector3(pos,1.27,0),Vector3(.09,.32,1.052),"482f24")
				Art.part(table,Vector3(pos,1.27,.53),Vector3(.106,.13,.025),"848071",true)
			Art.part(table,Vector3(-.54,1.22,.55),Vector3(.43,.066,.095),"282422")
			for angle in [0,PI/2]:
				Art.part(table,Vector3(-.54,1.42,0),Vector3(.163,.023,.723),"eee4cb").rotation.y=angle
			for k in 5:
				var pos:=Vector3(.55+k*.18,1.04,.2*sin(k))
				cylinder(table,pos,.079,.31,"805236")
				cylinder(table,pos+Vector3.UP*.08,.081,.16,"d6d6c6")
				cylinder(table,pos+Vector3.UP*.31,.064,.06,"5d706b")
		else:
			for k in [-.79,.79]:
				Art.part(table,Vector3(k,1.56,-.39),Vector3(1.43,.97,.12),"262a27")
				Art.part(table,Vector3(k,1.56,-.318),Vector3(1.26,.78,.024),"3c6259",false,false,true)
				for line in 7:
					Art.part(table,Vector3(k-.21,1.81-line*.084,-.302),Vector3(.51+.28*sin(line),.021,.02),"93b6a1",false,false,true)
			Art.part(table,Vector3(0,1.09,.46),Vector3(1.13,.089,.42),"222723")
			for row in 4:
				for key in 12:
					Art.part(table,Vector3(-.5+key*.09,1.15,.33+row*.085),Vector3(.076,.03,.067),"676964" if row else "494e46")
			Art.part(table,Vector3(.87,1.12,.47),Vector3(.22,.15,.34),"30322d",false,true)
	set_active(active)

func utility(table:Node3D,index:int,tier:int):
	if tier==0:
		Art.part(table,Vector3(0,1.06,0),Vector3(2.6,.044,1.23),"29435a")
		for n in 9:
			Art.part(table,Vector3(-1.04+.26*n,1.09,0),Vector3(.012,.009,1.09),"99b1bb")
		for n in 5:
			Art.part(table,Vector3(0,1.09,-.46+n*.23),Vector3(2.28,.009,.011),"99b1bb")
		return
	if index==0:
		for i in tier:
			var p:=Vector3(-1.05+i*1.04,1.47,0)
			Art.part(table,p,Vector3(.91,.83,1.26),"8a5e2c",true)
			for k in 6:
				Art.part(table,p+Vector3(-.26+.1*k,.09,.645),Vector3(.054,.46,.017),"242724")
			for k in [-.42,.42]:
				Art.part(table,p+Vector3(k,.49,0),Vector3(.062,.11,1.24),"282d2a",true)
			Art.part(table,p+Vector3(-.2,.31,.663),Vector3(.22,.05,.024),"9bc869",false,false,true)
			cylinder(table,p+Vector3(.22,.43,-.36),.108,.37,"34362f")
	elif index==1:
		for i in tier:
			var p:=Vector3(-1.05+i*1.06,1.17,0)
			Art.part(table,p,Vector3(.92,.26,.95),"6b4432",true)
			Art.part(table,p+Vector3(0,.35,-.3),Vector3(.47,.67,.29),"423f35",true)
			cylinder(table,p+Vector3(0,.1,.18),.37,.34,"333733")
			for j in 8:
				var tip:=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/8)*.26
				cylinder(table,p+tip+Vector3(0,.41,.18),.056,.12,"c18944")
	else:
		var frame:=Node3D.new()
		table.add_child(frame)
		frame.position=Vector3(0,1.53,0)
		frame.rotation.x=.44
		Art.part(frame,Vector3.ZERO,Vector3(3.21,.09,1.74),"a09f92",true)
		for x in 8:
			for z in 4:
				Art.part(frame,Vector3(-1.35+x*.386,.05,-.6+z*.4),Vector3(.37,.042,.38),"243951" if (x+z)%2 else "293c50",true)

func cylinder(parent:Node3D,p:Vector3,r:float,h:float,paint:String):
	var bottle:=MeshInstance3D.new()
	var shape:=CylinderMesh.new()
	shape.radial_segments=12
	shape.top_radius=r
	shape.bottom_radius=r
	shape.height=h
	bottle.mesh=shape
	bottle.position=p+Vector3.UP*h*.5
	bottle.material_override=Art.finish(paint)
	parent.add_child(bottle)

func dress(table:Node3D,station:int,tier:int):
	Art.contact(table,Vector3(0,.01,0),4.6,3.8)
	# Cabinets, drawer pulls and storage under the working surface.
	for j in 3:
		var p:=Vector3(-1.04,.22+j*.28,0)
		Art.part(table,p,Vector3(.68,.255,1.23),["384336","595e55","3e4945"][station],true)
		Art.part(table,p+Vector3(0,.025,.64),Vector3(.3,.03,.06),"8f8873",true)
	Art.part(table,Vector3(0,1.31,-1.64),Vector3(3.2,.098,.61),"605845")
	for j in 4+tier:
		var w:=.44 if station!=1 else .27
		var p:=Vector3(-1.29+j*.49,1.37,-1.62)
		if station==1:
			cylinder(table,p,.13,.24,"777b72")
			cylinder(table,p+Vector3.UP*.24,.135,.04,"75372b")
		else:
			Art.part(table,p+Vector3.UP*.12,Vector3(w,.24,.45),"4a533a" if station==0 else "6c6045")
			Art.part(table,p+Vector3(0,.13,.23),Vector3(.21,.084,.016),"baaf91")
			Art.top(table,p+Vector3.UP*.242,w,.45,0 if station==0 else 3)
	if IDs[0]=="generator":
		return
	var paper:=Node3D.new()
	table.add_child(paper)
	paper.position=Vector3(-1.34,1.1,.39)
	paper.rotation.y=.27
	Art.part(paper,Vector3.ZERO,Vector3(.43,.036,.64),"a49b7d")
	for i in 6:
		Art.part(paper,Vector3(0,.024,-.19+i*.07),Vector3(.32-.087*(i%2),.006,.013),"665c4a")
	if station==0:
		Art.part(table,Vector3(-.97,1.22,.04),Vector3(.42,.2,.39),"4b4130")
		Art.part(table,Vector3(-.63,1.19,.25),Vector3(.13,.14,.38),"262620",true).rotation.y=.35
		for i in 10:
			Art.part(table,Vector3(-.18+i*.068,1.305,.03),Vector3(.032,.024,.22),"50504a",true)
		Art.part(table,Vector3(1.18,1.139,.464),Vector3(.18,.16,.41),"383837",true).rotation.y=-.3
	if station==2:
		for j in 4:
			Art.part(table,Vector3(.78,1.79-j*.089,-.3),Vector3(1.08,.009,.01),"537268",false,false,true)
		for j in 18:
			var h:=.045+.245*absf(sin(j*.45)*cos(j))
			Art.part(table,Vector3(.27+j*.06,1.23+h*.5,-.294),Vector3(.032,h,.013),"c6be7c",false,false,true)

func set_active(index:int):
	active=index
	for k in lamps.size():
		lamps[k].light_energy=2.85 if k==index else 1.12

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var best:=INF
		for i in centers.size():
			var distance:float=event.position.distance_to(eye.unproject_position(centers[i]))
			if distance<best:
				best=distance
				active=i
		set_active(active)
		AudioManager.ui_sound(1)
		selected.emit(IDs[active])

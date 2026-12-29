extends RefCounted

static var finishes := {}

static func contact(parent:Node3D,p:Vector3,w:float,d:float)->MeshInstance3D:
	if not finishes.has("occlusion"):
		var shade:=ShaderMaterial.new()
		shade.shader=preload("res://shaders/contact.gdshader")
		finishes.occlusion=shade
	var node:=MeshInstance3D.new()
	var shape:=PlaneMesh.new()
	shape.size=Vector2(w,d)
	node.mesh=shape
	node.position=p
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override=finishes.occlusion
	parent.add_child(node)
	return node

static func top(parent:Node3D,p:Vector3,w:float,d:float,tile:int)->MeshInstance3D:
	var plate:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(w,d)
	plate.mesh=plane
	plate.position=p
	var key:="freight"+str(tile)
	if not finishes.has(key):
		var mat:=StandardMaterial3D.new()
		mat.albedo_texture=load("res://assets/warehouse.png")
		mat.uv1_scale=Vector3(.493,.493,1)
		mat.uv1_offset=Vector3(.003+float(tile%2)*.5,.003+float(tile/2)*.5,0)
		mat.roughness=.82
		mat.albedo_color=Color("c4cac6")
		finishes[key]=mat
	plate.material_override=finishes[key]
	parent.add_child(plate)
	return plate


static func finish(color: String,metal := false,lit := false) -> StandardMaterial3D:
	var key := color+str(metal)+str(lit)
	if finishes.has(key):
		return finishes[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.metallic = 0.62 if metal else 0.0
	m.roughness = 0.46 if metal else 0.89
	if lit:
		m.emission_enabled = true
		m.emission = m.albedo_color
	else:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.11
		var tex := NoiseTexture2D.new()
		tex.width = 128
		tex.height = 128
		tex.noise = noise
		tex.seamless = true
		tex.as_normal_map = true
		m.normal_enabled = true
		m.normal_texture = tex
		m.normal_scale = 0.35
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	finishes[key] = m
	return m

static func part(parent: Node3D,p: Vector3,s: Vector3,c: String,metal := false,round_shape := false,lit := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if round_shape:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 12
		sphere.rings = 6
		node.mesh = sphere
	else:
		node.mesh = BoxMesh.new()
	node.scale = s
	node.position = p
	node.material_override = finish(c,metal,lit)
	parent.add_child(node)
	return node

static func solid(root: Node3D,p: Vector3,s: Vector3,layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = p
	body.collision_layer = layer
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = s
	col.shape = shape
	body.add_child(col)
	root.add_child(body)
	return body

static func crate(root: Node3D,p: Vector3,kind: String,pose:Array=[]) -> Node3D:
	var body := Node3D.new()
	root.add_child(body)
	body.position = p
	contact(body,Vector3(0,.072,.05),1.85,1.35)
	if kind=="ground":
		part(body,Vector3(0,.14,0),Vector3(.58,.14,.41),"534f38",false,true)
		part(body,Vector3(0,.285,0),Vector3(.32,.021,.12),"cbc091")
	elif kind.begins_with("quest_"):
		part(body,Vector3(0,.15,0),Vector3(.68,.28,.48),"92845c",true)
		part(body,Vector3(0,.31,0),Vector3(.72,.055,.5),"cab880")
		part(body,Vector3(0,.17,0),Vector3(.12,.35,.525),"81412b")
		part(body,Vector3(.19,.35,0),Vector3(.17,.015,.22),"ece0c6")
	elif kind == "duffle":
		part(body,Vector3(0,.22,0),Vector3(1,.23,.55),"515038",false,true)
		part(body,Vector3(0,.46,0),Vector3(.62,.018,.02),"181914",false,true).name="Zipper"
		for x in [-.25,.25]:
			part(body,Vector3(x,.23,0),Vector3(.09,.24,.56),"282c24",false,true)
	elif kind == "filing_cabinet":
		part(body,Vector3(0,.64,0),Vector3(.8,1.28,.6),"454b47",true)
		part(body,Vector3(0,1.01,.22),Vector3(.71,.32,.6),"30302a",true).name="Drawer"
		for y in [.2,.62,1.04]:
			part(body,Vector3(0,y,.31),Vector3(.72,.37,.045),"61665a",true)
			part(body,Vector3(0,y,.36),Vector3(.22,.05,.06),"1f211f",true)
	elif kind == "scav_body":
		load("res://scripts/operator_rig.gd").fallen(body,pose)
	else:
		var tint := "934729" if kind=="toolbox" else "5d6046"
		part(body,Vector3(0,.3,0),Vector3(1.35,.55,.72),tint,true)
		part(body,Vector3(0,.6,0),Vector3(1.4,.09,.76),tint,true)
		for x in [-.48,.48]:
			part(body,Vector3(x,.36,0),Vector3(.08,.61,.8),"282a26",true)
		var lid:=Node3D.new()
		lid.name="Lid"
		body.add_child(lid)
		lid.position=Vector3(0,.67,-.4)
		top(lid,Vector3(0,.012,.4),1.4,.8,0)
		if kind=="toolbox":
			part(lid,Vector3(0,.035,.4),Vector3(.34,.05,.13),"c16240",true)
		part(body,Vector3(0,.655,0),Vector3(1.25,.01,.62),"171812")
		for x in [-.42,.42]:
			part(body,Vector3(x,.66,.396),Vector3(.09,.04,.06),"ad8852",true)
	return body

static func searched(body:Node3D):
	if body.has_meta("unlatched"):
		return
	body.set_meta("unlatched",true)
	var lid:=body.get_node_or_null("Lid")
	if lid:
		body.create_tween().tween_property(lid,"rotation:x",-1.92,.34).set_trans(Tween.TRANS_SINE)
	elif body.has_node("Drawer"):
		body.create_tween().tween_property(body.get_node("Drawer"),"position:z",.52,.24)
	elif body.has_node("Zipper"):
		body.create_tween().tween_property(body.get_node("Zipper"),"scale:z",.195,.25)

static func warehouse(root: Node3D):
	var floor_body := solid(root,Vector3(0,-.2,0),Vector3(42,.4,32))
	var tiles:=part(floor_body,Vector3.ZERO,Vector3(42,.4,32),"686964")
	var m:StandardMaterial3D=tiles.material_override.duplicate()
	m.albedo_texture=load("res://assets/floor.png")
	m.albedo_color=Color("bfc7c9")
	m.normal_scale=.11
	m.uv1_scale=Vector3.ONE*.224
	tiles.material_override=m
	grounds(root)
	for x in [-5,5]:
		for z in range(-15,16,2):
			part(root,Vector3(x,.011,z),Vector3(.09,.01,1.4),"b0904b")
	for spec in [[0,-16,42,.4],[-17.5,16,7,.4],[0,16,20,.4],[17.5,16,7,.4],[-21,21,.4,10],[21,21,.4,10],[0,26,42,.4],[-21,0,.4,32],[21,-12,.4,8],[21,0,.4,9],[21,12,.4,8]]:
		wall(root,spec)
	for x in [-7,7]:
		for z in [-11,0,11]:
			wall(root,[x,z,.42,8])
	for x in [-18,-10,10,18]:
		wall(root,[x,0,6,.45])
	for pos in [Vector3(-11.98,.71,9.1),Vector3(-11,.71,6),Vector3(12,.71,-9),Vector3(4,.71,4),Vector3(-3,.71,-4)]:
		var freight:=solid(root,pos,Vector3(1.7,1.42,1.4),4)
		for k in 7:
			part(freight,Vector3(0,k*.2-.6,0),Vector3(1.7,.19,1.4),"816440")
		for side in [-1,1]:
			part(freight,Vector3(.64*side,0,0),Vector3(.1,1.46,1.45),"493e30",true)
			part(freight,Vector3(0,.71,side*.54),Vector3(1.7,.07,.12),"a58558")
		top(freight,Vector3(0,.76,0),1.73,1.44,1)
	for x in [-17,0,17]:
		for z in [-9,9]:
			var rack := solid(root,Vector3(x,1,z),Vector3(3,2,1))
			rack.set_meta("surface","steel")
			for side in [-1,1]:
				for back in [-1,1]:
					part(rack,Vector3(side*1.43,0,back*.45),Vector3(.11,2.1,.11),"384648",true)
			for y in [-.87,-.08,.76]:
				part(rack,Vector3(0,y,0),Vector3(3,.1,1),"984f32",true)
				for k in [-1,0,1]:
					part(rack,Vector3(k*.91,y+.33,0),Vector3(.84,.55,.8),"806748")
					if y>.7:
						top(rack,Vector3(k*.91,y+.612,0),.84,.8,3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 190
	for i in 150:
		var at := Vector3(rng.randf_range(-20,20),.018,rng.randf_range(-15,15))
		if i%12==0:
			contact(root,at,1.1,.64).rotation.y=i
			contact(root,at+Vector3(.12,.001,-.07),.74,.47).rotation.y=i+.4
		else:
			part(root,at,Vector3(.13,.035,.07),"868174").rotation.y = i

static func wall(root: Node3D,s: Array):
	var size := Vector3(s[2],2.65,s[3])
	var body := solid(root,Vector3(s[0],1.325,s[1]),size)
	for i in 3:
		var margin:=.16*(3-i)
		var edge:=part(body,Vector3(0,-1.31+i*.002,0),Vector3(size.x+margin,.009,size.z+margin),"1a1914")
		var shade:=StandardMaterial3D.new()
		shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		shade.albedo_color=Color(.044,.04,.034,.21)
		edge.material_override=shade
		edge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part(body,Vector3.ZERO,size,"777973")
	part(body,Vector3(0,1.33,0),size*Vector3(1,.04,1),"242421",true)
	part(body,Vector3(0,-.95,0),Vector3(size.x+.04,.68,size.z+.04),"485048")
	part(body,Vector3(0,1.395,0),Vector3(size.x-.09,.038,size.z-.09),"716d60")
	for i in range(1,int(maxf(size.x,size.z)),3):
		var pos := Vector3(i-size.x*.5,0,0) if size.x>size.z else Vector3(0,0,i-size.z*.5)
		part(body,pos,Vector3(.54,2.72,.54),"535954",true)


const BUSHES=[Vector3(-12,0,18),Vector3(-16,0,22),Vector3(-6,0,20),Vector3(3,0,23),Vector3(12,0,19),Vector3(17,0,23)]
static func grounds(root:Node3D):
	var earth:=solid(root,Vector3(0,-.2,21),Vector3(42,.4,10))
	part(earth,Vector3.ZERO,Vector3(42,.4,10),"494537")
	var rng:=RandomNumberGenerator.new()
	rng.seed=743
	for center in BUSHES:
		for i in 28:
			var p:Vector3=center+Vector3(rng.randf_range(-1,1),.31,rng.randf_range(-.74,.74))
			var leaf:=part(root,p,Vector3(.34,rng.randf_range(.15,.43),.7),["485035","626742","343d2b"][i%3],false,true)
			leaf.rotation.y=rng.randf()*TAU
	for x in [-19,-15,-9,-3,1,7,10,16,19]:
		var trunk:=solid(root,Vector3(x,1.3,rng.randf_range(19,25)),Vector3(.65,2.6,.65),4)
		part(trunk,Vector3.ZERO,Vector3(.62,2.6,.62),"514431")
		for i in 9:
			var twig:=part(trunk,Vector3(0,.35+i*.09,0),Vector3(.3,.18,2.3-i*.14),"343f2b",false,true)
			twig.rotation.y=i*2.39
	for i in 210:
		var chip:=part(root,Vector3(rng.randf_range(-20,20),.025,rng.randf_range(16,25)),Vector3(.09,.035,.28),["81734d","5f593c","363825"][i%3])
		chip.rotation.y=i*2.39
	for i in 19:
		part(root,Vector3(-13.8,.028,-1.2-i*.23),Vector3(2.6,.04,.205),"424b46" if i%2 else "64685e",true)
	for i in 3:
		part(root,Vector3(-20.45+i*.21,.65,-8),Vector3(.16,.18,14),"8c5437",true)
	for west in [-1,1]:
		for i in 14:
			part(root,Vector3(west*12-1.95+i*.3,.036,15.9),Vector3(.16,.015,.6),"c49946").rotation.y=.52
		for i in 2:
			top(root,Vector3(west*12-1.0+i*2,.053,13.4),2,2.6,2)
	for row in [-5,5]:
		for i in 3:
			var stores:=Node3D.new()
			root.add_child(stores)
			stores.position=Vector3(6.11,.02,row+float(i-1)*.86)
			stores.rotation.y=rng.randf_range(-.16,.16)
			contact(stores,Vector3.ZERO,1.55,1.62)
			part(stores,Vector3(0,.18,0),Vector3(.82,.36,.78),"625e46")
			top(stores,Vector3(0,.371,0),.84,.8,3)

static func fixture(root:Node3D,x:float,z:float):
	part(root,Vector3(x,2.77,z),Vector3(.29,.12,2.23),"373c39",true)
	part(root,Vector3(x,2.849,z),Vector3(.097,.045,2.06),"c7c1aa",false,false,true)
	for k in [-.92,.92]:
		part(root,Vector3(x,2.89,z+k),Vector3(.24,.018,.095),"686258",true)

static func door_leaf(parent:Node3D):
	part(parent,Vector3.ZERO,Vector3(2,2.4,.24),"76563c")
	for y in [-.94,.94]:
		part(parent,Vector3(0,y,0),Vector3(2,.12,.27),"383932",true)
	part(parent,Vector3(.68,0,0),Vector3(.27,.12,.44),"baa476",true)
	top(parent,Vector3(0,1.205,0),1.98,.239,2)
	for x in [-.92,.9]:
		part(parent,Vector3(x,1.22,0),Vector3(.072,.044,.27),"3f3930",true)
	part(parent,Vector3(.66,1.236,0),Vector3(.16,.045,.36),"9a8b67",true)

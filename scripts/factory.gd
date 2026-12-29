extends Node3D
const Art=preload("res://scripts/industrial.gd")
const DECK=3.2
const GLASS=[Vector3(10.2,0,-4.05),Vector3(16.6,0,-7.45),Vector3(24.4,0,1.9)]
var overhead:=Node3D.new()
var fades:Array[StandardMaterial3D]=[]
var treads:Array[StandardMaterial3D]=[]
var edge_paint:Array[StandardMaterial3D]=[]
var alpha:=.055
var stairs_alpha:=.32
var scene:Node3D

func build(root:Node3D):
	scene=root
	root.add_child(self)
	add_child(overhead)
	var annex:=Art.solid(root,Vector3(27.5,-.2,0),Vector3(13,.4,32))
	var mat:=Art.finish("848b87").duplicate()
	mat.albedo_texture=load("res://assets/floor.png")
	mat.uv1_scale=Vector3.ONE*.15
	Art.part(annex,Vector3.ZERO,Vector3(13,.4,32),"41463f").material_override=mat
	for w in [[27.5,-16,13,.4],[27.5,16,13,.4],[34,0,.4,32],[27,1,7,.42],[32,1,3,.42]]:
		Art.wall(root,w)
	for x in [24,31]:
		for z in [-10,8]:
			motor(Vector3(x,0,z))
	for p in [Vector3(27,0,-13),Vector3(32,0,-3),Vector3(26,0,13),Vector3(-19,0,-4),Vector3(11,0,10)]:
		drum(p,"86462f")
		drum(p+Vector3(.88,0,.12),"495754")
	for x in [10,17]:
		desk(Vector3(x,0,-3))
	for p in [Vector3(-19,0,7),Vector3(-10,0,-13),Vector3(30,0,5),Vector3(22.8,0,-13)]:
		for i in 6:
			Art.part(self,p+Vector3(-.72+i*.29,.086,0),Vector3(.215,.15,1.1),"806444")
		for i in [-.43,.43]:
			Art.part(self,p+Vector3(0,.039,i),Vector3(1.7,.075,.15),"64533d")
	for data in [["B1   COLD", -14,-2],["02   OFFICE",14,-2],["03   TURBINES",27,-5],["LOADING", -15,14],["SERVICE",4,12],["04   PRESS",27,11]]:
		signage(data[0],Vector3(data[1],.035,data[2]))
	for z in [-8,7]:
		var light:=OmniLight3D.new()
		add_child(light)
		light.position=Vector3(27,5,z)
		light.omni_range=12
		light.light_energy=3.1
		light.light_color=Color("dfd0aa")
		light.shadow_enabled=true
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	for patch in GLASS:
		for i in 26:
			var radius:=rng.randf_range(.04,.93)
			var center:Vector3=patch+Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*radius
			var chip:=Art.part(self,center+Vector3.UP*.038,Vector3(rng.randf_range(.04,.19),.018,rng.randf_range(.028,.08)),["879c9c","adc3b6","515f61"][i%3],true)
			chip.rotation=Vector3(rng.randf_range(-.25,.25),rng.randf()*TAU,0)
	for k in 130:
		var edge:float=[-20.2,-7.55,7.6,20.36,33.3][k%5]
		var point:=Vector3(edge+rng.randf_range(-.31,.31),.027,rng.randf_range(-15,15))
		Art.part(self,point,Vector3(rng.randf_range(.04,.25),.044,.12),["696457","383731","a39679"][k%3]).rotation.y=rng.randf()*TAU
	platform(Vector3(0,DECK,0),Vector2(12,2.6))
	platform(Vector3(-3.1,DECK,2.15),Vector2(5.8,1.7))
	for spec in [[-6,.85,.1,4.3],[6,0,.1,2.6],[-1,-1.3,10,.1],[-2.08,3,3.8,.1],[-.2,2.15,.1,1.7],[2.9,1.3,6.2,.1]]:
		rail(Vector3(spec[0],DECK+.47,spec[1]),Vector3(spec[2],.94,spec[3]))
	stairs(-5,3,1)
	stairs(5,-1.3,-1)
	for x in [-5.8,5.8]:
		Art.solid(root,Vector3(x,1.5,0),Vector3(.22,3,.22))
		Art.part(self,Vector3(x,1.5,0),Vector3(.22,3,.22),"564536",true)
	for node in overhead.find_children("*","MeshInstance3D",true,false):
		var finish:StandardMaterial3D=node.material_override.duplicate()
		finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		node.material_override=finish
		var step:bool=absf(node.global_position.z)>3.06 if node.global_position.z>0 else node.global_position.z< -1.36
		if node.has_meta("edge_paint"):
			finish.albedo_color.a=.35
			edge_paint.append(finish)
			continue
		finish.albedo_color.a=stairs_alpha if step else alpha
		if step:
			treads.append(finish)
		else:
			fades.append(finish)

func platform(p:Vector3,size:Vector2):
	var deck:=Art.solid(overhead,p-Vector3.UP*.1,Vector3(size.x,.2,size.y),8)
	deck.set_meta("surface","steel")
	Art.part(deck,Vector3.ZERO,Vector3(size.x,.19,size.y),"48514c",true)
	for k in int(size.x*5):
		Art.part(deck,Vector3(k*.2-size.x*.5+.1,.102,0),Vector3(.17,.016,size.y-.04),"666960" if k%4 else "575953",true)
	for edge in [-1,1]:
		Art.part(deck,Vector3(0,.106,edge*(size.y*.5-.07)),Vector3(size.x,.018,.11),"bc9345").set_meta("edge_paint",true)

func rail(p:Vector3,size:Vector3):
	var body:=Art.solid(overhead,p,size,8)
	body.set_meta("surface","steel")
	for h in [0,.45]:
		Art.part(body,Vector3(0,h,0),Vector3(size.x,.065,size.z),"b58a43",true)
	var n:=ceili(maxf(size.x,size.z))
	for k in n+1:
		Art.part(body,Vector3(size.x if size.x>.2 else 0,0,size.z if size.z>.2 else 0)*(float(k)/n-.5),Vector3(.065,.95,.065),"515950",true)

func stairs(x:float,z:float,dir:float):
	var slope:=atan(DECK/6.0)*dir
	var p:=Vector3(x,DECK*.5,z+3*dir)
	var ramp:=Art.solid(self,p-Vector3.UP*.11,Vector3(2,.19,6.8),8)
	ramp.rotation.x=slope
	ramp.set_meta("surface","steel")
	for k in 20:
		var step:=Vector3(x,DECK*(1.0-(k+.5)/20.0),z+(.15+k*.3)*dir)
		Art.part(overhead,step-Vector3.UP*.075,Vector3(1.97,.145,.303),"535b58",true)
		Art.part(overhead,step+Vector3(0,.006,.13*dir),Vector3(1.89,.02,.046),"c59b56")
	for side in [-1,1]:
		var r:=Art.solid(overhead,p+Vector3(.97*side,.44,0),Vector3(.08,1.05,6.8),8)
		r.rotation.x=slope
		for h in [0,.44]:
			Art.part(r,Vector3(0,h,0),Vector3(.062,.065,6.8),"a97939",true)
		for i in range(-3,4):
			Art.part(r,Vector3(0,0,i),Vector3(.07,.96,.07),"4f5653",true)

func cutaway(p:Vector3,dt:float)->bool:
	# Keep ground-level lines of sight clear, including the approach to a bridge.
	var under:=p.y<2.1
	var next:=move_toward(alpha,lerpf(.055,1,smoothstep(1.7,2.95,p.y)),dt*6.2)
	var target:=lerpf(.32,1,smoothstep(.04,.7,p.y))
	if stairs_alpha!=target:
		stairs_alpha=target
		for mat in treads:
			mat.albedo_color.a=stairs_alpha
	if next!=alpha:
		alpha=next
		for mat in fades:
			mat.albedo_color.a=alpha
		for mat in edge_paint:
			mat.albedo_color.a=maxf(.35,alpha)
	return under

func signage(label:String,p:Vector3):
	var stencil:=Label3D.new()
	add_child(stencil)
	stencil.text=label
	stencil.pixel_size=.011
	stencil.font_size=42
	stencil.modulate=Color(.87,.75,.49,.61)
	stencil.outline_size=0
	stencil.position=p
	stencil.rotation.x=-PI/2
	stencil.shaded=true

func motor(p:Vector3):
	var base:=Art.solid(scene,p+Vector3.UP*.84,Vector3(2.5,1.68,2.1))
	base.set_meta("surface","steel")
	Art.part(base,Vector3.ZERO,Vector3(2.48,1.61,2.08),"354442",true)
	for i in 11:
		Art.part(base,Vector3(-.94+i*.129,.87,0),Vector3(.083,.16,1.64),"687570",true)
	for k in [-.59,.59]:
		Art.part(base,Vector3(.87,.85,k),Vector3(.56,.45,.56),"995f3e",true,true)
	Art.part(base,Vector3(.861,1.11,0),Vector3(.193,.16,1.24),"8d5a39",true)

func drum(p:Vector3,tint:String):
	var base:=Art.solid(scene,p+Vector3.UP*.625,Vector3(.78,1.25,.78))
	base.set_meta("surface","steel")
	for i in 4:
		var m:=MeshInstance3D.new()
		var barrel:=CylinderMesh.new()
		barrel.height=1.23 if i==0 else .046
		barrel.top_radius=.394 if i==0 else .412
		barrel.bottom_radius=barrel.top_radius
		m.mesh=barrel
		base.add_child(m)
		m.position.y=[0,.615,-.19,.233][i]
		m.material_override=Art.finish(tint if i==0 else "484640",true)
	Art.part(base,Vector3(0,.647,0),Vector3(.731,.014,.731),tint,true,true)
	Art.part(base,Vector3(.216,.672,.05),Vector3(.12,.049,.12),"302d23",true,true)

func desk(p:Vector3):
	var desk_body:=Art.solid(scene,p+Vector3.UP*.5,Vector3(2.21,1,.95))
	Art.part(desk_body,Vector3.ZERO,Vector3(2.2,.91,.94),"625744")
	Art.top(desk_body,Vector3(0,.48,0),2.2,.96,2)
	for k in 4:
		Art.part(desk_body,Vector3(-.74+k*.12,.51+.013*k,.04),Vector3(.336,.01,.46),"c4b998").rotation.y=k*.31
	Art.part(desk_body,Vector3(.43,.88,-.25),Vector3(.92,.66,.15),"242724",true)
	for k in 5:
		Art.part(desk_body,Vector3(.442,.51,.07+k*.058),Vector3(.686,.043,.05),"373734",true)

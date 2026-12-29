extends RefCounted

# Small rubble, spent cases and scorch trails are batched by district.
static func bit(batches:Dictionary,p:Vector3,s:Vector3,angle:float,c:String,flat:=false):
	var key:=Vector3i(floori(p.x/18),int(flat),floori(p.z/18))
	if not batches.has(key):
		batches[key]=[]
	var rot:=Basis(Vector3.UP,angle)
	if not flat:
		rot=rot.rotated(rot.x,sin(angle*12)*.17)
	batches[key].append([Transform3D(rot.scaled_local(s),p),Color(c)])

static func dress(root):
	var rng:=RandomNumberGenerator.new()
	rng.seed=4017
	var batches:={}
	var concrete:=ShaderMaterial.new()
	concrete.shader=preload("res://shaders/old_concrete.gdshader")
	var cap:=concrete.duplicate()
	cap.set_shader_parameter("wall",true)
	for node in root.get_children():
		if not node is StaticBody3D or node.get_child_count()<2:
			continue
		var s:Vector3=node.get_child(0).shape.size
		if node.position.y<0 and node.position.z!=21:
			node.get_child(1).material_override=concrete
		if not is_equal_approx(s.y,2.65):
			continue
		node.get_child(7).material_override=cap
		var axis:=Vector3.RIGHT if s.x>s.z else Vector3.BACK
		var side:=axis.cross(Vector3.UP)
		for j in ceili(maxf(s.x,s.z)*1.3):
			var pos:Vector3=node.position+axis*rng.randf_range(-.48,.48)*maxf(s.x,s.z)
			if j%2==0:
				bit(batches,Vector3(pos.x,2.747,pos.z),Vector3(.054,.009,.08)*rng.randf_range(.66,1.9),rng.randf()*6,"191913",true)
			var origin:=Vector3(pos.x,0,pos.z)+side*(1 if j%2 else -1)*rng.randf_range(.35,1.21)
			for k in rng.randi_range(2,7):
				var r:=rng.randf_range(.038,.24)
				bit(batches,origin+Vector3(rng.randf_range(-.29,.29),.032,rng.randf_range(-.31,.31)),Vector3(r,r*.43,r*.64),rng.randf()*TAU,["494336","716852","918674","433e37","a49b85"][k%5])
	for i in 156:
		var x:=rng.randf_range(-20,74)
		var z:=rng.randf_range(-54,15 if x<35 else 25)
		var p:=Vector3(x,.022,z)
		var stain:String=["4a2920","312c24","352821","20211c","56241b"][i%5]
		var dir:=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		for j in 17:
			var r:=rng.randf_range(.085,.8)/(1+j*.29)
			var drop:=p+dir*j*.056+Vector3(rng.randfn(0,.15),j*.00045,rng.randfn(0,.17))
			bit(batches,drop,Vector3(r,.006,r*rng.randf_range(.48,1.49)),rng.randf()*TAU,stain,true)
		for j in 10:
			var shell:=p+Vector3(rng.randfn(0,.62),.031,rng.randfn(0,.71))
			bit(batches,shell,Vector3(.028,.03,.095),rng.randf()*TAU,"b98f42")
		if i%3==0:
			for j in 4:
				bit(batches,p+Vector3(rng.randfn(0,.73),.035+j*.006,rng.randfn(0,.6)),Vector3(.21,.013,.29),rng.randf()*TAU,"b2a689")
		if i%4==0:
			for j in 6:
				bit(batches,p+Vector3(rng.randfn(0,.54),.055+j*.014,rng.randfn(0,.64)),Vector3(.15,.064,rng.randf_range(.37,1.56)),rng.randf()*TAU,"735137")
	# Braided hoses beside motors, maintenance strips, dropped tools and brass.
	for data in root.Plant.MACHINES+[[24,-10,"press"],[-17,9,"locker"],[-11,6,"crate"],[-17,-9,"locker"],[12,-9,"crate"],[4,4,"crate"],[-12,9,"crate"]]:
		var origin:=Vector3(data[0],.024,data[1])
		var length:float=2.3 if data[2]=="truck" else 1.65
		if data[2] in ["pump","press","lift","truck"]:
			for sign in [-1,1]:
				for j in 17:
					var v:=origin+Vector3(sign*length,.0,j*.212-1.74)
					bit(batches,v,Vector3(.32,.009,.145),-.56,"a87b38" if j%2 else "26251e")
		var angle:=rng.randf_range(-PI,PI)
		var heading:=Vector3.RIGHT.rotated(Vector3.UP,angle)
		var previous:=origin+heading*.74
		for i in 41:
			var u:=i*.153
			var knot:=origin+heading*(.81+.47*u+.65*sin(1.4*u))+heading.cross(Vector3.UP)*(.83*sin(u)+.49*cos(u*1.5))
			var diff:=knot-previous
			for j in 2:
				bit(batches,(previous+knot)*.5+Vector3(j*.049,.017+j*.003,0),Vector3(diff.length()+.018,.044,.043),atan2(-diff.z,diff.x),"22231e" if j==0 else "472e1c")
			previous=knot
		for j in 13:
			var v:=origin+Vector3(rng.randfn(0,1.2),.024,rng.randfn(0,1.34))
			bit(batches,v,Vector3(.135,.059,.074),rng.randf()*6.28,["5e5946","807c6d","857864"][j%3])
	# Broken lengths of gas main and retaining bands, with valve wheels.
	for spec in [[-19.8,11,0],[-8.1,-8,0],[-4.5,-18,1],[9,-52,1],[19.9,7,0],[-19.8,-27,0],[32.9,-41,0],[35.2,3,0],[46,-29.6,1],[73,-19,0],[56,24.5,1],[10.9,-43,0],[46,1,1]]:
		var unit:=Node3D.new()
		root.add_child(unit)
		unit.position=Vector3(spec[0],0,spec[1])
		unit.rotation.y=PI*.5*spec[2]
		for j in 3:
			var center:=Vector3((j-1)*.34,.26,0)
			root.Plant.cylinder(unit,center,.155,6.45-j*.46,["75432d","484c46","935337"][j]).rotation.x=PI*.5
			for z in [-2.4,-.78,1.8]:
				root.Plant.cylinder(unit,center+Vector3.BACK*z,.18,.13,"302e29").rotation.x=PI*.5
			root.Plant.cylinder(unit,center+Vector3.BACK*(3.23-j*.23),.127,.04,"201c1a").rotation.x=PI*.5
		for z in [-1.4,1.22]:
			root.Art.part(unit,Vector3(0,.15,z),Vector3(1.32,.19,.16),"282a26",true)
		root.Plant.cylinder(unit,Vector3(0,.52,-1.7),.09,.49,"464239")
		var ring:=MeshInstance3D.new()
		unit.add_child(ring)
		var rim:=TorusMesh.new()
		rim.inner_radius=.25
		rim.outer_radius=.31
		ring.mesh=rim
		ring.position=Vector3(0,.76,-1.7)
		ring.material_override=root.Art.finish("a04124",true)
		for j in 3:
			root.Art.part(unit,ring.position,Vector3(.52,.05,.04),"a04124",true).rotation.y=j*PI/3
	# Sandbag revetments with irregular seams and the occasional collapsed row.
	for spec in [[-18,13],[-12,-18],[9,-11],[29,14],[57,-36],[61,-50],[71,-31],[44,11],[39,-27],[5,-40],[21,-34],[67,7],[-2,11],[9,1]]:
		for j in 8:
			var p:=Vector3(spec[0]+(j%3-1)*.84+(j/3)*.06,.105+(j/3)*.163,spec[1]+rng.randf_range(-.11,.11))
			var scale:=Vector3(.99,.31,.59)
			var bag:MeshInstance3D=root.Art.part(root,p,scale,"82714f" if j%2 else "675b3f",false,true)
			bag.rotation.y=rng.randf_range(-.19,.18)
			bit(batches,p+Vector3.UP*.158,Vector3(.47,.012,.02),.14,"55462f")
		root.Art.contact(root,Vector3(spec[0],.019,spec[1]),4.1,1.55)
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.93
	var disk:=CylinderMesh.new()
	disk.height=1
	disk.top_radius=.5
	disk.bottom_radius=.5
	disk.radial_segments=7
	var block:=BoxMesh.new()
	for key in batches:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=disk if key.y else block
		batch.instance_count=batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,batches[key][i][0])
			batch.set_instance_color(i,batches[key][i][1])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=batch
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override=mat
		root.add_child(node)

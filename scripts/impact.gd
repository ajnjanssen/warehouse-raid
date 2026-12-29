extends RefCounted
const Art=preload("res://scripts/industrial.gd")

static func trace(world,start:Vector3,end:Vector3):
	var dist:=start.distance_to(end)
	if dist<.45:
		return
	var tracer:=Art.part(world,start,Vector3(.022,.023,minf(.68,dist*.32)),"f6c880",false,false,true)
	tracer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tracer.look_at(end)
	var tween:=tracer.create_tween()
	tween.tween_property(tracer,"position",end,clampf(dist/160,.043,.115))
	tween.tween_callback(tracer.queue_free)

static func sparks(world,pos:Vector3,normal:Vector3):
	var spray:=CPUParticles3D.new()
	world.add_child(spray)
	spray.position=pos+normal*.042
	spray.direction=normal
	spray.spread=58
	spray.explosiveness=1
	spray.lifetime=.26
	spray.amount=7
	spray.one_shot=true
	spray.mesh=BoxMesh.new()
	spray.material_override=Art.finish("ffa84c",false,true)
	spray.scale_amount_min=.013
	spray.scale_amount_max=.039
	spray.initial_velocity_min=1.6
	spray.initial_velocity_max=4.2
	spray.gravity=Vector3.DOWN*10
	spray.finished.connect(spray.queue_free)
	spray.restart()

static func eject(world,pos:Vector3,right:Vector3):
	var casing:=RigidBody3D.new()
	casing.collision_layer=0
	casing.collision_mask=13
	casing.mass=.014
	casing.position=pos
	casing.physics_material_override=PhysicsMaterial.new()
	casing.physics_material_override.bounce=.36
	var shape:=CollisionShape3D.new()
	shape.shape=SphereShape3D.new()
	shape.shape.radius=.035
	casing.add_child(shape)
	Art.part(casing,Vector3.ZERO,Vector3(.046,.044,.108),"bd9353",true)
	world.add_child(casing)
	casing.linear_velocity=right*randf_range(1.2,2.1)+Vector3.UP*.56
	casing.angular_velocity=Vector3(10,6,9)
	world.get_tree().create_timer(3.0).timeout.connect(casing.queue_free)

static func surface_mark(parent:Node3D,pos:Vector3,color:String,size:float)->MeshInstance3D:
	if color not in ["581f18","651e19","611c15","221f17"]:
		return Art.part(parent,pos,Vector3(size,size*.45,size),color,false,true)
	var decal:=MeshInstance3D.new()
	var shape:=PlaneMesh.new()
	shape.size=Vector2.ONE*size*2.7
	decal.mesh=shape
	decal.position=pos+Vector3.UP*.009
	decal.rotation.y=fposmod(pos.x*39.79+pos.z*24.36,TAU)
	decal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/impact_stain.gdshader")
	mat.set_shader_parameter("tint",Color(color))
	mat.set_shader_parameter("seed_value",fposmod(pos.x*9.4+pos.z*12.3,61.0))
	decal.material_override=mat
	parent.add_child(decal)
	return decal

# Short emissive cores surrounded by a longer dust and ember plume.
static func flare(world,pos:Vector3,forward:Vector3,blast:=false,quiet:=false):
	var root:=Node3D.new()
	world.add_child(root)
	root.global_position=pos
	var radius:=1.0 if blast else (.075 if quiet else .32)
	var pulse:=Node3D.new()
	root.add_child(pulse)
	var core:=Art.part(pulse,Vector3.ZERO,Vector3.ONE*radius*1.12,"fff6b8",false,true,true)
	core.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in (21 if blast else 8):
		var dir:=forward.rotated(Vector3.UP,k*2.4+randf_range(-.13,.13)) if blast else forward.rotated(Vector3.UP,(k-3.5)*.37)
		var dist:float=randf_range(1.25,2.95) if blast else radius*randf_range(1.05,2.4)
		var tint:String=("ff8626" if k%2 else "ffd064") if blast else ("ffb141" if k%2 else "fff7d4")
		var ray:=Art.part(pulse,dir*dist*.49,Vector3(radius*(.045 if blast else .17),radius*.09,dist),tint,false,true,true)
		ray.look_at(root.global_position+dir*6)
		ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp:=OmniLight3D.new()
	root.add_child(lamp)
	lamp.position.y=.6
	lamp.light_color=Color("ffb154")
	lamp.omni_range=7 if blast else (1.0 if quiet else 3.7)
	lamp.light_energy=24 if blast else (1.2 if quiet else 9.0)
	var duration:=.24 if blast else .103
	var tween:=root.create_tween()
	tween.set_parallel()
	tween.tween_property(pulse,"scale",Vector3.ONE*.008,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(lamp,"light_energy",0.,duration*1.5)
	if blast:
		world.paint(pos-Vector3.UP*.455,"221f17",1.65)
		var smoke:=MeshInstance3D.new()
		root.add_child(smoke)
		var cloud:=PlaneMesh.new()
		cloud.size=Vector2(7.5,7.5)
		smoke.mesh=cloud
		smoke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.scale=Vector3.ONE*.15
		smoke.position.y=.38
		smoke.rotation.y=randf_range(-PI,PI)
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/blast.gdshader")
		smoke.material_override=mat
		tween.tween_method(func(t:float):mat.set_shader_parameter("phase",t),0.,1.,1.4)
		tween.tween_property(smoke,"scale",Vector3.ONE,.87).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tween.tween_property(smoke,"position:y",1.94,1.3)
		for j in 14:
			var dir:=Vector3.RIGHT.rotated(Vector3.UP,TAU*j/14)
			sparks(world,pos+dir*.41,dir+Vector3.UP*.36)
	tween.chain().tween_callback(root.queue_free)

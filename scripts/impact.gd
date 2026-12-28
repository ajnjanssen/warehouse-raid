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

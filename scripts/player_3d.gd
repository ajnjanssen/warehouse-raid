extends CharacterBody3D

const Art = preload("res://scripts/industrial.gd")
const PARTS = ["Head","Thorax","Stomach","Left arm","Right arm","Left leg","Right leg"]
var bag: Array = []
var profile := {}
var limbs := [100,100,100,100,100,100,100]
var wounds := ["","","","","","",""]
var role := "Operator"
var peer := 0
var active := true
var input := Vector2.ZERO
var aim := Vector3.ZERO
var flags := 0
var cooldown := 0.0
var busy := 0.0
var job := ""
var source := -1
var target := -1
var opened := -1
var selected := 24
var automatic := false
var lamp := false
var laser := false
var sneaking := false
var lean := 0.0
var stride:=.52
var travel:=Vector3.ZERO
var stamina:=1.0
var winded:=false
var job_length:=0.0
var shot_index:=0
var seen_shot:=0
var just_fired:=false
var weapon_id:=""
var outfit:=0
var recoil:=0.0
var kills:=0
var hold_id:=-1
var hold_time:=0.0
var hold_key:=""
var fatal_gun:Dictionary={}
var kill_range:=0.0
const CHAIN_WINDOW:=6.0
const HEALTH={"Scav":72,"PMC":100,"Guard":105,"Raider":118,"Boss":158}
var vitality:=100
var post:=Vector3.ZERO
var melee_lock:=0.0
var chain:=0
var peak_chain:=0
var chain_until:=0.0
var chain_xp:=0
var last_attacker:=0
var last_hit_at:=-20.0
var last_hit_part:=1
var last_hit_weapon:=""
var last_hit_distance:=0
var cause:=""
var abandoned:=false
var next_ping:=0.0
var auto_load:=false
var policy_ids:Array=[]
var damage:=[0,0,0,0,0,0,0]
var hits:Dictionary={}
var stunned:=0.0
var impulse:=Vector3.ZERO
var concussion:=0.0
var mods:Array=[]
var contact_id:=0
var alert_until:=0.0
var note:=""
var note_left:=0.0
var trigger_wait:=0.0
var burst:=0
var volley_delay:=0.0
var stagger:=0.0
var suppression:=0.0
var fatigue:=0.0
var pain := 0.0
var last_input := 0
var state := "PATROL"
var memory := Vector3.ZERO
var destination := Vector3.ZERO
var timer := 0.0
var detection := 0.0
var route := PackedVector2Array()
var next_path := 0.0
var model:=preload("res://scripts/operator_rig.gd").new()
var gun:Node3D=model.gun
var beam := SpotLight3D.new()
var flash := OmniLight3D.new()
var dot: MeshInstance3D
var dust := CPUParticles3D.new()
var smoke := CPUParticles3D.new()

func _ready():
	vitality=HEALTH.get(role,100)
	post=position
	collision_layer = 2
	collision_mask = 15
	floor_snap_length=.46
	floor_max_angle=.72
	floor_constant_speed=true
	var col := CollisionShape3D.new()
	col.shape = CapsuleShape3D.new()
	col.shape.radius = .32
	col.shape.height = 1.76
	col.position.y = .88
	add_child(col)
	add_child(model)
	model.build(role)
	gun.add_child(beam)
	beam.position.z = -.48
	beam.rotation.x = -.16
	beam.spot_angle = 14
	beam.spot_range = 16
	beam.light_energy = 7.6
	beam.shadow_enabled = true
	beam.light_color = Color("fff1cb")
	gun.add_child(flash)
	gun.add_child(smoke)
	smoke.position.z=-1.1
	smoke.mesh=SphereMesh.new()
	smoke.amount=7
	smoke.emitting=false
	smoke.one_shot=true
	smoke.lifetime=.32
	smoke.explosiveness=.9
	smoke.direction=Vector3.FORWARD
	smoke.initial_velocity_min=.4
	smoke.initial_velocity_max=1.6
	smoke.scale_amount_min=.045
	smoke.scale_amount_max=.15
	smoke.gravity=Vector3.UP*2
	var mat:=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(.62,.61,.58,.17)
	smoke.material_override=mat
	flash.position.z = -1.12
	flash.light_color = Color("ffae57")
	flash.omni_range = 3
	flash.light_energy = 0
	dot = Art.part(model,Vector3.ZERO,Vector3(.08,.04,.08),"e33b26",false,true,true)
	beam.add_child(dust)
	dust.mesh = SphereMesh.new()
	dust.amount = 18
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(.6,.4,2)
	dust.position.z = -3
	dust.gravity = Vector3(0,-.06,0)
	dust.scale_amount_min = .008
	dust.scale_amount_max = .018
	dust.local_coords = true
	dust.emitting=false
	beam.visible=false
	dot.visible=false

func eye() -> Vector3:
	return position + Vector3.UP*1.25 + transform.basis.x*lean

func update_gear():
	weapon_id=bag[selected].get("id","")
	mods=bag[selected].get("mods",["device"])
	if "device" not in mods:
		lamp=false
		laser=false
	outfit=int(not bag[26].is_empty())+2*int(not bag[27].is_empty())+4*int(not bag[29].is_empty())+8*int(not bag[33].is_empty())+16*int(not bag[31].is_empty())+32*int(not bag[32].is_empty())+64*int(not bag[34].is_empty())

func animate(delta: float):
	if not visible or not active:
		seen_shot=shot_index
		return
	just_fired=shot_index!=seen_shot
	seen_shot=shot_index
	model.pose(self,delta)
	var raised:bool=gun.visible and (busy<=0 or job=="extract") and model.running<.48
	beam.visible=lamp and raised
	beam.position.z=-model.muzzle*.6
	smoke.position.z=-model.muzzle
	flash.position.z=-model.muzzle
	dust.emitting=beam.visible
	if just_fired:
		var forward:Vector3=-global_basis.z
		preload("res://scripts/impact.gd").flare(get_parent(),gun.to_global(Vector3(0,0,-model.muzzle)),forward,false,"suppressor" in mods)
		smoke.restart()
		flash.light_energy=7.5
	else:
		flash.light_energy=maxf(0,flash.light_energy-delta*120)
	dot.visible=laser and raised
	if dot.visible:
		var end := eye()-transform.basis.z*16
		var q := PhysicsRayQueryParameters3D.create(eye(),end,13)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		dot.global_position = hit.get("position",end)+transform.basis.z*.04

func wound(index: int,amount: int):
	damage[index]+=mini(limbs[index],amount)
	if index==0 and amount>=12:
		concussion=4.5
	limbs[index] = maxi(0,limbs[index]-amount)
	pain = 1
	if amount>10:
		wounds[index] = "Fracture" if index>=3 and randf()<.35 else ("Heavy bleed" if amount>38 else "Bleed")
	if peer<0:
		# Limb wounds still affect the AI. Every hit also counts toward incapacitation.
		vitality=maxi(0,vitality-amount)
		active=vitality>0
	elif limbs[0]<=0 or limbs[1]<=0 or limbs.reduce(func(a,b):return a+b)<380:
		active = false

func view() -> Array:
	return [position,rotation.y,role,travel,lamp,laser,lean,sneaking,busy,shot_index,
		weapon_id,outfit,stride,flags&2,job,job_length,selected,automatic,mods,stunned,stamina,concussion,vitality]

func display(v: Array):
	position=v[0]
	rotation.y=v[1]
	travel=v[3]
	lamp=v[4]
	laser=v[5]
	lean=v[6]
	sneaking=v[7]
	busy=v[8]
	shot_index=v[9]
	weapon_id=v[10]
	outfit=v[11]
	stride=v[12]
	flags=v[13]
	job=v[14]
	job_length=v[15]
	selected=v[16]
	automatic=v[17]
	mods=v[18]
	stunned=v[19]
	stamina=v[20]
	concussion=v[21]
	vitality=v[22]

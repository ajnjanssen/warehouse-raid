extends Node

const Sounds=preload("res://scripts/sfx.gd")
# Relative boot pitch, step gain and equipment movement gain.
const ROLES={"Operator":[1.0,0,-15],"Scav":[1.055,-1,-11],"PMC":[.96,-2,-18],"Raider":[.925,1,-10],"Guard":[.97,0,-13],"Boss":[.87,2,-7]}
const COUNTS={"concrete":8,"steel":6,"wood":6,"soil":6,"cloth":4,"rifle":4}
var last_take:Dictionary={}
var beds: Array[AudioStreamPlayer]=[]
var room:=AudioEffectReverb.new()
var bank:Dictionary={}
var listener:Node3D
var dice:=RandomNumberGenerator.new()

func _ready():
	dice.randomize()
	for name in COUNTS:
		for i in COUNTS[name]:
			load_clip(name+str(i))
	for id in ["brass","reload","door","shotgun","blast"]:
		load_clip(id)
	var bus:=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus,"Warehouse")
	AudioServer.add_bus_effect(bus,room)
	room.dry=1
	room.wet=.18
	room.damping=.58
	room.predelay_msec=23
	var foley:=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(foley,"Footsteps")
	AudioServer.set_bus_send(foley,"Warehouse")
	var tone:=AudioEffectEQ6.new()
	for i in 6:
		tone.set_band_gain_db(i,[-7.5,-4.8,-1.0,1.5,2.7,.5][i])
	AudioServer.add_bus_effect(foley,tone)

func stop():
	for track in beds:
		if is_instance_valid(track):
			track.stop()
			track.stream=null
	beds.clear()
	listener=null

func start(root:Node):
	stop()
	root.tree_exiting.connect(stop,CONNECT_ONE_SHOT)
	for key in ["hall","cellar","forest"]:
		var track:=AudioStreamPlayer.new()
		var wav:AudioStreamWAV=load("res://assets/audio/"+key+".wav")
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin=0
		wav.loop_end=int(wav.get_length()*wav.mix_rate)
		track.stream=wav
		track.volume_db=-65
		root.add_child(track)
		track.play(dice.randf_range(0,12))
		beds.append(track)

func listen(a:Node3D,dt:float):
	listener=a
	var pos:=a.global_position
	var outside:=smoothstep(14.4,17.8,pos.z)
	var basement:float=(1.0-smoothstep(-8.6,-6.8,pos.x))*(1.0-smoothstep(-3.2,.3,pos.z))
	var weights:=[1.0-basement-outside,basement,outside]
	for i in beds.size():
		var bed:=beds[i]
		var amplitude:=lerpf(db_to_linear(bed.volume_db),sqrt(maxf(0,weights[i]))*.34,1-exp(-dt*3.1))
		bed.volume_db=linear_to_db(maxf(.0001,amplitude))
	room.wet=.115+.17*basement-.105*outside
	room.room_size=.69+.19*basement-.48*outside

func load_clip(id:String)->AudioStream:
	if not bank.has(id):
		bank[id]=load("res://assets/audio/field/"+id+".wav")
	return bank[id]

func take(group:String)->AudioStream:
	var n:=dice.randi_range(0,COUNTS[group]-1)
	if n==last_take.get(group,-1):
		n=(n+1)%int(COUNTS[group])
	last_take[group]=n
	return load_clip(group+str(n))

func play(at:Vector3,kind:String):
	var args:=kind.split("/")
	var effect:=args[0]
	var surface:=args[1] if args.size()>1 else "concrete"
	var role:Array=ROLES.get(args[2] if args.size()>2 else "Operator",ROLES.Operator)
	var occluded:=false
	if Engine.is_in_physics_frame() and is_instance_valid(listener) and listener.global_position.distance_to(at)>1.2:
		var query:=PhysicsRayQueryParameters3D.create(listener.global_position+Vector3.UP*1.1,at+Vector3.UP*.65,5)
		occluded=not listener.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	var variation:=dice.randf_range(.968,1.032)
	match effect:
		"step":
			var quiet:=args[3]=="quiet"
			var fast:=args[3]=="run"
			var gain:float=-10+role[1]+(-10 if quiet else (3 if fast else 0))+dice.randf_range(-1.3,1.3)
			var pitch:float=variation*role[0]*(1.065 if fast else .98)
			var outside:=surface in ["soil","brush"]
			emit_at(at,take("concrete"),gain-(7 if outside else 0),pitch,occluded,16,"Footsteps")
			if surface!="concrete":
				emit_at(at,take("soil" if outside else surface),gain-(2 if outside else 6),pitch,occluded,16,"Footsteps")
			if not quiet and dice.randf() < (.53 if fast else .23):
				emit_at(at,take("cloth"),gain+role[2]-1,variation,occluded,10)
		"gear","lid","brush":
			emit_at(at,take("cloth"),-9 if effect!="gear" else role[2],variation*(.82 if effect=="brush" else 1.0),occluded,10)
		"case":
			if surface in ["soil","brush"]:
				emit_at(at,take("soil"),-27,1.35,occluded,4)
			else:
				emit_at(at,load_clip("brass"),-22 if surface=="wood" else -15,variation*(1.15 if surface=="steel" else .89),occluded,9)
		"hit":
			match surface:
				"wood":emit_at(at,take("wood"),-7,1.45*variation,occluded,15)
				"steel":emit_at(at,take("steel"),-7,1.56*variation,occluded,18)
				_:emit_at(at,take("concrete"),-8,1.74*variation,occluded,15)
		"beep":emit_at(at,Sounds.beep(),-7,1,occluded,14)
		"empty":emit_at(at,Sounds.empty(),-10,1,occluded,5)
		"boss":emit_at(at,take("cloth"),-1,.69,occluded,23)
		"breath":emit_at(at,Sounds._noise(.46,.13,5),-15,.85,occluded,4)
		"rifle","carbine":emit_at(at,take("rifle"),-.5,variation*(1.06 if effect=="carbine" else .84),occluded,42)
		"blast","shotgun":emit_at(at,load_clip(effect),-2,variation,occluded,48)
		"reload","door":emit_at(at,load_clip(effect),-7,variation,occluded,16)

func emit_at(at:Vector3,clip:AudioStream,gain:float,pitch:float,blocked:bool,distance:float,bus:="Warehouse"):
	var voice:=AudioStreamPlayer3D.new()
	voice.stream=clip
	voice.volume_db=gain-(10 if blocked else 0)
	voice.pitch_scale=pitch
	voice.unit_size=3.0
	voice.max_distance=distance
	voice.bus=bus
	if blocked:
		voice.attenuation_filter_cutoff_hz=1350
		voice.attenuation_filter_db=-23
	get_tree().current_scene.add_child(voice)
	voice.global_position=at
	voice.finished.connect(voice.queue_free)
	voice.play()
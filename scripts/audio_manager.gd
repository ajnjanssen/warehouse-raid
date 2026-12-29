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
var menu_bed:=AudioStreamPlayer.new()
var fade:Tween
var last_click:=0
var muffle:=AudioEffectLowPassFilter.new()
var ringing:=0.0
const OPTIONS_FILE="user://presentation.cfg"
var options:={"music":.38,"shake":.82,"numbers":true,"file":""}
var score:=AudioStreamPlayer.new()
var duck_left:=0.0
var duck_db:=0.0
var in_raid:=false
var monitor:=false
var silent:=false
var audio_root:Node
var previews:Dictionary={}
var alert_clips:Dictionary={}

func _ready():
	dice.randomize()
	add_child(score)
	score.volume_db=-72
	var config:=ConfigFile.new()
	if config.load(OPTIONS_FILE)==OK:
		for key in options:
			options[key]=config.get_value("local",key,options[key])
	if not options.file.is_empty() and FileAccess.file_exists(options.file):
		load_music(options.file)
	if not score.stream:
		for suffix in ["ogg","mp3","wav"]:
			var path:String="res://assets/audio/raid."+suffix
			if ResourceLoader.exists(path) and load_music(path):
				break
	AudioServer.add_bus_effect(0,AudioEffectLimiter.new())
	add_child(menu_bed)
	var path:="res://assets/audio/theme.wav"
	menu_bed.stream=load(path if ResourceLoader.exists(path) else "res://assets/audio/hall.wav")
	menu_bed.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	menu_bed.stream.loop_end=int(menu_bed.stream.get_length()*menu_bed.stream.mix_rate)
	menu_bed.volume_db=-65
	get_tree().node_added.connect(bind_control)
	for name in COUNTS:
		for i in COUNTS[name]:
			load_clip(name+str(i))
	for id in ["brass","reload","door","shotgun","blast"]:
		load_clip(id)
	var bus:=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus,"Warehouse")
	AudioServer.add_bus_effect(bus,room)
	muffle.cutoff_hz=20000
	AudioServer.add_bus_effect(bus,muffle)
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
	for key in ["Gunfire","Signals"]:
		var idx:=AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(idx,key)
		AudioServer.set_bus_send(idx,"Warehouse")
	for key in ["accept","objective","extract","paid","kill","down"]:
		previews[key]=confirmation(key)
	previews.flyby=air_pass()
	previews.punch=report_tail()
	for role in ROLES:
		alert_clips[role]=radio(role)

func persist():
	var config:=ConfigFile.new()
	for key in options:
		config.set_value("local",key,options[key])
	config.save(OPTIONS_FILE)

func load_music(path:String)->bool:
	var clip:AudioStream
	if path.begins_with("res://") and ResourceLoader.exists(path):
		clip=load(path)
	elif FileAccess.file_exists(path):
		match path.get_extension().to_lower():
			"mp3":clip=AudioStreamMP3.load_from_file(path)
			"ogg":clip=AudioStreamOggVorbis.load_from_file(path)
			"wav":clip=AudioStreamWAV.load_from_file(path)
	if not clip or clip.get_length()<=0:
		return false
	if clip is AudioStreamWAV:
		clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
		clip.loop_begin=0
		clip.loop_end=roundi(clip.get_length()*clip.mix_rate)
	else:
		clip.loop=true
	score.stream=clip
	score.volume_db=-72
	options.file=path
	return true

func duck(seconds:float):
	duck_left=maxf(duck_left,seconds)

func _process(dt):
	duck_left=maxf(0,duck_left-dt)
	duck_db=move_toward(duck_db,12.0 if duck_left>0 else 0.0,dt*(260 if duck_left>0 else 12))
	if not score.stream:
		return
	var active:bool=(in_raid or monitor) and (monitor or not silent) and options.music>0
	if active and not score.playing:
		score.play()
	var goal:float=-12.5+linear_to_db(maxf(.001,options.music))-duck_db if active else -72.0
	score.volume_db=move_toward(score.volume_db,goal,dt*(250 if active and duck_left>0 else 52))
	if not active and score.volume_db<=-71 and score.playing:
		score.stop()

func stop():
	audio_root=null
	in_raid=false
	duck_left=0
	for track in beds:
		if is_instance_valid(track):
			track.stop()
			track.stream=null
	beds.clear()
	listener=null
	muffle.cutoff_hz=20000
	ringing=0.0

func start(root:Node):
	stop()
	in_raid=true
	monitor=false
	audio_root=root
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
	var shock:=clampf(a.concussion*.36,0,1)
	muffle.cutoff_hz=lerpf(20000,1120,shock)
	if shock>.45 and ringing<=.45:
		emit_at(a.position,Sounds._tone(2850,2.4,.15,1.9),-19,1,false,5,"Master")
	ringing=shock
	var pos:=a.global_position
	var outside:=smoothstep(14.4,17.8,pos.z)*(1.0-smoothstep(20.0,24.0,pos.x))
	var basement:float=(1.0-smoothstep(-8.6,-6.8,pos.x))*(1.0-smoothstep(-3.2,.3,pos.z))
	var weights:=[1.0-basement-outside,basement,outside]
	for i in beds.size():
		var bed:=beds[i]
		var amplitude:=lerpf(db_to_linear(bed.volume_db),sqrt(maxf(0,weights[i]))*.235,1-exp(-dt*3.1))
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
	var distance:=listener.global_position.distance_to(at) if is_instance_valid(listener) else 0.0
	if effect in ["alert","raise","pin","incoming","bounce","whizz","blast","rifle","shotgun","carbine","quiet"] and distance<25:
		duck(.98)
	elif effect=="step" and distance>1.3 and distance<12:
		duck(.39)
	match effect:
		"alert":
			var faction:String=args[2] if args.size()>2 else "Scav"
			emit_at(at,alert_clips[faction],-6,variation,occluded,30,"Signals")
			match faction:
				"Scav":emit_at(at,take("steel"),-4,1.3,occluded,22,"Signals")
				"Boss":emit_at(at,load_clip("door"),-1,.61,occluded,28,"Signals")
				_:emit_at(at,load_clip("reload"),-4,role[0]*1.16,occluded,24,"Signals")
		"raise":
			emit_at(at,Sounds._clicks(),0,1.19,occluded,21,"Signals")
			emit_at(at,take("cloth"),-9,1.52,occluded,18,"Signals")
		"pin":
			emit_at(at,load_clip("brass"),-3,1.36,occluded,22,"Signals")
			emit_at(at,Sounds._clicks(),-3,.78,occluded,22,"Signals")
		"incoming":emit_at(at,previews.flyby,-5,variation,occluded,18,"Signals")
		"bounce":
			emit_at(at,take("steel"),-1,1.36,occluded,22,"Signals")
			emit_at(at,load_clip("brass"),-2,.82,occluded,22,"Signals")
		"whizz":
			emit_at(at,previews.flyby,0,variation*2.35,false,9,"Signals")
		"rattle":
			emit_at(at,take("steel"),-7,1.33,occluded,9)
			emit_at(at,Sounds._clicks(),-6,.81,occluded,9)
		"impact":
			emit_at(at,take("concrete"),-3,.75,occluded,13)
			emit_at(at,take("cloth"),-7,1.32,occluded,10)
		"quest":emit_at(at,Sounds.beep(),-22,1.62,occluded,5)
		"deflect":emit_at(at,load_clip("brass"),-8,variation*1.35,occluded,20)
		"glass":
			emit_at(at,take("soil"),-11,1.47*variation,occluded,14,"Footsteps")
			emit_at(at,load_clip("brass"),-17,dice.randf_range(1.6,2.1),occluded,13,"Footsteps")
		"quiet":emit_at(at,take("rifle"),-13,variation*.79,occluded,23)
		"step":
			var quiet:=args[3]=="quiet"
			var fast:=args[3]=="run"
			var gain:float=-10+role[1]+(-10 if quiet else (3 if fast else 0))+dice.randf_range(-1.3,1.3)
			var pitch:float=variation*role[0]*(1.065 if fast else .98)
			var outside:=surface in ["soil","brush"]
			var material:="soil" if outside else ("concrete" if surface=="glass" else surface)
			emit_at(at,take(material),gain,pitch,occluded,16,"Footsteps")
			if not quiet and dice.randf() < (.53 if fast else .23):
				emit_at(at,take("cloth"),gain+role[2]-1,variation,occluded,10)
		"gear","lid","brush":
			emit_at(at,take("cloth"),-9 if effect!="gear" else role[2],variation*(.82 if effect=="brush" else 1.0),occluded,10)
		"case":
			if surface in ["soil","brush","glass"]:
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
		"rifle","carbine":
			var pitch:=variation*(1.06 if effect=="carbine" else .84)
			emit_at(at,take("rifle"),-2.5,pitch,occluded,84,"Gunfire")
			emit_at(at,previews.punch,-5.5,pitch,occluded,55,"Gunfire")
		"blast","shotgun":emit_at(at,load_clip(effect),-3.5,variation,occluded,84,"Gunfire")
		"reload","door":emit_at(at,load_clip(effect),-7,variation,occluded,16)

func emit_at(at:Vector3,clip:AudioStream,gain:float,pitch:float,blocked:bool,distance:float,bus:="Warehouse"):
	var voice:=AudioStreamPlayer3D.new()
	voice.stream=clip
	voice.volume_db=gain-(8 if blocked else 0)
	if is_instance_valid(listener) and listener.outfit&16 and bus=="Footsteps":
		voice.volume_db+=2.2
	voice.pitch_scale=pitch
	voice.unit_size=7.8 if bus=="Gunfire" else (6.6 if bus=="Signals" else 3.0)
	voice.max_distance=distance
	voice.bus=bus
	if bus=="Gunfire" or bus=="Signals":
		voice.max_db=0
	if blocked:
		voice.attenuation_filter_cutoff_hz=1350
		voice.attenuation_filter_db=-23
	var parent:=audio_root if is_instance_valid(audio_root) else get_tree().current_scene
	if not parent:
		voice.free()
		return
	parent.add_child(voice)
	voice.global_position=at
	voice.finished.connect(voice.queue_free)
	voice.play()

func lobby(on:bool):
	monitor=false
	if fade and fade.is_valid():
		fade.kill()
	if on and not menu_bed.playing:
		menu_bed.play()
	fade=create_tween()
	fade.tween_property(menu_bed,"volume_db",-18.0 if on else -72.0,1.15)
	if not on:
		fade.tween_callback(menu_bed.stop)

func bind_control(node:Node):
	if node is PopupMenu and not node.has_meta("popup_sound"):
		node.set_meta("popup_sound",true)
		node.id_pressed.connect(func(_id):ui_sound(1))
	if node is BaseButton and not node.has_meta("click_link"):
		node.set_meta("click_link",true)
		node.mouse_entered.connect(ui_sound.bind(0))
		node.pressed.connect(ui_sound.bind(1))

func ui_sound(tone:int):
	if tone==0 and Time.get_ticks_msec()-last_click<90:
		return
	last_click=Time.get_ticks_msec()
	var voice:=AudioStreamPlayer.new()
	add_child(voice)
	voice.stream=Sounds.empty() if tone<2 else take("cloth")
	voice.pitch_scale=[.72,1.14,1.55][tone]
	voice.volume_db=[-30,-23,-17][tone]
	voice.finished.connect(voice.queue_free)
	voice.play()
# Short filtered noise with a falling pitch as the projectile passes.
func air_pass()->AudioStreamWAV:
	var data:=PackedFloat32Array()
	data.resize(8600)
	var energy:=0.0
	for i in data.size():
		var t:=float(i)/data.size()
		var wave:=sin(PI*t)
		energy=lerpf(energy,dice.randf_range(-1,1),.064+.24*wave)
		data[i]=(energy+sin(440*t-148*t*t)*.092)*wave*wave
	return Sounds._wav(data)

func report_tail()->AudioStreamWAV:
	var data:=PackedFloat32Array()
	data.resize(8379)
	var body:=0.0
	for i in data.size():
		var t:=i/22050.0
		body=lerpf(body,dice.randf_range(-1,1),.084)
		var pulse:=sin(TAU*(91*t+1.6*(1-exp(-38*t))))
		data[i]=clampf((body*1.52+.29*pulse)*exp(-15*t)*minf(1,500*t),-.72,.72)
	return Sounds._wav(data)

func confirmation(kind:String)->AudioStreamWAV:
	var pulses:Array={"accept":[485,850],"objective":[820,1120,1470],"extract":[690,940,1380,1620],"paid":[1250,970,1650],"kill":[1450,560],"down":[360,245,130]}[kind]
	var data:=PackedFloat32Array()
	data.resize(int(22050*(.33+.098*pulses.size())))
	for k in pulses.size():
		var hz:float=pulses[k]
		for i in 6950:
			var t:=i/22050.0
			var edge:=minf(1,t*360)
			var body:=sin(TAU*hz*t)*.46+sin(TAU*(hz*2.013)*t)*.1
			data[i+2160*k]+=edge*(body*exp(-19*t)+dice.randf_range(-.17,.17)*exp(-108*t))
	return Sounds._wav(data)

func confirm(kind:String):
	if not previews.has(kind):
		return
	duck(.8)
	var voice:=AudioStreamPlayer.new()
	add_child(voice)
	voice.stream=previews[kind]
	voice.volume_db=-11
	if kind=="kill":
		voice.pitch_scale=1.48
	elif kind=="down":
		voice.pitch_scale=.62
	voice.finished.connect(voice.queue_free)
	voice.play()

# Each unit uses a different radio squelch, burst spacing and pitch sweep.
func radio(role:String)->AudioStreamWAV:
	var data:=PackedFloat32Array()
	data.resize(16540)
	var signature:Array={
		"PMC":[[0,1160,.069],[.12,1460,.095]],
		"Scav":[[0,460,.27]],
		"Boss":[[0,240,.29],[.33,190,.31]],
		"Guard":[[0,520,.11],[.18,685,.11]],
		"Raider":[[0,920,.058],[.10,830,.06],[.20,730,.12]],
		"Operator":[[0,780,.09]]}[role]
	for burst in signature:
		var noise:=0.0
		var prev:=0.0
		for i in int(burst[2]*22050):
			var t:=i/22050.0
			var edge:=minf(1,t*280)*minf(1,(burst[2]-t)*70)
			var phase:float=TAU*burst[1]*t*(1.0-.52*t)
			noise=lerpf(noise,dice.randf_range(-1,1),.46)
			prev=lerpf(prev,noise,.1)
			var chatter:=sin(phase)+sin(phase*1.98)*.33
			var level:=.12 if role=="Scav" else .32
			data[i+int(burst[0]*22050)]=clampf((level*chatter+(noise-prev)*.42)*edge,-.85,.85)
	return Sounds._wav(data)

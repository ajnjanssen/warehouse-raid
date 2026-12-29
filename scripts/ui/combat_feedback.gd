extends Control

const Actor=preload("res://scripts/player_3d.gd")
var camera:Camera3D
var center:Vector3
var numbers:Array=[]
var warnings:Array=[]
var arcs:Array=[]
var sounds:Dictionary={}
var marker:=0.0
var lethal:=false
var aim_cursor:=Vector2.ZERO
var gap:=0.0
var reload_progress:=-1.0
var low_ammo:=""
var contacts:Array=[]
var chain_time:=0.0
var chain:=0
var heat:=0.0
var kick:=Vector2.ZERO
var echo:=0.0
var serial:=0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# One short cue per compass sector. A footstep cannot replace a gunshot.
func pulse(bearing:float,type:String):
	var sector:=posmod(roundi(bearing/(PI/4)),8)
	var priority:=["steps","alert","shots"].find(type)
	if sounds.has(sector) and sounds[sector].priority>priority and sounds[sector].life>.4:
		return
	sounds[sector]={"priority":priority,"life":.83}

func hit(at:Vector3,amount:int,limb:int,critical:bool,down:bool,id:int,volley:int):
	if amount<=0:
		return
	lethal=down
	marker=.26 if down else .14
	if not AudioManager.options.numbers:
		return
	for n in numbers:
		if n.id==id and n.volley==volley and n.age<.11:
			n.amount+=amount
			n.down=n.down or down
			if critical:
				n.critical=true
				n.limb=limb
			return
	serial+=1
	numbers.append({"pos":at,"amount":amount,"limb":limb,"critical":critical,"down":down,
		"id":id,"volley":volley,"age":0.0,"side":1 if serial%2 else -1,"lane":floori(serial/2.0)%3})
	if numbers.size()>18:
		numbers.pop_front()

func impulse(strength:float,direction:Vector3,injured:=false):
	var dir:=Vector2(direction.x,direction.z).normalized()
	kick=(kick+dir*strength).limit_length(.18)
	heat=minf(.25,heat+strength*.72)
	if injured and not dir.is_zero_approx():
		arcs.append([dir.angle(),.53])
		if arcs.size()>5:
			arcs.pop_front()

func sample(dt:float)->Vector3:
	echo+=dt
	heat=move_toward(heat,0,dt*.95)
	kick*=exp(-dt*17)
	var noise:=Vector2(sin(echo*131)+.43*sin(echo*82),cos(echo*103)+.33*sin(echo*157))
	var offset:Vector2=(kick+noise*heat).limit_length(.29)*AudioManager.options.shake
	return Vector3(offset.x,0,offset.y)

func restart_chain(count:int):
	chain_time=Actor.CHAIN_WINDOW
	chain=count

func _process(dt):
	chain_time=maxf(0,chain_time-dt)
	if arcs.is_empty() and numbers.is_empty() and warnings.is_empty() and sounds.is_empty() and marker<=0:
		return
	marker=maxf(0,marker-dt)
	for sector in sounds.keys():
		sounds[sector].life-=dt
		if sounds[sector].life<=0:
			sounds.erase(sector)
	for n in numbers.duplicate():
		n.age+=dt
		if n.age>.84:
			numbers.erase(n)
	for arc in arcs.duplicate():
		arc[1]-=dt
		if arc[1]<=0:
			arcs.erase(arc)
	queue_redraw()

func stamp(text:String,y:float,px:int,ink:Color,alpha:float):
	var font:=ThemeDB.fallback_font
	var origin:=Vector2(-font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,y)
	draw_string_outline(font,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color(.044,.027,.02,alpha))
	draw_string(font,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(ink,alpha))

func reticle(a,actors:Dictionary,rounds:int):
	gap=(4.0 if a.flags&2 else 7.0)+a.recoil*115+minf(4,a.travel.length())
	reload_progress=-1.0
	if a.job in ["reload","emergency"] and a.job_length>0:
		reload_progress=clampf(1-a.busy/a.job_length,0,1)
	low_ammo=str(rounds) if rounds<=6 and not a.bag[a.selected].is_empty() else ""
	contacts.clear()
	for enemy in actors.values():
		if enemy.peer>=0 or not enemy.visible or not enemy.active:
			continue
		var point:=camera.unproject_position(enemy.position)
		var hp:=float(enemy.vitality)/float(Actor.HEALTH[enemy.role])
		contacts.append([point,hp,enemy.role=="Boss"])
	queue_redraw()

func draw_sights():
	# Indicators use only currently rendered enemies. Losing sight removes them immediately.
	for contact in contacts:
		var at:Vector2=contact[0]+Vector2(0,-39)
		var hp:float=contact[1]
		if contact[2]:
			draw_set_transform(at,0,Vector2.ONE)
			stamp("FOREMAN",-10,13,Color("ffbf77"),1)
			draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		if hp<1 or contact[2]:
			draw_rect(Rect2(at-Vector2(20,3),Vector2(40,6)),Color("14100ee0"))
			draw_rect(Rect2(at-Vector2(18,1.5),Vector2(36*hp,3)),Color("ff825f"))
		else:
			draw_polyline(PackedVector2Array([at+Vector2(-5,-2),at+Vector2(0,1),at+Vector2(5,-2)]),Color("291812cc"),5,true)
			draw_polyline(PackedVector2Array([at+Vector2(-5,-2),at+Vector2(0,1),at+Vector2(5,-2)]),Color("ff9c6a"),2,true)
	var mouse:=aim_cursor
	var ink:=Color("fff0d6") if low_ammo=="" else Color("ffac60")
	var shadow:=Color("15110de6")
	draw_circle(mouse,2.4,shadow)
	draw_circle(mouse,1.25,ink)
	if reload_progress>=0:
		draw_arc(mouse,15,-PI*.5,PI*1.5,36,shadow,5,true)
		draw_arc(mouse,15,-PI*.5,TAU*reload_progress-PI*.5,36,Color("ffca6c"),3,true)
	else:
		for i in 4:
			var dir:=Vector2.RIGHT.rotated(i*PI*.5)
			draw_line(mouse+dir*(gap-1),mouse+dir*(gap+7),shadow,3.8,true)
			draw_line(mouse+dir*gap,mouse+dir*(gap+6),ink,1.8,true)
	if low_ammo!="" and reload_progress<0:
		draw_set_transform(mouse,0,Vector2.ONE)
		stamp(low_ammo,32,14,ink,1)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _draw():
	if not is_instance_valid(camera):
		return
	draw_sights()
	if chain_time>0 and size.x>900:
		var alpha:=smoothstep(0,.35,chain_time)
		var bar:=Vector2(size.x-157,22)
		var gold:=Color("ffcd74")
		draw_rect(Rect2(bar,Vector2(138,40)),Color(.05,.06,.05,alpha*.85))
		draw_rect(Rect2(bar+Vector2(0,37),Vector2(138*chain_time/Actor.CHAIN_WINDOW,3)),Color(gold,alpha))
		draw_set_transform(bar+Vector2(69,24),0,Vector2.ONE)
		stamp("%d× CHAIN   %.1fs"%[chain,chain_time],0,14,gold,alpha)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if marker>0:
		var mouse:=aim_cursor
		var tint:=Color("ff6548") if lethal else Color("fff0d6")
		for i in 4:
			var dir:=Vector2.RIGHT.rotated(PI*.25+i*PI*.5)
			var end:=mouse+dir*(19+marker*40)
			draw_line(mouse+dir*11,end,Color(0,0,0,.7),5,true)
			draw_line(mouse+dir*12,end,tint,3,true)
	for sector in sounds:
		var item:Dictionary=sounds[sector]
		var angle:float=sector*PI/4
		var tint:Color=[Color("f4d293"),Color("ff9f4b"),Color("ff6745")][item.priority]
		var point:=camera.unproject_position(center)
		var alpha:=smoothstep(0,.45,item.life)
		for ring in range(2+item.priority):
			var radius:float=113+ring*7+(.83-item.life)*20
			var width:=.12+ring*.033
			draw_arc(point,radius,angle-width,angle+width,15,Color(0,0,0,.64*alpha),5,true)
			draw_arc(point,radius,angle-width,angle+width,15,Color(tint,alpha*(1-ring*.15)),2.5,true)
	for warning in warnings:
		var at:=camera.unproject_position(warning[0])
		var time:float=warning[1]
		var urgent:=Color("ff6840") if time<1 else Color("ffc65c")
		draw_arc(at,18,-PI*.5,PI*1.5,30,Color(.06,.06,.05,.85),5,true)
		draw_arc(at,18,-PI*.5,-PI*.5+TAU*time/2.35,30,urgent,3,true)
		draw_set_transform(at,0,Vector2.ONE)
		stamp("!",5,17,urgent,1)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for arc in arcs:
		var strength:float=arc[1]/.53
		var point:=camera.unproject_position(center)
		draw_arc(point,87+strength*16,arc[0]-.36,arc[0]+.36,20,Color(.9,.13,.06,strength*.82),5,true)
	for n in numbers:
		var age:float=n.age
		var p:=camera.unproject_position(n.pos)
		var a:=1.0-smoothstep(.42,.84,age)
		var ink:=Color("ff6552") if n.critical else (Color("ffc960") if n.down else Color("fff0d6"))
		if age<.19:
			for k in 6:
				var ray:=Vector2.RIGHT.rotated(k*TAU/6.0+.19)
				draw_line(p+ray*(11+age*133),p+ray*(24+age*94),Color(ink,1-age/.19),2.6,true)
		var offset:=Vector2(n.side*(38+age*38),-36-n.lane*15-age*49)
		var at:Vector2=(p+offset).clamp(Vector2(68,45),size-Vector2(68,34))
		var pop:=1+.44*exp(-age*11.0)
		draw_set_transform(at,-.078*n.side,Vector2.ONE*pop)
		stamp("−"+str(n.amount),0,36 if n.critical else 30,ink,a)
		var detail:String=Actor.PARTS[n.limb].to_upper()
		if n.critical:
			detail="CRIT  "+detail
		if n.down:
			detail+="  ×"
		stamp(detail,17,13,ink,a)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

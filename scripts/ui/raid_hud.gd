extends CanvasLayer
const Armory=preload("res://scripts/armory.gd")
var task:=Label.new()
var chart_map:=preload("res://scripts/ui/briefing.gd").new()
var hint:=Label.new()
var weapon:=Label.new()
var slots:=Label.new()
var notice:=Label.new()
var in_reach:=false
var kill_line:=Label.new()
var kill_text:=""
var kill_time:=0.0
var rows:Array=[]
var cursor:=0
var chart:=preload("res://scripts/ui/trauma_chart.gd").new()
var impacts:=preload("res://scripts/ui/combat_feedback.gd").new()
var injury:=Label.new()
var local_text:=""
var local_until:=0.0

func _ready():
	layer=2
	add_child(impacts)
	chart.compact=true
	add_child(chart)
	chart.size=Vector2(79,152)
	chart_map.in_field=true
	add_child(chart_map)
	chart_map.hide()
	for label in [hint,weapon,slots,notice,injury,kill_line,task]:
		add_child(label)
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size",14)
		label.add_theme_color_override("font_color",Color("eadcba"))
		var shape:=StyleBoxFlat.new()
		shape.bg_color=Color(.038,.048,.045,.83)
		shape.border_width_left=2
		shape.border_color=Color("ad9259")
		shape.set_content_margin_all(9)
		label.add_theme_stylebox_override("normal",shape)
		label.hide()
	hint.set_anchors_preset(Control.PRESET_CENTER)
	slots.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	weapon.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	notice.set_anchors_preset(Control.PRESET_CENTER_TOP)

	kill_line.add_theme_font_size_override("font_size",19)
	kill_line.add_theme_color_override("font_color",Color("ffdb88"))
	var band:=kill_line.get_theme_stylebox("normal") as StyleBoxFlat
	band.bg_color=Color("161711ec")
	band.border_color=Color("f79f50")
	band.border_width_left=4
	band.border_width_right=4
	band.content_margin_left=18
	band.content_margin_right=18

func eliminated(data:Array):
	kill_time=2.1
	impacts.restart_chain(data[3])
	kill_text="×   %s DOWN     /     %s"%[str(data[0]).to_upper(),str(data[1]).to_upper()]
	if data[3]>1:
		kill_text+="     %d× CHAIN"%data[3]
	kill_text+=("     %02d TOTAL"%data[2]) if NetworkManager.practice else ("     +%d XP"%data[4])

func _process(dt):
	kill_time=maxf(0,kill_time-dt)

func scroll(direction:int):
	if rows.size()>1:
		cursor=posmod(cursor+direction,rows.size())
		AudioManager.ui_sound(0)

func line(label:Label,value:String,at:Vector2):
	label.visible=not value.is_empty()
	label.text=value
	label.reset_size()
	var screen:=get_viewport().get_visible_rect().size
	label.position=at.clamp(Vector2(8,8),screen-label.size-Vector2(8,8))

func update(world,a,options:Array):
	visible=a.active and not world.ui.visible and not world.loss_panel
	var mode:=Input.MOUSE_MODE_HIDDEN if visible else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode!=mode:
		Input.mouse_mode=mode
	if not visible or a.bag.size()<Armory.SIZE:
		return
	var size:=get_viewport().get_visible_rect().size
	chart_map.visible=world.journal_open
	var dest:Vector3=world.evac-a.position
	var bearing:String=["E","SE","S","SW","W","NW","N","NE"][posmod(roundi(atan2(dest.z,dest.x)/(PI/4)),8)]
	var status:="[J]   "+("WEST" if NetworkManager.location else "EAST")+" GATE    /    %s   %d m"%[bearing,roundi(dest.length())]
	if world.journal_open:
		chart_map.position=Vector2(17,17)
		chart_map.operator=a.position
		chart_map.tasks=world.journal
		chart_map.active_ids=world.journal_ids
		chart_map.west=NetworkManager.location==1
		chart_map.queue_redraw()
		status+="    ·    OBJECTIVES"
		if world.journal.size()>7:
			status+="    /    Scroll for more"
		for row in world.journal.slice(world.journal_page*7,world.journal_page*7+7):
			status+="\n\n"+row[0]+"\n"+row[1]
		if world.journal.is_empty():
			status+="\n\nNo active contracts"
	elif not world.journal.is_empty():
		var row:Array=world.journal[0]
		status+="\n"+row[1]
		if row[2].is_finite():
			status+="   ·   %d m"%roundi(a.position.distance_to(row[2]))
	if a.hold_id>=0:
		status+="\nHOLD    /    %.1f s    ·    Stay within 4 m"%a.hold_time
	line(task,status,Vector2(447 if world.journal_open else 18,17))
	impacts.camera=world.camera
	impacts.center=a.position
	impacts.aim_cursor=world.aim_cursor
	impacts.reticle(a,world.actors,Armory.count(a.bag[a.selected]))
	if not impacts.warnings.is_empty():
		impacts.warnings.clear()
		impacts.queue_redraw()
	for bomb in world.charges:
		if a.position.distance_to(bomb.mesh.position)<9 and world.clear(a.eye(),bomb.mesh.position):
			impacts.warnings.append([bomb.mesh.position,bomb.time])
	for bomb in world.remote_grenades:
		if bomb.visible and a.position.distance_to(bomb.position)<9:
			impacts.warnings.append([bomb.position,bomb.get_meta("time",1.0)])
	chart.position=Vector2(19,size.y-217)
	chart.sync(a.limbs,a.wounds)
	var wounds:PackedStringArray=[]
	for i in 7:
		if a.limbs[i]==0 or a.wounds[i]!="":
			wounds.append("%s   /   %s"%[a.PARTS[i],"BLACKED" if a.limbs[i]==0 else a.wounds[i].to_upper()])
	line(injury,"\n".join(wounds),Vector2(106,size.y-92-wounds.size()*20))
	injury.modulate=Color("ffad97")
	if options!=rows:
		cursor=0
		rows=options
	var text:=""
	if a.busy>0:
		if a.job not in ["melee","reload","emergency"]:
			text="%s    %.1f s"%[a.job.capitalize(),a.busy]
	else:
		for i in rows.size():
			text+=("[F]   " if i==cursor else "       ")+str(rows[i][0])+"\n"
		if rows.size()>1:
			text+="Scroll to select"
	if in_reach and a.melee_lock<=0 and a.job!="finish":
		text="[V / MMB]   TAKEDOWN\n"+text
		hint.add_theme_color_override("font_color",Color("ffcb73"))
	else:
		hint.remove_theme_color_override("font_color")
	line(hint,text.strip_edges(),world.camera.unproject_position(a.position)+Vector2(72,-43))
	var caption:String=local_text if world.elapsed<local_until else (a.note if a.note_left>0 else "")
	line(notice,caption,Vector2(size.x*.5-110,26))
	notice.position.x=(size.x-notice.size.x)*.5
	if kill_time>0:
		line(kill_line,kill_text,Vector2(0,(71 if notice.visible else 22)-12*exp((kill_time-2.1)*12)))
		kill_line.position.x=(size.x-kill_line.size.x)*.5
		kill_line.modulate.a=smoothstep(0,.35,kill_time)
	else:
		kill_line.hide()
	var ready:=[]
	for i in range(8)+Armory.POCKETS:
		var it:Dictionary=a.bag[i]
		if it.get("type","") in ["medical","ordnance"] and ready.size()<6:
			ready.append("%d  %s"%[4+ready.size(),it.id.capitalize()])
	line(slots,"    ".join(ready),Vector2(19,size.y-55))
	var stance:="CROUCH" if a.sneaking else ("SPRINT" if a.travel.length()>4 else ("AIM" if a.flags&2 else "STAND"))
	var w:Dictionary=a.bag[a.selected]
	var info:="UNARMED"
	if not w.is_empty():
		info="%s    %s    %d/%d    +%d"%[w.name,"AUTO" if a.automatic else "SEMI",Armory.count(w),Armory.capacity(w.id),Armory.reserve(a.bag,w)]
	if a.stamina<.27:
		stance+="  ·  TIRED"
	line(weapon,stance+"    /    "+info,Vector2(size.x-380,size.y-55))
	weapon.position.x=size.x-weapon.size.x-19

func _exit_tree():
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

extends CanvasLayer
const Armory=preload("res://scripts/armory.gd")
var hint:=Label.new()
var weapon:=Label.new()
var slots:=Label.new()
var notice:=Label.new()
var rows:Array=[]
var cursor:=0

func _ready():
	layer=2
	for label in [hint,weapon,slots,notice]:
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
	visible=a.active and not world.ui.visible
	if not visible or a.bag.size()<Armory.SIZE:
		return
	var size:=get_viewport().get_visible_rect().size
	if options!=rows:
		cursor=0
		rows=options
	var text:=""
	if a.busy>0:
		text="%s    %.1f s"%[a.job.capitalize(),a.busy]
	else:
		for i in rows.size():
			text+=("[F]   " if i==cursor else "       ")+str(rows[i][0])+"\n"
		if rows.size()>1:
			text+="Scroll to select"
	line(hint,text.strip_edges(),world.camera.unproject_position(a.position)+Vector2(72,-43))
	line(notice,a.note if a.note_left>0 else "",Vector2(size.x*.5-110,26))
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

extends Control

# Front view, so the operator's anatomical left is on the viewer's right.
const CENTERS=[Vector2(80,24),Vector2(80,77),Vector2(80,128),Vector2(128,91),Vector2(32,91),Vector2(99,212),Vector2(61,212)]
const SHAPES=[
	[69,6,80,3,91,6,97,15,97,25,94,34,88,42,88,47,72,47,72,42,66,34,63,25,63,15],
	[68,48,92,48,112,55,116,68,109,91,105,104,55,104,51,91,44,68,48,55],
	[55,107,105,107,107,126,113,146,101,154,83,158,77,158,59,154,47,146,53,126],
	[115,55,126,58,132,68,138,91,138,103,145,116,150,144,157,157,154,173,148,177,142,171,140,159,136,157,137,148,127,129,123,111,113,88,119,68],
	[84,161,103,157,113,150,116,176,114,200,111,221,113,244,107,277,109,292,119,305,118,312,95,312,90,304,92,286,85,248,86,224,82,185]
]
var shapes:Array[PackedVector2Array]=[]
var hp:Array=[]
var conditions:Array=[]
var grid
var hover:=-1
var flash:=-1
var flash_time:=0.0
var compact:=false

func _init():
	for i in 7:
		var points:=PackedVector2Array()
		var values:Array=SHAPES[[0,1,2,3,3,4,4][i]]
		for j in range(0,values.size(),2):
			points.append(Vector2(160-values[j] if i in [4,6] else values[j],values[j+1]))
		shapes.append(points)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_process(false)

func bind(owner_grid):
	grid=owner_grid
	custom_minimum_size=Vector2(248,412)
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():hover=-1;queue_redraw())

func sync(parts:Array,wounds:Array):
	if parts==hp and wounds==conditions:
		return
	if hp.size()==parts.size():
		for i in parts.size():
			if parts[i]<hp[i]:
				flash=i
				flash_time=.52
				set_process(true)
	hp=parts.duplicate()
	conditions=wounds.duplicate()
	queue_redraw()

func _process(dt):
	flash_time=maxf(0,flash_time-dt)
	if flash_time==0:
		flash=-1
		set_process(false)
	queue_redraw()

static func tint(health:int)->Color:
	if health==0:
		return Color("070909")
	if health<=35:
		return Color("c42330")
	if health<=70:
		return Color("ed5343")
	if health<100:
		return Color("edaa54")
	return Color("a6b8a8")

func ratio()->float:
	return minf((size.x-10)/160.0,(size.y-12)/318.0)

func part_at(pos:Vector2)->int:
	var p:Vector2=(pos-size*.5)/ratio()+Vector2(80,159)
	for i in shapes.size():
		if Geometry2D.is_point_in_polygon(p,shapes[i]):
			return i
	return -1

func _gui_input(event):
	if event is InputEventMouseMotion:
		hover=part_at(event.position)
		queue_redraw()

func _can_drop_data(pos,data):
	hover=part_at(pos)
	queue_redraw()
	return grid!=null and data is int and hover>=0 and grid.accepts(data,-hover-1)

func _drop_data(pos,data):
	var part:=part_at(pos)
	if part>=0:
		grid.act("use",data,part)

func _draw():
	if hp.size()!=7:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color(.038,.054,.05,.79))
	var scale_factor:=ratio()
	draw_set_transform(size*.5-Vector2(80,159)*scale_factor,0,Vector2.ONE*scale_factor)
	for i in 7:
		var poly:=shapes[i]
		var c:=tint(hp[i])
		if flash==i:
			c=c.lerp(Color("fff3de"),flash_time*.9)
		if hover==i:
			c=c.lightened(.18)
		draw_colored_polygon(poly,c)
		var border:=poly.duplicate()
		border.append(poly[0])
		var edge:=Color("ff7972") if hp[i]==0 else Color("262f2b")
		if hover==i:
			edge=Color("f8ce85")
		draw_polyline(border,edge,2.4 if compact else 1.65,true)
		var at:Vector2=CENTERS[i]
		if hp[i]==0:
			for d in [-1,1]:
				draw_line(at-Vector2(6,6*d),at+Vector2(6,6*d),Color("ff8379"),3,true)
		elif not compact:
			draw_rect(Rect2(at-Vector2(13,8),Vector2(26,16)),Color("1a211f"))
			draw_string(ThemeDB.fallback_font,at+Vector2(-18,4),str(hp[i]),HORIZONTAL_ALIGNMENT_CENTER,36,11,Color("fff2d6"))
		if conditions.size()==7 and conditions[i]!="":
			var mark:=at+Vector2(0,15 if i!=0 else -14)
			draw_circle(mark,5.5,Color("1c1213"))
			draw_circle(mark,3.8,Color("ffe1a3") if conditions[i]=="Fracture" else Color("ff4437"))
	for i in [-1,1]:
		var shade:=Color(0,0,0,.24)
		draw_line(Vector2(80+3*i,57),Vector2(80+18*i,63),shade,2,true)
		draw_line(Vector2(80+3*i,91),Vector2(80+22*i,86),shade,2,true)
		draw_line(Vector2(80+6*i,142),Vector2(80+22*i,142),shade,2,true)
		draw_line(Vector2(80+13*i,234),Vector2(80+29*i,234),shade,3,true)
		draw_line(Vector2(80+14*i,289),Vector2(80+27*i,289),shade,3,true)
	draw_line(Vector2(65,15),Vector2(95,15),Color(.06,.09,.08,.51),3,true)

extends Control
const A=preload("res://scripts/armory.gd")
var gun:Dictionary
var selected:String
var active:=""
var mounts:Array=[]
signal choose(slot:String)

func setup(w:Dictionary,socket:String):
	gun=w
	selected=socket
	custom_minimum_size=Vector2(510,290)
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	for slot in A.SLOTS:
		var b:=Button.new()
		add_child(b)
		mounts.append(b)
		var bit:=A.fitted(w.mods,slot)
		var enabled:=false
		for option in A.SLOTS[slot]:
			if A.supports(w.id,option):
				enabled=true
		b.disabled=not enabled
		b.text=str(slot).to_upper()+"\n"+(LootDatabase.ITEMS[bit].name if bit!="" else ("Factory" if enabled else "—"))
		b.add_theme_font_size_override("font_size",12)
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("3e3a2a") if slot==socket else Color("222826")
		style.border_width_left=3
		style.border_color=Color("efb960") if slot==socket else (Color("85ac91") if bit!="" else Color("49514a"))
		b.add_theme_stylebox_override("normal",style)
		b.pressed.connect(func():choose.emit(slot))
	resized.connect(arrange)
	arrange.call_deferred()

func arrange():
	for i in mounts.size():
		var w:float=size.x*.25
		mounts[i].size=Vector2(w-14,45)
		mounts[i].position=Vector2(w*(i%4)+7,9 if i<4 else size.y-54)
	queue_redraw()

func panel(pts:Array,c:String):
	var poly:=PackedVector2Array()
	for i in range(0,pts.size(),2):
		poly.append(Vector2(pts[i],pts[i+1]))
	draw_colored_polygon(poly,Color(c))
	poly.append(poly[0])
	draw_polyline(poly,Color("11130f"),2,true)

func box(x:float,y:float,w:float,h:float,ink:String):
	draw_rect(Rect2(x,y,w,h),Color(ink))
	draw_line(Vector2(x,y),Vector2(x+w,y),Color("ffffff40"),1.2,true)
	draw_line(Vector2(x,y+h),Vector2(x+w,y+h),Color("08090899"),2,true)

func _draw():
	if gun.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("101513"))
	for i in range(0,int(size.x),23):
		draw_line(Vector2(i,0),Vector2(i,size.y),Color("53605029"))
	for i in range(0,int(size.y),23):
		draw_line(Vector2(0,i),Vector2(size.x,i),Color("53605029"))
	var k:=minf((size.x-15)/830.,(size.y-104)/208.)
	var o:=size*.5-Vector2(410,96)*k
	draw_set_transform(o,0,Vector2.ONE*k)
	var bits:Array=gun.mods
	var wood:="915034" if gun.id=="K47" else ("584b37" if gun.id=="Breacher" else "424a42")
	var pistol:bool=gun.id=="Sidearm"
	var tip:=132+int(gun.id=="Scout")*56+int("short_barrel" in bits)*53-int("barrel" in bits)*39
	if not pistol:
		box(538,75,183,25,"323732")
		panel([621,66,735,64,775,78,781,158,741,158,692,116,620,109],wood if "stock" not in bits else "565d49")
		if "stock" in bits:
			panel([660,83,730,82,740,124,703,98,660,98],"171d1a")
		box(764,72,17,89,"181e1c")
		if "pad" in bits:
			box(780,72,16,92,"353631")
		for i in 12:
			box(763,75+i*7,19,2,"383932")
		box(tip,80,254-tip,14,"333833")
		box(tip,81,254-tip,3,"7f7e6b")
		box(tip+3,73,14,24,"272a26")
		box(202,61,19,36,"252924")
		box(216,63,183,12,"55584b")
		box(207,49,6,17,"777869")
		if "suppressor" in bits:
			box(tip-94,70,95,34,"393d35")
			for i in 13:
				box(tip-90+i*7,72,3,30,"202320")
		elif "brake" in bits:
			box(tip-41,74,45,24,"5b5e56")
			for i in 4:
				box(tip-36+i*9,77,5,16,"151a18")
		panel([232,64,390,60,388,110,245,107,225,96],wood if "handguard" not in bits else "545744")
		for i in 12:
			box(239+i*12,74,8,7,"282c26")
			box(239+i*12,94,8,5,"2f3028")
		if "device" in bits:
			box(221,85,58,18,"262e2e")
			box(217,85,7,18,"c7924a")
		if "grip" in bits or "angle" in bits:
			var d:=26 if "angle" in bits else 6
			panel([298,106,342,106,334+d,159,309+d,159],"3b4034")
		if gun.id=="Breacher":
			box(tip+22,97,240-tip+20,10,"242924")
		else:
			var curve:=38 if gun.id=="K47" else 10
			panel([392,108,445,106,434,162,424-curve,192,370-curve,178,389,144],"42473f")
			for i in 4:
				draw_polyline(PackedVector2Array([Vector2(400+i*10,120),Vector2(394+i*10,146),Vector2(381-curve+i*10,178)]),Color("181d1b"),4,true)
	else:
		tip=334
		box(334,65,56,35,"313432")
		if "suppressor" in bits or "brake" in bits:
			box(243,68,93,26,"45473b")
	panel([490,100,540,100,574,179,524,180,505,137,493,136],"333831")
	for i in 7:
		box(516+i*3,132+i*6,33,3,"1d231f")
	panel([382,63,551,63,573,72,560,102,525,106,501,121,393,119,380,99],"474b44")
	box(381,70,182,17,"292f2c")
	box(404,73,85,8,"151918")
	box(446,75,57,4,"817e6b")
	box(457,117,6,21,"3a3b33")
	box(457,138,48,5,"37382f")
	box(477,118,5,15,"807663")
	if "speedwell" in bits:
		box(383,111,72,13,"777359")
	for i in 18:
		box(381+i*10,56,7,7,"686957")
	for x in [393,406,519,547]:
		draw_circle(Vector2(x,96),4,Color("191d18"))
		draw_circle(Vector2(x,95),2,Color("8c8974"))
	if "reflex" in bits:
		box(437,47,51,10,"6c694e")
		panel([442,46,435,20,456,20,473,46],"373a33")
		box(438,23,5,19,"d7844e")
	elif "scope" in bits:
		box(425,44,74,14,"444a42")
		box(387,23,150,22,"373b36")
		for x in [380,507]:
			box(x,16,38,35,"565747")
		box(452,9,24,17,"444538")
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var anchors:=[[tip,86],[235,67],[449,57],[715,84],[241,95],[283,100],[327,112],[425,116]]
	if pistol:
		anchors=[[334,80],[363,67],[449,57],[565,84],[365,95],[391,100],[501,112],[536,169]]
	for i in mounts.size():
		if mounts[i].disabled:
			continue
		var point:=o+Vector2(anchors[i][0],anchors[i][1])*k
		var start:Vector2=mounts[i].position+Vector2(mounts[i].size.x*.5,45 if i<4 else 0)
		var ink:=Color("eebb6a") if A.SLOTS.keys()[i]==selected else Color("879289")
		draw_line(start,point,ink,1.3,true)
		draw_circle(point,5,Color("141914"))
		draw_arc(point,5,0,TAU,24,ink,2,true)

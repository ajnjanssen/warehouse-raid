extends Control
# Briefing sheet only. This never tracks actors, drops or actual mission spawns.
const SIZE:=Vector2(396,396)
var west:=false

func _init():
	custom_minimum_size=SIZE
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func point(x:float,z:float)->Vector2:
	return Vector2(198+9*x,153+9*z)

func area(x:float,z:float,w:float,d:float,color:String):
	draw_rect(Rect2(point(x-w*.5,z-d*.5),9*Vector2(w,d)),Color(color))

func caption(x:float,z:float,text:String,color:="a5aa95"):
	draw_string(ThemeDB.fallback_font,point(x,z)-Vector2(61,0),text,HORIZONTAL_ALIGNMENT_CENTER,122,12,Color(color))

func _draw():
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("101411"))
	area(0,0,42,32,"272d27")
	area(0,21,42,10,"222a20")
	for i in range(-20,21,2):
		draw_line(point(i,-16),point(i,26),Color("313730"))
		draw_line(point(-21,i+5),point(21,i+5),Color("313730"))
	for x in [-7,7]:
		for z in [-11,0,11]:
			area(x,z,.38,8,"989687")
	for x in [-18,-10,10,18]:
		area(x,0,6,.45,"989687")
	for x in [-14,14]:
		area(x,0,2,.48,"d7a659")
	for x in [-17,0,17]:
		for z in [-9,9]:
			area(x,z,3,1,"626453")
	for p in [[-11,6],[12,-9],[4,4],[-3,-4]]:
		area(p[0],p[1],1.7,1.4,"626453")
	for pair in [[-17.5,7],[0,20],[17.5,7]]:
		area(pair[0],16,pair[1],.38,"989687")
	var path:=[point(-13,12),point(-14,10),point(-14,5.5)]
	if not west:
		path.append(point(-13,4.7))
		path.append(point(-9,4.7))
		path.append(point(-7,5.5))
		path.append(point(14,5.5))
	var sign_x:=-1 if west else 1
	path.append(point(14*sign_x,-12))
	path.append(point(17*sign_x,-12))
	for k in range(1,path.size()):
		draw_dashed_line(path[k-1],path[k],Color("c2ab77"),1.7,4.0)
	draw_circle(path[0],4,Color("eac47a"))
	draw_circle(path.back(),5,Color("88d197"))
	caption(-13,14.4,"INSERTION","eac47a")
	caption(sign_x*14,-13.6,"WEST EXIT" if west else "EAST EXIT","88d197")
	caption(-14,-4,"COLD STORE")
	caption(14,-4,"OFFICES")
	caption(0,-12,"NORTH   ↑","c5bfaa")
	caption(0,1.5,"FREIGHT")
	caption(14,12.5,"DISPATCH")
	caption(0,22,"TREE LINE")
	var intel:int=GameManager.station_levels.get("intel_desk",0)
	if intel==0:
		return
	for quest in GameManager.active_quests():
		if GameManager.has_quest_item(quest):
			continue
		for p in QuestManager.POINTS[quest]:
			var center:=point(p.x,p.z)
			if intel==1:
				draw_circle(center,23,Color(1,.68,.32,.16))
			else:
				draw_arc(center,6,0,TAU,20,Color("f8ae55"),1.4,true)
extends Control
const Plant=preload("res://scripts/plant.gd")
const SIZE:=Vector2(416,420)
const STEP:=3.96
var west:=false
var operator:=Vector3.INF
var tasks:Array=[]
var in_field:=false
var active_ids:Array=[]

func _init():
	custom_minimum_size=SIZE
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _ready():
	if not in_field:
		tasks=GameManager.Shift.tasks(GameManager.profile(),[])
		active_ids=GameManager.active_quests()

func point(x:float,z:float)->Vector2:
	return Vector2(18+(x+21)*STEP,41+(z+55)*STEP)

func area(x:float,z:float,w:float,d:float,color:String):
	draw_rect(Rect2(point(x-w*.5,z-d*.5),Vector2(maxf(1.7,w*STEP),maxf(1.7,d*STEP))),Color(color))

func caption(x:float,z:float,label:String,color:="d1d1b3"):
	var a:=point(x,z)-Vector2(60,0)
	draw_string_outline(ThemeDB.fallback_font,a,label,HORIZONTAL_ALIGNMENT_CENTER,120,10,3,Color("141914"))
	draw_string(ThemeDB.fallback_font,a,label,HORIZONTAL_ALIGNMENT_CENTER,120,10,Color(color))

func _draw():
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("0c110ff4"))
	draw_string(ThemeDB.fallback_font,Vector2(16,25),"K E S T R E L    /    1 7                 96 × 81 m                  N  ↑",HORIZONTAL_ALIGNMENT_LEFT,392,13,Color("c5b794"))
	area(27,-14.5,96,81,"282f2c")
	area(0,21,42,10,"263429")
	area(54.5,-14.5,41,81,"382f26")
	area(6,-35,54,38,"2c3638")
	for i in range(-20,75,5):
		draw_line(point(i,-55),point(i,26),Color("ffffff0b"))
	for i in range(-55,26,5):
		draw_line(point(-21,i),point(75,i),Color("ffffff0b"))
	for w in Plant.WALLS+[[21,0,.4,9],[21,12,.4,8],[21,-12,.4,8],[27,1,7,.42],[32,1,3,.42],[-21,5,.45,42],[7,26,56,.45],[-17.5,16,7,.4],[0,16,20,.4],[17.5,16,7,.4]]:
		area(w[0],w[1],w[2],w[3],"9d9c8b")
	for x in [-7,7]:
		for z in [-11,0,11]:
			area(x,z,.42,8,"9d9c8b")
	for x in [-18,-10,10,18]:
		area(x,0,6,.45,"9d9c8b")
	for m in Plant.MACHINES:
		var s:=Plant.size_of(m[2])
		area(m[0],m[1],s.x,s.z,"605d53")
	for pair in [[-14,-24,"INTAKE"],[2,-39,"BOILERS"],[23,-51,"FOUNDRY"],[23,-28,"EXCHANGE"],[43,-41,"LIFT"],[63,-43,"VAULT"],[54,-14,"FREIGHT"],[45,13,"RELAY"],[68,17,"CLINIC"],[-14,-8,"COLD"],[14,-7,"OFFICE"],[27,4,"PRESS"],[0,2,"BRIDGE"],[-14,6,"CLOCK"],[0,23,"SOUTH YARD"]]:
		caption(pair[0],pair[1],pair[2])
	var intel:int=GameManager.station_levels.get("intel_desk",0)
	if intel>0:
		for id in active_ids:
			for p in QuestManager.POINTS.get(id,[]):
				draw_arc(point(p.x,p.z),11 if intel==1 else 4,0,TAU,18,Color("dfac5e"),1.4)
	if intel>=3:
		for cell in Plant.BATTERIES:
			draw_circle(point(cell[0],cell[1]),2.7,Color("95bbdf"))
	for row in tasks:
		if row[2].is_finite():
			var center:=point(row[2].x,row[2].z)
			draw_arc(center,7,0,TAU,18,Color("ffb74f"),2,true)
			draw_circle(center,2,Color("ffb74f"))
	var exit:=Plant.WEST if west else Plant.EAST
	var here:=operator if operator.is_finite() else Vector3(-13,0,12)
	draw_circle(point(exit.x,exit.z),6,Color("90d499"))
	draw_circle(point(here.x,here.z),5.5,Color("10181a"))
	draw_circle(point(here.x,here.z),3.7,Color("f7f6d4"))
	for i in 3:
		draw_circle(Vector2(24+i*127,383),4,Color(["f7f6d4","ffb74f","90d499"][i]))
		draw_string(ThemeDB.fallback_font,Vector2(34+i*127,388),[("YOU" if in_field else "INSERTION"),"TASK",("WEST EXIT" if west else "EAST EXIT")][i],HORIZONTAL_ALIGNMENT_LEFT,105,12,Color("c9c4a8"))
	draw_string(ThemeDB.fallback_font,Vector2(17,408),["Intel offline  /  Terminals only","Intel I   /   Search areas","Intel II   /   Potential caches","Intel III   /   Blue marks battery lockers"][intel],HORIZONTAL_ALIGNMENT_LEFT,390,12,Color("9baca4"))

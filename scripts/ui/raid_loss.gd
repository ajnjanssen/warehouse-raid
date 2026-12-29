extends CanvasLayer

signal leave(retry:bool)
var status:=Label.new()
var next:=Button.new()
var replay:=Button.new()
var settled:=false
var opened:=false
var chosen:=false
var sheet:=VBoxContainer.new()

func label(text:String,px:int,color:String)->Label:
	var node:=Label.new()
	node.text=text
	node.add_theme_font_size_override("font_size",px)
	node.add_theme_color_override("font_color",Color(color))
	node.add_theme_constant_override("outline_size",2)
	return node

func install(report:Dictionary):
	layer=14
	var dark:=ColorRect.new()
	dark.color=Color("090d0cec")
	add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(sheet)
	sheet.custom_minimum_size.x=585
	sheet.add_theme_constant_override("separation",13)
	sheet.theme=preload("res://scripts/ui/field_art.gd").skin()
	var line:=ColorRect.new()
	line.custom_minimum_size.y=3
	line.color=Color("d96245")
	sheet.add_child(line)
	sheet.add_child(label("WAREHOUSE     /     "+("PRACTICE" if NetworkManager.practice else "LIVE RAID")+"                                   %02d  ·  %02d"%[int(report.seconds)/60,int(report.seconds)%60],15,"b5b79e"))
	sheet.add_child(label("OPERATOR DOWN",55,"f07958"))
	sheet.add_child(label(report.get("cause","Blood loss"),20,"f7e6cb"))
	sheet.add_child(HSeparator.new())
	var row:=HBoxContainer.new()
	sheet.add_child(row)
	for stat in [["KILLS",report.kills],["SHOTS",report.shots],["BEST CHAIN",report.get("chain",0)],["SECURED",report.secured]]:
		if NetworkManager.practice and stat[0]=="SECURED":
			continue
		var cell:=VBoxContainer.new()
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(cell)
		cell.add_child(label(stat[0],13,"adaf99"))
		cell.add_child(label(str(stat[1]),30,"f7e6cb"))
	sheet.add_child(HSeparator.new())
	status.add_theme_color_override("font_color",Color("d9cdb7"))
	status.custom_minimum_size.y=39
	status.text="Waiting for your partner to finish the raid…"
	sheet.add_child(status)
	var actions:=HBoxContainer.new()
	sheet.add_child(actions)
	for button in [next,replay]:
		button.custom_minimum_size=Vector2(240,48)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.disabled=true
		actions.add_child(button)
	next.text="BACK TO LOBBY" if NetworkManager.practice else "RAID REPORT    /    ENTER"
	replay.text="TRY AGAIN    /    ENTER"
	replay.visible=NetworkManager.practice>0
	next.pressed.connect(choose.bind(false))
	replay.pressed.connect(choose.bind(true))
	center.modulate.a=0
	dark.modulate.a=0
	var tween:=create_tween()
	tween.tween_property(dark,"modulate:a",.89,.44)
	tween.tween_property(center,"modulate:a",1.0,.29)
	tween.tween_callback(unlock)

func unlock():
	opened=true
	next.disabled=not settled
	replay.disabled=not settled

func ready_for_report(report:Dictionary):
	settled=true
	if NetworkManager.practice:
		status.text="Your original equipment is intact. Try again with the same loadout."
	else:
		status.text="+%d XP    ·    %d insured items scheduled for recovery"%[report.xp,report.insured.size()]
	if opened:
		unlock()

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		choose(NetworkManager.practice>0)

func choose(retry:bool):
	if not opened or not settled or chosen:
		return
	chosen=true
	leave.emit(retry)

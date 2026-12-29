extends CanvasLayer

const Chart=preload("res://scripts/ui/trauma_chart.gd")
const FieldArt=preload("res://scripts/ui/field_art.gd")
const Actor=preload("res://scripts/player_3d.gd")
const Armory=preload("res://scripts/armory.gd")
const SLOTS=["1  On sling","2  On back","Headwear","Body armor","Tactical rig","Backpack","3  Holster","Earpiece","Face cover","Armband","Eyewear","Scabbard"]
const TYPES=["weapon","weapon","helmet","armor","rig","pack","weapon","ear","mask","band","eyes","melee"]
var host
var menu:=false
var bag:Array=[]
var other:Array=[]
var limbs:Array=[]
var wounds:Array=[]
var current:=-1
var rotated:=false
var body:=HBoxContainer.new()
var info:=Label.new()
var popup:=PopupMenu.new()
var last:=0
var page:=0
var status:=Label.new()
var container_title:="SEARCH"
var abandon:=ConfirmationDialog.new()

class Cell extends Button:
	var owner_grid
	var index:int
	func _get_drag_data(_pos):
		if index<0 or owner_grid.item(index).is_empty():
			return null
		owner_grid.select(index)
		AudioManager.ui_sound(0)
		var ghost:=FieldArt.picture(owner_grid.item(index).id,84)
		set_drag_preview(ghost)
		return index
	func _can_drop_data(_pos,data):
		return data is int and owner_grid.accepts(data,index)
	func _drop_data(_pos,data):
		if index<0:
			owner_grid.act("use",data,-index-1)
		else:
			owner_grid.act("move",data,index)
	func _gui_input(e):
		if e is InputEventMouseButton and e.pressed and index>=0:
			owner_grid.select(index)
			if e.button_index==2 and not owner_grid.item(index).is_empty():
				owner_grid.populate(index)
				owner_grid.popup.position=Vector2i(get_screen_position()+get_local_mouse_position())
				owner_grid.popup.popup()
			elif e.double_click and e.button_index==MOUSE_BUTTON_LEFT:
				owner_grid.act("quick" if index>=100 or owner_grid.menu else "use",index)
			elif e.ctrl_pressed or e.alt_pressed:
				owner_grid.act("equip" if e.alt_pressed else "quick",index)

static func footprint(it:Dictionary)->Vector2i:
	var s:=Vector2i.ONE
	match it.get("type",""):
		"weapon": s=Vector2i(2 if it.id=="Sidearm" else 3,1)
		"armor","pack": s=Vector2i(2,2)
		"rig","helmet": s=Vector2i(2,1)
	if it.get("id","")=="medkit":
		s=Vector2i(2,1)
	return Vector2i(s.y,s.x) if it.get("rotated",false) else s

static func fits(arr:Array,it:Dictionary,i:int,ignore:=-1)->bool:
	if i<0 or i>=arr.size() or (i!=ignore and not arr[i].is_empty()):
		return false
	if arr.size()==Armory.SIZE and i>=36:
		return footprint(it)==Vector2i.ONE
	if arr.size()==Armory.SIZE and i>=24:
		return TYPES[i-24]==it.type and (i!=30 or it.id=="Sidearm")
	var width:=4 if arr.size()==Armory.SIZE else 6
	var limit:=arr.size()
	if width==4:
		limit=8 if i<8 else (20 if i<20 else 24)
	var rect:=Rect2i(i%width,i/width,footprint(it).x,footprint(it).y)
	if rect.end.x>width or (rect.end.y-1)*width+rect.end.x>limit:
		return false
	for k in mini(arr.size(),24 if width==4 else arr.size()):
		if k==ignore or arr[k].is_empty():
			continue
		if rect.intersects(Rect2i(Vector2i(k%width,k/width),footprint(arr[k]))):
			return false
	return true

static func space(arr:Array,it:Dictionary,lo:int,hi:int)->int:
	for k in range(lo,mini(hi,arr.size())):
		if fits(arr,it,k):
			return k
	return -1

static func store(arr:Array,it:Dictionary):
	var index:=space(arr,it,0,arr.size())
	while index<0:
		for n in 6:
			arr.append({})
		index=space(arr,it,0,arr.size())
	arr[index]=it.duplicate(true)

static func transfer(gear:Array,loot:Array,action:String,i:int,j:int,r:bool)->bool:
	var src:Array=gear if i<100 else loot
	var si:=i if i<100 else i-100
	if si<0 or si>=src.size() or src[si].is_empty():
		return false
	if action=="discard" and i>=100 and loot.size()>=48:
		src[si]={}
		return true
	var it:Dictionary=src[si].duplicate(true)
	it.rotated=r
	if action=="quick":
		if i<100 and loot.size()>=48:
			var spot:=space(loot,it,0,loot.size())
			if spot<0:
				return false
			j=100+spot
		else:
			j=space(gear,it,8 if i<8 else 0,20)
	elif action=="equip":
		j=30 if it.id=="Sidearm" else space(gear,it,24,36)
		if j<0 and i>=100 and loot.size()>=48:
			var type_index:=TYPES.find(it.type)
			if type_index>=0:
				j=24+type_index
	elif action!="move":
		return false
	var dest:Array=gear if j<100 else loot
	var di:=j if j<100 else j-100
	if j>=100 and loot.size()<48:
		return false
	if fits(dest,it,di,si if is_same(src,dest) else -1):
		src[si]={}
		dest[di]=it
		return true
	if di<0 or di>=dest.size() or dest[di].is_empty() or i==j or (src.size()<48 and i>=100):
		return false
	# Both shapes must fit before a swap is committed.
	var old:Dictionary=dest[di]
	var original:Dictionary=src[si]
	src[si]={}
	dest[di]={}
	if fits(dest,it,di):
		dest[di]=it
		if fits(src,old,si):
			src[si]=old
			return true
	src[si]=original
	dest[di]=old
	return false

func accepts(i:int,j:int)->bool:
	if item(i).is_empty():
		return false
	if j<0:
		return not menu and (i<24 or i in Armory.POCKETS) and item(i).type=="medical"
	return transfer(bag.duplicate(true),other.duplicate(true),"move",i,j,rotated)

func setup(context,is_menu:=false):
	host=context
	menu=is_menu
	layer=5
	var shade:=ColorRect.new()
	shade.color=Color(0,0,0,.7)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_theme_constant_override("separation",19)
	var panel:=PanelContainer.new()
	panel.theme=FieldArt.skin()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left=34
	panel.offset_right=-34
	panel.offset_top=28
	panel.offset_bottom=-28
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("151b19fc")
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel",style)
	var stack:=VBoxContainer.new()
	panel.add_child(stack)
	stack.add_theme_constant_override("separation",12)
	var nav:=HBoxContainer.new()
	stack.add_child(nav)
	for name in (["EQUIPMENT"] if menu else ["GEAR","HEALTH","TASKS"]):
		var btn:=Button.new()
		btn.text=name
		btn.custom_minimum_size=Vector2(120,36)
		btn.pressed.connect(tab.bind(nav.get_child_count()))
		nav.add_child(btn)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	status.clip_text=true
	status.modulate=Color("dfca9e")
	nav.add_child(status)
	if not menu:
		var forfeit:=Button.new()
		forfeit.text="END PRACTICE" if NetworkManager.practice else "ABANDON"
		forfeit.pressed.connect(func():abandon.popup_centered())
		nav.add_child(forfeit)
		abandon.dialog_text="Leave this raid? The pouch, armband and scabbard stay with you."
		abandon.title="Abandon raid"
		abandon.ok_button_text="Leave raid"
		if NetworkManager.practice:
			abandon.title="End practice"
			abandon.dialog_text="Return to the menu? Your original equipment will be restored."
		abandon.confirmed.connect(func():host.send("abort"))
		add_child(abandon)
	else:
		abandon.free()
	var close:=Button.new()
	close.text="BACK   /   ESC" if menu else "RESUME   /   TAB"
	close.custom_minimum_size.x=136
	close.pressed.connect(exit_grid)
	nav.add_child(close)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	scroll.add_child(body)
	stack.add_child(info)
	add_child(popup)
	popup.id_pressed.connect(context_action)
	visible=false

func exit_grid():
	for child in get_children():
		if child is AcceptDialog:
			child.hide()
	popup.hide()
	if menu:
		visible=false
		host._show_character()
	else:
		host.send("close")
		host.ignore_trigger=true
		visible=false

func tab(i):
	page=i
	refresh()

func item(i:int)->Dictionary:
	if i>=100 and i-100<other.size():
		return other[i-100]
	return bag[i] if i>=0 and i<bag.size() else {}

func select(i):
	current=i
	rotated=item(i).get("rotated",false)
	context_action(0)

func populate(i:int):
	popup.clear()
	var it:=item(i)
	if it.is_empty():
		return
	popup.add_item("Inspect",0)
	popup.add_item("Transfer",5)
	if it.type in ["loose","empty_mag","ammunition"] and (menu or i<100):
		popup.add_item("Pack magazine",6)
	if it.type=="weapon":
		popup.add_item("Mod" if menu else "Inspect build",7)
	if menu and it.type in ["weapon","armor","helmet","pack","rig","ear","eyes","mask"] and not it.has("policy") and not it.get("issued",false):
		popup.add_item("Insure    %d"%GameManager.premium(it),8)
	if TYPES.has(it.type):
		popup.add_item("Equip",3)
	if (not menu and i<100 and it.type in ["medical","ammunition","ordnance"]) or (it.type=="weapon" and (menu or i in Armory.WEAPONS)):
		popup.add_item("Load" if it.type=="weapon" else "Use",1)
	if it.type=="weapon" and (menu or i<100):
		popup.add_item("Unload",2)
	if (menu and i>=100) or (not menu and i<100):
		popup.add_item("Discard" if menu else "Drop",4)

func context_action(id):
	var it:=item(current)
	if it.is_empty():
		return
	if id==7:
		build_panel.call_deferred()
	elif id==8:
		service("insure")
	elif id==0:
		info.text=Armory.description(it)
	else:
		act(["","use","unload","equip","discard","quick","pack"][id],current)

static func bench(gear:Array,stash:Array,action:String,i:int)->bool:
	if action=="pack":
		return Armory.pack_magazine(gear,stash,i)
	var src:=gear if i<100 else stash
	var k:=i if i<100 else i-100
	if k<0 or k>=src.size() or not Armory.specs.has(src[k].get("id","")):
		return false
	var w:Dictionary=src[k]
	var id:String=Armory.specs[w.id][0]
	if action=="unload" and Armory.count(w)>0:
		var ammo:=LootDatabase.make_item(id)
		ammo.rounds=Armory.count(w)
		ammo.issued=w.get("issued",false)
		store(stash,ammo)
		w.rounds=0
		return true
	if action=="use":
		for source in [stash,gear]:
			for slot in (source.size() if source.size()!=Armory.SIZE else Armory.carried(gear)):
				if Armory.load_magazine(w,source,slot):
					return true
	return false

func act(action,i,j:=-1):
	AudioManager.ui_sound(2)
	if menu:
		var changed:bool
		if action in ["use","unload","pack"]:
			changed=bench(bag,other,action,i)
		else:
			changed=transfer(bag,other,action,i,j,rotated)
		if not changed:
			info.text="Check free space, equipment type or compatible ammunition."
			return
		NetworkManager.mirror("grid",action,"",i,j,rotated)
		GameManager.save_state()
		current=-1
		call_deferred("refresh")
	else:
		host.send(action,i,j,rotated)

func key(code):
	if code==KEY_DELETE and current>=0:
		act("discard",current)
	if code==KEY_R and not item(current).is_empty():
		rotated=not rotated
		var copy:=item(current).duplicate()
		copy.rotated=rotated
		info.text="Placement  "+str(footprint(copy))
		if get_viewport().gui_get_drag_data()==null:
			act("move",current,current)

func sync(gear:Array,loot:Array,hp:Array,injuries:Array):
	bag=gear
	other=loot
	limbs=hp
	wounds=injuries
	if menu:
		status.text="LOADOUT    /    %.1f kg"%GameManager.prepared_inventory.total_weight()
	elif host.player:
		var held:=item(host.player.selected)
		if held.is_empty():
			status.text="UNARMED"
		else:
			status.text=("PRACTICE    /    " if NetworkManager.practice else "")+"%s   ·   %s   ·   %d loaded   /   %d spare"%[held.name,"AUTO" if host.player.automatic else "SEMI",Armory.count(held),Armory.reserve(bag,held)]
	var signature:=hash([bag,other,limbs,wounds,container_title])
	if visible and signature!=last:
		last=signature
		refresh()

func section(title:String,cols:int)->GridContainer:
	var stack:=VBoxContainer.new()
	body.add_child(stack)
	var label:=Label.new()
	label.text=title
	label.modulate=Color("d4b377")
	stack.add_child(label)
	var grid:=GridContainer.new()
	grid.columns=cols
	stack.add_child(grid)
	return grid

func cell(grid,i,label:String,width:=100):
	var button:=Cell.new()
	button.index=i
	button.owner_grid=self
	button.text=label
	button.custom_minimum_size=Vector2(width,61)
	button.add_theme_font_size_override("font_size",12)
	button.clip_text=true
	if i>=0 and not item(i).is_empty():
		var entry:=item(i)
		FieldArt.decorate(button,entry,56)
		button.tooltip_text=Armory.description(entry)
		button.text=""
		if i>=24 and i<36:
			button.text=SLOTS[i-24]+(" ◆" if entry.has("policy") else "")
		elif i<8 and "  " in label:
			button.text=label.get_slice("  ",0)
		if entry.quantity>1:
			button.text+=" ×"+str(int(entry.quantity))
	grid.add_child(button)
	return button

func tray(parent:VBoxContainer,title:String,arr:Array,first:int,limit:int,cols:int,base:int,step:Vector2):
	var heading:=Label.new()
	heading.text=title
	heading.modulate=Color("d4b377")
	parent.add_child(heading)
	var area:=Control.new()
	area.custom_minimum_size=Vector2(step.x*cols,step.y*ceili(float(limit-first)/cols))
	parent.add_child(area)
	var hotkey:=4
	if first==36:
		for k in 8:
			if bag[k].get("type","") in ["medical","ordnance"]:
				hotkey+=1
	for pass_id in 2:
		for i in range(first,limit):
			var it:Dictionary=arr[i]
			if it.is_empty()!=(pass_id==0):
				continue
			var shape:=footprint(it) if menu or base==0 else Vector2i.ONE
			var n:=i-first
			var rect:=Vector2(n%cols,n/cols)*step
			var side:=Vector2(shape)*step-Vector2(4,4)
			var button:=Cell.new()
			button.index=i+base
			button.owner_grid=self
			button.position=rect
			button.size=side
			button.clip_text=true
			button.add_theme_font_size_override("font_size",12)
			area.add_child(button)
			if it.is_empty():
				var box:=StyleBoxFlat.new()
				box.bg_color=Color("28312a" if title.begins_with("SECURE") else "202622")
				box.border_color=Color("384039")
				box.set_border_width_all(1)
				button.add_theme_stylebox_override("normal",box)
				continue
			var badge:=""
			if base==0 and (i<8 or i in Armory.POCKETS) and it.type in ["medical","ordnance"] and hotkey<=9:
				badge=str(hotkey)
				hotkey+=1
			elif it.type in ["ammunition","loose"]:
				badge=str(Armory.count(it))
			elif it.quantity>1:
				badge="×%d"%int(it.quantity)
			if it.type=="empty_mag":
				badge="EMPTY"
			elif it.type=="loose":
				badge+=" •"
			if it.get("fir",false):
				badge+=" ✓"
			if it.has("policy"):
				badge+=" ◆"
			var label:String=it.name if side.x>=145 and side.y<90 else ""
			if it.type=="ammunition" and not label.is_empty():
				label=Armory.AMMO_NAMES[it.id]
			elif label.length()>15 and side.x<180:
				label=label.left(13)+"…"
			button.text=label
			button.add_theme_constant_override("h_separation",4)
			FieldArt.decorate(button,it,int(minf(side.y,side.x)-6))
			button.tooltip_text=Armory.description(it)
			if not label.is_empty():
				button.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
			if not badge.is_empty():
				var counter:=Label.new()
				counter.text=badge
				counter.add_theme_font_size_override("font_size",12)
				counter.add_theme_color_override("font_color",Color("edd6a0"))
				counter.add_theme_constant_override("outline_size",4)
				counter.mouse_filter=Control.MOUSE_FILTER_IGNORE
				button.add_child(counter)
				counter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
				counter.position-=Vector2(4,2)

func refresh():
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	if bag.is_empty():
		return
	info.text="Drag to move    R rotate    Ctrl + click transfer    Alt + click equip    Right click actions    "+("Delete discard" if menu else "Delete drop")
	var column:=VBoxContainer.new()
	body.add_child(column)
	tray(column,"RIG   /   QUICK ACCESS",bag,0,8,4,0,Vector2(73,54))
	tray(column,"POCKETS",bag,36,40,4,0,Vector2(73,54))
	tray(column,"BACKPACK",bag,8,20,4,0,Vector2(73,54))
	tray(column,"SECURE   /   KEPT ON DEATH",bag,20,24,4,0,Vector2(73,54))
	var grid:GridContainer
	if page==0:
		grid=section("EQUIPPED",2)
		for i in [7,2,8,10,9,3,0,1,6,11,4,5]:
			cell(grid,i+24,SLOTS[i],147)
		var storage:=VBoxContainer.new()
		body.add_child(storage)
		if menu:
			tray(storage,"STASH",other,0,other.size(),6,100,Vector2(83,56))
		elif other.is_empty():
			var tip:=Label.new()
			tip.text="FIELD NOTES\n\nF    Interact    /    Scroll    Choose\nT    Flashlight    /    L    Laser\nR    Reload    /    Alt + R    Check\nV    Melee    /    Space    Breach\n\nExit    "+("Northwest" if NetworkManager.location else "Northeast")+"\nHold still under the green light for 4s."
			storage.add_child(tip)
		else:
			tray(storage,container_title,other,0,other.size(),3,100,Vector2(170,68))
	elif page==1:
		info.text="Drag medicine onto the body or select a treatment.    Red marks wounds.    Black marks a disabled limb.    H closes Health."
		var chart:=Chart.new()
		chart.bind(self)
		chart.sync(limbs,wounds)
		body.add_child(chart)
		grid=section("HEALTH    /    DRAG MEDICINE TO A LIMB",1)
		for i in limbs.size():
			var state:String=wounds[i].to_upper()
			if limbs[i]<=0:
				state="BLACKED" if state.is_empty() else "BLACKED  /  "+state
			var row:Button=cell(grid,-1-i,"    %s    ·    %d / 100     %s"%[Actor.PARTS[i].to_upper(),limbs[i],state],428)
			row.alignment=HORIZONTAL_ALIGNMENT_LEFT
			row.add_theme_font_size_override("font_size",14)
			var style:=StyleBoxFlat.new()
			style.bg_color=Color("2a302d") if limbs[i]>0 else Color("080908")
			style.border_width_left=6
			style.border_color=Chart.tint(limbs[i]) if limbs[i]>0 else Color("f25d4a")
			row.add_theme_stylebox_override("normal",style)
			row.add_theme_color_override("font_color",Color("ff9c8a") if limbs[i]<70 else Color("dedcce"))
		var meds:=section("TREATMENT",1)
		for i in limbs.size():
			var supply:String={"Bleed":"bandage","Heavy bleed":"tourniquet","Fracture":"splint"}.get(wounds[i],"medkit" if limbs[i]<100 else "")
			var treat:=Button.new()
			treat.custom_minimum_size=Vector2(139,61)
			treat.add_theme_font_size_override("font_size",13)
			meds.add_child(treat)
			if supply.is_empty():
				treat.text="Healthy"
				treat.disabled=true
			else:
				var k:int=host.find(host.player,supply)
				treat.text=("Use " if k>=0 else "Need ")+supply.capitalize()
				treat.disabled=k<0
				treat.pressed.connect(func():act("use",k,i))
	else:
		grid=section("FIELD ORDERS",1)
		for id in GameManager.active_quests():
			var q:=GameManager.get_quest(id)
			var label:=Label.new()
			label.text=q.name+"\n"+q.description+"\n"+("Carried" if bag.any(func(it):return it.get("id","")==q.item_id) else "Find objective")
			grid.add_child(label)

func service(action:String,part:=""):
	if GameManager.workshop(action,current,part):
		NetworkManager.mirror(action,part,"",current)
		refresh()
		host._update_money()
		info.text="Policy active. Unrecovered gear returns after 90 seconds." if action=="insure" else Armory.description(item(current))
	else:
		info.text="Insufficient funds or missing part. Check Rook's stock."

func build_panel():
	var w:=item(current)
	if w.get("type","")!="weapon":
		return
	var dlg:=AcceptDialog.new()
	dlg.theme=FieldArt.skin()
	dlg.title=w.name+"    /    Workbench"
	add_child(dlg)
	var box:=VBoxContainer.new()
	box.custom_minimum_size=Vector2(475,375)
	box.add_child(FieldArt.picture(w.id,112))
	var stats:=Armory.stats(w)
	var label:=Label.new()
	label.text="Ergo %d     Recoil %d%%     Reload %.2fs     Length +%.0f cm"%[stats.ergo,roundi(stats.recoil*100),Armory.reload_seconds(w),stats.length*100]
	box.add_child(label)
	for part in ["suppressor","barrel","handguard","stock","grip","device"]:
		var btn:=Button.new()
		var installed:bool=part in w.get("mods",["device"])
		btn.text=("REMOVE     " if installed else "INSTALL     ")+LootDatabase.ITEMS[part].name
		btn.disabled=not menu or (not installed and not GameManager.stash.contains(part))
		btn.custom_minimum_size.y=30
		btn.pressed.connect(func():
			service("mod",part)
			dlg.hide()
			build_panel.call_deferred())
		box.add_child(btn)
	dlg.add_child(box)
	dlg.visibility_changed.connect(func():
		if not dlg.visible:
			dlg.queue_free())
	dlg.popup_centered(Vector2i(516,444))

extends RefCounted

const IDS=["Rifleman","Scout","Breacher","helmet","plate","rig","pack","grenade","tourniquet","bandage","medkit","splint","ammo_556","ammo_9","ammo_12","wire_spool","radio","weapon_part","quest_manifest","quest_medical_case","quest_tool_crate","quartermaster","medic","fixer"]
static var cache:Dictionary={}

const EQUIPMENT=["earset","mask","armband","glasses","knife","Sidearm","west_key","east_key","keyring","suppressor","barrel","grip","stock","device","handguard","loose_556","loose_9","loose_12","empty_556","empty_9","empty_12","quest_relay","quest_ledger","quest_sutures"]

static func icon(id:String)->Texture2D:
	if not cache.has(id):
		var extra:=id in EQUIPMENT
		var i:=EQUIPMENT.find(id) if extra else IDS.find(id)
		if i<0:
			return null
		var atlas:=AtlasTexture.new()
		atlas.atlas=load("res://assets/equipment.png" if extra else "res://assets/kit.png")
		atlas.region=Rect2((i%6)*256+2,(i/6)*256+2,252,252)
		atlas.filter_clip=true
		cache[id]=atlas
	return cache[id]

static func picture(id:String,side:int)->TextureRect:
	var rect:=TextureRect.new()
	rect.texture=icon(id)
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size=Vector2(side,side)
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return rect

static func decorate(button:Button,it:Dictionary,side:int):
	button.icon=icon(it.id)
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",side)
	button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER if button.text.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text="%s   /   %.2f kg"%[it.name,it.weight*it.quantity]
	var tile:=StyleBoxFlat.new()
	tile.bg_color=Color("101110")
	tile.set_content_margin_all(3)
	tile.set_border_width_all(1)
	tile.border_color=Color("49493e")
	tile.border_width_bottom=2
	tile.border_color=Color({"quest":"cfaa60","medical":"914f3e","weapon":"887b56"}.get(it.type,"495045"))
	button.add_theme_stylebox_override("normal",tile)

static func skin()->Theme:
	var theme:=Theme.new()
	theme.default_font_size=14
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		var box:=StyleBoxFlat.new()
		box.bg_color=Color("282d29" if state=="normal" else "424132")
		box.content_margin_left=8
		box.content_margin_right=8
		box.border_width_left=2
		box.border_color=Color("515548" if state=="normal" else "dfab5a")
		if state=="focus":
			box.draw_center=false
		for type in ["Button","OptionButton"]:
			theme.set_stylebox(state,type,box)
			theme.set_color("font_color",type,Color("d9d5c6"))
	return theme

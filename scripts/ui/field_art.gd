extends RefCounted

const IDS=["Rifleman","Scout","Breacher","helmet","plate","rig","pack","grenade","tourniquet","bandage","medkit","splint","ammo_556","ammo_9","ammo_12","wire_spool","radio","weapon_part","quest_manifest","quest_medical_case","quest_tool_crate","quartermaster","medic","fixer"]
static var cache:Dictionary={}

const EQUIPMENT=["earset","mask","armband","glasses","knife","Sidearm","west_key","east_key","keyring","suppressor","barrel","grip","stock","device","handguard","loose_556","loose_9","loose_12","empty_556","empty_9","empty_12","quest_relay","quest_ledger","quest_sutures"]

static func spare(id:String)->Texture2D:
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="192" height="192" viewBox="0 0 128 128"><defs><linearGradient id="m" x2="0" y2="1"><stop stop-color="#b5ac91"/><stop offset=".18" stop-color="#635e50"/><stop offset=".27" stop-color="#42443b"/><stop offset=".75" stop-color="#272b26"/><stop offset="1" stop-color="#696354"/></linearGradient></defs><g stroke="#191b18" stroke-width="1.5" fill="url(#m)">'
	match id:
		"K47":
			svg+='<g transform="rotate(-27 64 64)"><path d="M1 56h23V50h57v14H24V60H1Z"/><path fill="#904b26" stroke="#ae744e" d="M85 51h31l5 23h-9L86 62ZM26 51h22v11H26Z"/><path d="M47 61Q47 75 37 84L49 90Q60 78 59 61ZM66 61l7 22h9l-5-22Z"/><path fill="none" stroke="#9e9179" d="M49 66l-6 15M54 66l-6 17M53 54h27M54 57h18"/><path d="M14 54v-9h3v9M2 54v7"/></g>'
		"battery":
			svg+='<path d="M14 44l22-13h73l5 47-19 20H14Z"/><path fill="#484c41" d="M14 44h81v54H14Z"/><path d="M12 41l20-15h84L96 42Z"/><path fill="#9e4930" d="M23 39v-9h15v9Z"/><path d="M83 39v-9h14v9Z"/><rect x="22" y="52" width="63" height="29" fill="#cfa450"/><path stroke-width="4" d="M31 65h12m-6-6v12m25-6h13"/></g><g>'
		"scope","reflex":
			svg+='<rect x="25" y="78" width="78" height="10"/>'
			if id=="scope":
				svg+='<rect x="12" y="49" width="104" height="23"/><rect x="9" y="41" width="27" height="39"/><rect x="92" y="43" width="25" height="36"/><rect x="50" y="36" width="23" height="14"/><circle cx="61" cy="61" r="13"/>'
			else:
				svg+='<path d="M30 80V43l9-13h36L96 79Z"/><path fill="#813d26" stroke="#b48b55" d="M38 40h29l8 24H36Z"/><circle cx="55" cy="53" r="3" fill="#ffb942"/><circle cx="85" cy="70" r="7"/>'
		"pad","speedwell","angle":
			svg+='<g transform="rotate(18 64 64)"><path d="M32 29h64L84 47H43Z"/>'
			if id=="speedwell":
				svg+='<path d="M43 47h41l17 34H24Z"/><rect x="31" y="75" width="62" height="4" fill="#171c19"/>'
			else:
				svg+='<path d="M43 47h41l-5 53H47Z"/>'
				for i in 7:
					svg+='<path stroke="#8c8069" d="M49 %dh29"/>'%(52+i*6)
			svg+='</g>'
		"brake","short_barrel":
			svg+='<g transform="rotate(-24 64 64)"><rect x="14" y="48" width="91" height="32"/><rect x="95" y="41" width="16" height="45"/>'
			for i in (4 if id=="brake" else 9):
				svg+='<rect x="%d" y="52" width="%d" height="22" fill="#141613"/>'%[23+i*(18 if id=="brake" else 7),9 if id=="brake" else 3]
			svg+='</g>'
		_:return null
	var pic:=Image.new()
	if pic.load_svg_from_string(svg+"</g></svg>")!=OK:
		return null
	return ImageTexture.create_from_image(pic)

static func icon(id:String)->Texture2D:
	if id in ["ammo_762","empty_762","loose_762"]:
		id=id.replace("762","556")
	if not cache.has(id):
		var extra:=id in EQUIPMENT
		var i:=EQUIPMENT.find(id) if extra else IDS.find(id)
		if i<0:
			cache[id]=spare(id)
			return cache[id]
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

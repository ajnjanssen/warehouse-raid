extends RefCounted

# Equipment indices stay stable in saves and on the wire.
const WEAPONS = [24,25,30]
const AMMO_NAMES = {"ammo_762":"7.62×39", "ammo_556":"5.56×45", "ammo_9":"9×19", "ammo_12":"12 gauge"}
static var specs: Dictionary = preload("res://data/ammo.tres").records

const POCKETS=[36,37,38,39]
const PROTECTED=[20,21,22,23,33,35]
const SIZE=40

static func carried(bag:Array)->Array:
	var cells:=range(mini(24,bag.size()))
	if bag.size()==SIZE:
		cells.append_array(POCKETS)
	return cells

static func capacity(id:String) -> int:
	id=id.replace("loose_","ammo_")
	if specs.has(id):
		return specs[id][3]
	for spec in specs.values():
		if spec[0]==id:
			return spec[3]
	return 0

static func count(item:Dictionary) -> int:
	var cap:=capacity(item.get("id",""))
	return int(item.get("rounds",cap))+maxi(0,int(item.get("quantity",1))-1)*cap

static func ammo_slot(bag:Array,weapon:Dictionary) -> int:
	if not specs.has(weapon.get("id","")):
		return -1
	var best:=-1
	var most:=0
	var needed:=capacity(weapon.id)
	for i in carried(bag):
		if bag[i].get("id","")!=specs[weapon.id][0]:
			continue
		var rounds:=count(bag[i])
		if rounds>=needed:
			return i
		if rounds>most:
			best=i
			most=rounds
	return best

static func reserve(bag:Array,weapon:Dictionary) -> int:
	var total:=0
	if specs.has(weapon.get("id","")):
		for i in carried(bag):
			if bag[i].get("id","")==specs[weapon.id][0]:
				total+=count(bag[i])
	return total

static func select(bag:Array,preferred:String,require_ready:=true) -> int:
	var fallback:=-1
	for i in WEAPONS:
		if i>=bag.size() or not specs.has(bag[i].get("id","")):
			continue
		if require_ready and count(bag[i])==0 and ammo_slot(bag,bag[i])<0:
			continue
		if bag[i].id==preferred:
			return i
		if fallback<0:
			fallback=i
	return fallback

static func can_load(weapon:Dictionary,ammo:Dictionary) -> bool:
	return specs.has(weapon.get("id","")) and ammo.get("id","")==specs[weapon.id][0] and count(ammo)>0 and count(weapon)<capacity(weapon.id)

static func load_magazine(weapon:Dictionary,bag:Array,index:int,emergency:=false) -> bool:
	if index<0 or index>=bag.size() or not can_load(weapon,bag[index]):
		return false
	var cap:=capacity(weapon.id)
	var old:=0 if emergency else count(weapon)
	var remaining:=count(bag[index])
	var used:=mini(cap-old,remaining)
	weapon.rounds=old+used
	remaining-=used
	if remaining==0:
		bag[index]=LootDatabase.make_item(specs[weapon.id][0].replace("ammo_","empty_")) if not emergency and weapon.id!="Breacher" else {}
	else:
		var bundle:=capacity(bag[index].id)
		bag[index].quantity=ceili(float(remaining)/bundle)
		bag[index].rounds=1+(remaining-1)%bundle
	return true

static func description(item:Dictionary) -> String:
	if item.is_empty():
		return ""
	var desc:String=item.name
	if specs.has(item.id):
		desc+="   ·   %s   ·   %d/%d loaded"%[AMMO_NAMES[specs[item.id][0]],count(item),capacity(item.id)]
	elif item.type in ["ammunition","loose"]:
		desc+="   ·   %d rounds"%count(item)
	elif item.type=="medical":
		desc+="   ·   "+str({"bandage":"Light bleeding","tourniquet":"Heavy bleeding","splint":"Fracture","medkit":"Restore health"}.get(item.id,""))
	elif item.type=="quest":
		desc+="   ·   Extract and turn in to your trader"
	if item.get("fir",false):
		desc+="   ·   Found in raid"
	if item.has("policy"):
		desc+="   ·   Insured"
	return desc+"   ·   %.2f kg"%(item.weight*item.quantity)

const SLOTS={
	"Muzzle":["suppressor","brake"],"Barrel":["barrel","short_barrel"],"Optic":["reflex","scope"],"Stock":["stock","pad"],
	"Device":["device"],"Forend":["handguard"],"Grip":["grip","angle"],"Magazine":["speedwell"]
}
const EFFECTS={
	"suppressor":"Quiet report    /    −10 ergo","brake":"−18% recoil    /    Loud report",
	"barrel":"−12% recoil    /    Tighter groups","short_barrel":"+14 ergo    /    Wider spread",
	"reflex":"−25% aimed spread","scope":"Longer view    /    −38% aimed spread",
	"stock":"+12 ergo","pad":"−15% recoil","device":"T flashlight    /    L laser",
	"handguard":"+7 ergo    /    −7% recoil","grip":"+9 ergo    /    −17% recoil",
	"angle":"+14 ergo    /    −6% recoil","speedwell":"−22% reload time"
}
static func socket(part:String)->String:
	for key in SLOTS:
		if part in SLOTS[key]:
			return key
	return ""

static func supports(id:String,part:String)->bool:
	if socket(part)=="":
		return false
	if id=="Sidearm":
		return part in ["suppressor","brake","device","reflex","speedwell"]
	if id=="Breacher":
		return part not in ["suppressor","scope","speedwell"]
	return specs.has(id)

static func fitted(mods:Array,key:String)->String:
	for part in mods:
		if socket(part)==key:
			return part
	return ""

static func with_part(bits:Array,part:String)->Array:
	var out:=bits.duplicate()
	var current:=fitted(bits,socket(part))
	out.erase(current)
	if current!=part:
		out.append(part)
	return out

static func reload_seconds(w:Dictionary,emergency:=false)->float:
	var seconds:float={"Rifleman":1.02,"Scout":.85,"Sidearm":.69,"Breacher":1.18,"K47":1.07}.get(w.get("id",""),1.0)
	return seconds*float(stats(w).handling)*(.59 if emergency else 1.0)*(.78 if "speedwell" in w.get("mods",[]) else 1.)

static func stats(w:Dictionary)->Dictionary:
	var bits:Array=w.get("mods",["device"] if specs.has(w.get("id","")) else [])
	var quiet:bool="suppressor" in bits
	var heavy:bool="barrel" in bits
	var short:bool="short_barrel" in bits
	var ergo:=50+12*int("stock" in bits)+9*int("grip" in bits)+7*int("handguard" in bits)-10*int(quiet)-6*int(heavy)+14*int(short)+14*int("angle" in bits)-6*int("scope" in bits)
	var recoil:=1.0-.17*int("grip" in bits)-.12*int(heavy)-.07*int("handguard" in bits)-.18*int("brake" in bits)-.15*int("pad" in bits)-.06*int("angle" in bits)
	var accuracy:=(1.0-.23*int(heavy)+.27*int(short))*(.62 if "scope" in bits else (.75 if "reflex" in bits else 1.))
	return {"ergo":ergo,"recoil":recoil,"accuracy":accuracy,"zoom":1.1 if "scope" in bits else 0.,
		"handling":1.0+(50-ergo)*.006,"quiet":quiet,"length":.19*int(quiet)+.12*int(heavy)-.14*int(short),"device":"device" in bits}

static func pack_magazine(gear:Array,stash:Array,i:int)->bool:
	var array:=gear if i<100 else stash
	var k:=i if i<100 else i-100
	if k<0 or k>=array.size() or array[k].get("type","") not in ["loose","empty_mag","ammunition"]:
		return false
	var source:Dictionary=array[k]
	var suffix:String=source.id.get_slice("_",1)
	var selected_loose:bool=source.type=="loose"
	for cells in [gear,stash]:
		for j in cells.size():
			var mate:Dictionary=cells[j]
			var rounds:Dictionary=source if selected_loose else mate
			var mag:Dictionary=mate if selected_loose else source
			if rounds.get("id","")!="loose_"+suffix or mag.get("id","") not in ["empty_"+suffix,"ammo_"+suffix]:
				continue
			var cap:=capacity("ammo_"+suffix)
			var n:=count(mag)
			var used:=mini(cap-n,count(rounds))
			if used<=0:
				continue
			var filled:=LootDatabase.make_item("ammo_"+suffix)
			filled.rounds=n+used
			filled.issued=mag.get("issued",false)
			if selected_loose:
				cells[j]=filled
			else:
				array[k]=filled
			rounds.rounds=count(rounds)-used
			if rounds.rounds<=0:
				if selected_loose:
					array[k]={}
				else:
					cells[j]={}
			return true
	return false

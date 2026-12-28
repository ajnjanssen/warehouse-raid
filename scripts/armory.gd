extends RefCounted

# Equipment indices stay stable in saves and on the wire.
const WEAPONS = [24,25,30]
const AMMO_NAMES = {"ammo_556":"5.56×45", "ammo_9":"9×19", "ammo_12":"12 gauge"}
static var specs: Dictionary = preload("res://data/ammo.tres").records

static func capacity(id:String) -> int:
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
	for i in mini(24,bag.size()):
		if bag[i].get("id","")==specs[weapon.id][0] and count(bag[i])>0:
			return i
	return -1

static func reserve(bag:Array,weapon:Dictionary) -> int:
	var total:=0
	if specs.has(weapon.get("id","")):
		for i in mini(24,bag.size()):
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
		bag[index]={}
	else:
		bag[index].quantity=ceili(float(remaining)/cap)
		bag[index].rounds=1+(remaining-1)%cap
	return true

static func description(item:Dictionary) -> String:
	if item.is_empty():
		return ""
	var desc:String=item.name
	if specs.has(item.id):
		desc+="   ·   %s   ·   %d/%d loaded"%[AMMO_NAMES[specs[item.id][0]],count(item),capacity(item.id)]
	elif item.type=="ammunition":
		desc+="   ·   %d rounds"%count(item)
	elif item.type=="medical":
		desc+="   ·   "+str({"bandage":"Light bleeding","tourniquet":"Heavy bleeding","splint":"Fracture","medkit":"Restore health"}.get(item.id,""))
	elif item.type=="quest":
		desc+="   ·   Extract and turn in to your trader"
	return desc+"   ·   %.2f kg"%(item.weight*item.quantity)
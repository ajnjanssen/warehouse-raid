extends Node

const POINTS = {"manifest":[Vector3(10,0,-12),Vector3(18,0,-6),Vector3(8,0,-8)],
"medical_case":[Vector3(-17,0,-6),Vector3(-11,0,-11),Vector3(-18,0,-12)],
"relay":[Vector3(-11,0,20),Vector3(-2,0,22),Vector3(14,0,23)],
"ledger":[Vector3(14,0,5),Vector3(10,0,12),Vector3(18,0,13)],
"sutures":[Vector3(2,0,-6),Vector3(-2,0,1),Vector3(5,0,8)],
"tool_crate":[Vector3(2,0,10),Vector3(14,0,8),Vector3(-4,0,-9)]}

func objectives(profiles: Array,rng:=RandomNumberGenerator.new()) -> Dictionary:
	var result := {}
	for p in profiles:
		for id in p.active:
			if id in p.done or not POINTS.has(id):
				continue
			var key = GameManager.get_quest(id).item_id
			if result.has(key):
				continue
			var held := false
			for item in p.stash + p.gear:
				if item.get("id","") == key and item.get("fir",true):
					held = true
			if not held:
				result[key] = POINTS[id][rng.randi_range(0,POINTS[id].size()-1)]
	return result

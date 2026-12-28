extends RefCounted

const BULLET_MASK := 1 | 2 | 4

static func volley(shooter: Node2D, origin: Vector2, direction: Vector2, damage: float, max_range: float, pellets: int = 1, spread: float = 0.0) -> Array:
	var results: Array = []
	var base := direction.normalized()
	for _i in pellets:
		var dir := base.rotated(randf_range(-spread, spread)) if spread > 0.0 else base
		results.append(_shot(shooter, origin, dir, damage, max_range))
	return results

static func _shot(shooter: Node2D, origin: Vector2, dir: Vector2, damage: float, max_range: float) -> Dictionary:
	var space := shooter.get_world_2d().direct_space_state
	var from := origin
	var left := max_range
	var pen := 1.0
	var excluded: Array[RID] = [shooter.get_rid()]
	var guard := 0
	while left > 2.0 and guard < 4:
		guard += 1
		var query := PhysicsRayQueryParameters2D.create(from, from + dir * left)
		query.exclude = excluded
		query.collision_mask = BULLET_MASK
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return {"point": from + dir * left, "collider": null, "head": false}
		var collider: Object = hit.collider
		if collider is Node and (collider as Node).is_in_group("wood"):
			excluded.append((collider as CollisionObject2D).get_rid())
			from = hit.position + dir * 3.0
			left = max_range - origin.distance_to(from)
			pen *= 0.6
			continue
		var head := false
		if collider is Node and (collider as Node).has_method("receive_hit"):
			if (collider as Node).has_method("is_head_hit"):
				head = (collider as Node).is_head_hit(hit.position)
			var dealt := damage * pen * (2.5 if head else 1.0)
			(collider as Node).receive_hit(dealt, head, origin)
		return {"point": hit.position, "collider": collider, "head": head}
	return {"point": from, "collider": null, "head": false}

extends "res://scripts/actor.gd"

const Combat = preload("res://scripts/combat.gd")
const Sfx = preload("res://scripts/sfx.gd")

enum State { PATROL, SUSPICIOUS, INVESTIGATE, ALERT, COMBAT, SEARCH, RETREAT }

@export var profile: StringName = &"scav"
var waypoints: PackedVector2Array = PackedVector2Array()
var waypoint_index := 0
var state: State = State.PATROL
var last_known_position := Vector2.ZERO
var detection := 0.0
var alert_left := 0.0
var suspicious_left := 0.0
var investigate_left := 0.0
var search_left := 0.0
var aim_left := 0.0
var fire_cooldown := 0.0
var step_timer := 0.2
var pause_left := 0.0
var sweep_target := 0.0
var cover_target := Vector2.INF
var cover_cooldown := 0.0
var flank_target := Vector2.INF
var flank_left := 0.0
var grenade_cooldown := 0.0
var retreat_left := 0.0
var stuck_left := 0.0
var reaction_seconds := 1.8
var sight_range := 460.0
var turn_speed := 2.4
var base_accuracy := 0.18
var shot_interval := 1.0
var shot_damage := 14.0
var scavenger := true
var can_flank := false
var can_throw_grenade := false

func _configure() -> void:
	body_color = Color("6a4632") if scavenger else Color("515c58")
	head_color = Color("2a2622") if scavenger else Color("333a39")
	max_health = 100.0
	health = max_health
	add_to_group("enemies")
	NoiseBus.noise_emitted.connect(_on_noise)

func _physics_process(delta: float) -> void:
	if not alive:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	fire_cooldown = maxf(fire_cooldown - delta, 0.0)
	cover_cooldown = maxf(cover_cooldown - delta, 0.0)
	grenade_cooldown = maxf(grenade_cooldown - delta, 0.0)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_update_player_visibility(player)
	var visible_target: bool = player != null and player.alive and _can_see_player(player, 86.0)
	var peripheral_target: bool = not visible_target and player != null and player.alive and _can_see_player(player, 145.0)
	if visible_target:
		last_known_position = player.global_position
		var distance_factor := clampf(1.0 - global_position.distance_to(player.global_position) / sight_range, 0.15, 1.0)
		var light_factor: float = _raid().player_visibility_factor(player)
		var posture_factor := 0.52 if player.crouching else 1.0
		detection = minf(detection + delta * distance_factor * light_factor * posture_factor / reaction_seconds, 1.0)
		if state == State.PATROL or state == State.INVESTIGATE or state == State.SEARCH:
			if detection >= 0.18:
				_enter_state(State.SUSPICIOUS)
				suspicious_left = randf_range(0.35, 0.8)
		if detection >= 1.0 and state != State.COMBAT and state != State.ALERT:
			_enter_state(State.ALERT)
			alert_left = reaction_seconds
	elif peripheral_target:
		last_known_position = player.global_position
		detection = minf(detection + delta * 0.08, 0.35)
		if state == State.PATROL:
			_enter_state(State.SUSPICIOUS)
			suspicious_left = randf_range(0.5, 1.0)
	else:
		detection = maxf(detection - delta * 0.12, 0.0)
	match state:
		State.PATROL:
			_patrol(delta)
		State.SUSPICIOUS:
			_suspicious(delta)
		State.INVESTIGATE:
			_investigate(delta)
		State.ALERT:
			_alert(delta, visible_target)
		State.COMBAT:
			_combat(delta, player, visible_target)
		State.SEARCH:
			_search(delta)
		State.RETREAT:
			_retreat(delta)
	_steps(delta)
	move_and_slide()
	_update_stuck(delta)

func _can_see_player(player: Node2D, fov_degrees: float) -> bool:
	var to := player.global_position - global_position
	var distance := to.length()
	if distance > sight_range:
		return false
	if distance > 8.0 and absf(Vector2.RIGHT.rotated(rotation).angle_to(to)) > deg_to_rad(fov_degrees):
		return false
	var raid := _raid()
	return raid == null or raid.line_clear(global_position, player.global_position)

func _update_player_visibility(player: Node2D) -> void:
	if player == null or not player.alive:
		visible = false
		return
	var raid := _raid()
	if raid == null or not raid.line_clear(player.global_position, global_position):
		visible = false
		return
	var distance := player.global_position.distance_to(global_position)
	visible = distance <= 72.0 or raid.is_position_illuminated(global_position) \
		or (player.flashlight_enabled and distance <= 440.0 \
		and absf(Vector2.RIGHT.rotated(player.rotation).angle_to(global_position - player.global_position)) <= deg_to_rad(38.0))

func _patrol(delta: float) -> void:
	if waypoints.is_empty():
		velocity = velocity.move_toward(Vector2.ZERO, 180.0 * delta)
		return
	if pause_left > 0.0:
		pause_left -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
		rotation = rotate_toward(rotation, sweep_target, turn_speed * 0.45 * delta)
		if pause_left <= 0.0:
			waypoint_index = (waypoint_index + 1) % waypoints.size()
		return
	if _move_toward(waypoints[waypoint_index], 72.0, delta):
		pause_left = randf_range(0.45, 1.3)
		sweep_target = rotation + randf_range(-1.3, 1.3)

func _suspicious(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 220.0 * delta)
	_turn_toward(last_known_position, delta)
	suspicious_left -= delta
	if suspicious_left <= 0.0:
		_enter_state(State.INVESTIGATE)
		investigate_left = randf_range(3.0, 5.0)

func _investigate(delta: float) -> void:
	if _move_toward(last_known_position, 94.0, delta):
		velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
		_turn_toward(last_known_position + Vector2.RIGHT.rotated(Time.get_ticks_msec() * 0.001) * 80.0, delta)
		investigate_left -= delta
		if investigate_left <= 0.0:
			_enter_state(State.PATROL)

func _alert(delta: float, has_sight: bool) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 280.0 * delta)
	_turn_toward(last_known_position, delta)
	alert_left -= delta
	if alert_left <= 0.0:
		if has_sight:
			_enter_state(State.COMBAT)
		else:
			_enter_state(State.SEARCH)
			search_left = randf_range(3.0, 5.0)

func _combat(delta: float, player: Node2D, has_sight: bool) -> void:
	if not has_sight or player == null:
		_enter_state(State.SEARCH)
		search_left = randf_range(3.0, 5.0)
		cover_target = Vector2.INF
		return
	last_known_position = player.global_position
	_turn_toward(last_known_position, delta)
	if can_throw_grenade and grenade_cooldown <= 0.0:
		var distance := global_position.distance_to(player.global_position)
		if distance > 150.0 and distance < 500.0 and randf() < 0.003:
			_throw_grenade(last_known_position)
			grenade_cooldown = 12.0
	if can_flank:
		if flank_left <= 0.0 and flank_target == Vector2.INF and randf() < 0.006:
			var side := (last_known_position - global_position).normalized().orthogonal()
			flank_target = last_known_position + side * (180.0 if randf() > 0.5 else -180.0)
			flank_left = 2.2
		if flank_target != Vector2.INF and flank_left > 0.0:
			flank_left -= delta
			_move_toward(flank_target, 115.0, delta)
			if flank_left <= 0.0 or global_position.distance_to(flank_target) < 24.0:
				flank_target = Vector2.INF
		elif not can_flank:
			velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
	if scavenger and health < max_health * 0.32:
		_enter_state(State.RETREAT)
		retreat_left = randf_range(2.5, 4.0)
		return
	if not cover_target.is_finite() and cover_cooldown <= 0.0 and (not scavenger or randf() < 0.08):
		cover_target = _find_cover(last_known_position)
		cover_cooldown = randf_range(4.0, 7.0)
	if cover_target.is_finite() and global_position.distance_to(cover_target) > 24.0:
		_move_toward(cover_target, 110.0, delta)
	elif flank_target == Vector2.INF:
		velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
	aim_left += delta
	if aim_left >= (0.65 if scavenger else 0.38) and fire_cooldown <= 0.0:
		_shoot()
		aim_left = 0.0

func _search(delta: float) -> void:
	var reached := _move_toward(last_known_position, 82.0, delta)
	search_left -= delta
	if reached:
		velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
		rotation += sin(Time.get_ticks_msec() * 0.002) * delta * 0.7
	if search_left <= 0.0:
		_enter_state(State.PATROL)

func _retreat(delta: float) -> void:
	retreat_left -= delta
	var away := (global_position - last_known_position).normalized()
	if away.length_squared() < 0.01:
		away = Vector2.RIGHT.rotated(rotation + PI)
	rotation = away.angle()
	velocity = velocity.lerp(away * 130.0, 1.0 - exp(-4.0 * delta))
	if retreat_left <= 0.0:
		_enter_state(State.SEARCH)
		search_left = 2.0

func _move_toward(target: Vector2, speed: float, delta: float) -> bool:
	var offset := target - global_position
	if offset.length() <= 16.0:
		velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
		return true
	var direction := offset.normalized()
	rotation = rotate_toward(rotation, direction.angle(), turn_speed * delta)
	velocity = velocity.lerp(direction * speed * speed_scale(), 1.0 - exp(-5.0 * delta))
	return false

func _turn_toward(target: Vector2, delta: float) -> void:
	var to := target - global_position
	if to.length_squared() > 1.0:
		rotation = rotate_toward(rotation, to.angle(), turn_speed * delta)

func _find_cover(threat: Vector2) -> Vector2:
	var raid := _raid()
	if raid == null:
		return Vector2.INF
	var best := Vector2.INF
	var best_distance := 420.0
	for node in get_tree().get_nodes_in_group("cover"):
		if not node is Node2D:
			continue
		var cover_pos := (node as Node2D).global_position
		var distance := global_position.distance_to(cover_pos)
		if distance > best_distance:
			continue
		var away := (cover_pos - threat).normalized()
		var candidate := cover_pos + away * 42.0
		if not raid.line_clear(candidate, threat):
			best = candidate
			best_distance = distance
	return best

func _shoot() -> void:
	fire_cooldown = shot_interval
	var spread := base_accuracy * (1.7 if scavenger else 1.0)
	var direction := Vector2.RIGHT.rotated(rotation + randf_range(-spread, spread))
	var origin := global_position + direction * 22.0
	var shots: Array = Combat.volley(self, origin, direction, shot_damage, 760.0, 1, 0.0)
	var raid := _raid()
	for shot in shots:
		if raid == null:
			continue
		raid.add_tracer(origin, shot.point)
		raid.add_spark(shot.point)
		if shot.collider != null and shot.collider.has_method("receive_hit"):
			raid.add_stain(shot.point)
		elif shot.collider != null:
			raid.add_impact(shot.point)
	if raid != null:
		raid.add_flash(origin, 68.0, 0.055)
	NoiseBus.emit_noise(global_position, 740.0, &"gunshot", get_instance_id())
	NoiseBus.play_at(Sfx.shotgun() if scavenger else Sfx.rifle(), global_position, -3.0)

func _throw_grenade(target: Vector2) -> void:
	var grenade := Node2D.new()
	grenade.set_script(load("res://scripts/world/grenade.gd"))
	grenade.setup(target)
	grenade.global_position = global_position
	get_tree().current_scene.add_child(grenade)
	NoiseBus.emit_noise(global_position, 220.0, &"grenade", get_instance_id())

func _on_noise(origin: Vector2, radius: float, kind: StringName, source: int) -> void:
	if not alive or source == get_instance_id():
		return
	var hearing_multiplier := 1.15 if scavenger else 0.9
	if global_position.distance_to(origin) > radius * hearing_multiplier:
		return
	if kind == &"step" and scavenger and randf() < 0.35:
		return
	last_known_position = origin
	if state != State.COMBAT and state != State.ALERT:
		_enter_state(State.SUSPICIOUS)
		suspicious_left = randf_range(0.4, 1.1) if scavenger else 0.3
		if kind == &"gunshot" or kind == &"grenade":
			suspicious_left *= 0.5

func _enter_state(next_state: State) -> void:
	state = next_state
	if next_state != State.COMBAT:
		aim_left = 0.0

func _steps(delta: float) -> void:
	if velocity.length() < 18.0:
		return
	step_timer -= delta
	if step_timer > 0.0:
		return
	step_timer = 0.48 if scavenger else 0.38
	NoiseBus.emit_noise(global_position, 145.0, &"step", get_instance_id())
	NoiseBus.play_at(Sfx.step(), global_position, -14.0)

func _update_stuck(delta: float) -> void:
	if velocity.length() > 12.0 and get_real_velocity().length() < 5.0:
		stuck_left += delta
	else:
		stuck_left = 0.0
	if stuck_left < 1.0:
		return
	stuck_left = 0.0
	if state == State.PATROL and not waypoints.is_empty():
		waypoint_index = (waypoint_index + 1) % waypoints.size()
	elif state != State.COMBAT:
		_enter_state(State.SEARCH)
		search_left = 1.5

func _on_hurt(_amount: float, _is_head: bool, from: Vector2) -> void:
	last_known_position = from
	if scavenger and health < max_health * 0.32 and state != State.RETREAT:
		_enter_state(State.RETREAT)
		retreat_left = 3.0

func _on_death() -> void:
	velocity = Vector2.ZERO
	var corpse := Node2D.new()
	corpse.set_script(load("res://scripts/world/loot_container.gd"))
	corpse.setup("scav_body", "Scav body")
	corpse.position = global_position
	get_tree().current_scene.add_child(corpse)

func _raid() -> Node:
	return get_tree().get_first_node_in_group("raid")

func flashlight_range() -> float:
	return 280.0 if state == State.PATROL else 360.0

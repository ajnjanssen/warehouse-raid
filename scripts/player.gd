extends "res://scripts/actor.gd"

const Combat = preload("res://scripts/combat.gd")
const Sfx = preload("res://scripts/sfx.gd")

var mag := 30
var reserve := 60
var fire_cooldown := 0.0
var reloading := 0.0
var reload_time := 1.35
var mag_capacity := 30
var reserve_capacity := 300
var armor_rating := 0.0
var weapon_damage := 34.0
var weapon_fire_interval := 0.1
var weapon_pellets := 1
var weapon_spread := 0.012
var weapon_range := 920.0
var weapon_sound := "rifle"
var step_timer := 0.2
var channel_target: Node = null
var channel_time := 0.0
var pain := 0.0
var loot := 0

func _configure() -> void:
	body_color = Color("5c6844")
	head_color = Color("c2b28a")
	band_color = Color("c46a28")
	var kit: Dictionary = GameManager.get_loadout()
	max_health = kit.health
	health = max_health
	mag = kit.mag
	mag_capacity = kit.mag
	reserve = kit.reserve
	reserve_capacity = maxi(kit.reserve * 4, kit.reserve)
	armor_rating = kit.armor_rating
	weapon_damage = kit.damage
	weapon_fire_interval = kit.fire_interval
	weapon_pellets = kit.pellets
	weapon_spread = kit.spread
	weapon_range = kit.range
	weapon_sound = kit.sound
	loadout_speed = kit.speed
	add_to_group("player")
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.zoom = Vector2(1.35, 1.35)
	add_child(cam)
	cam.make_current()
	rotation = -PI * 0.5

var loadout_speed := 1.0

func _physics_process(delta: float) -> void:
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		var mouse_position := get_viewport().get_mouse_position()
		var viewport_size := get_viewport().get_visible_rect().size
		var look_delta: Vector2 = (mouse_position - viewport_size * 0.5) / max(viewport_size.length(), 1.0)
		cam.offset = cam.offset.lerp(look_delta * 170.0, 1.0 - exp(-8.0 * delta))
	if not alive:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	fire_cooldown = maxf(fire_cooldown - delta, 0.0)
	pain = maxf(pain - delta, 0.0)
	_tick_injuries(delta)
	var raid := _raid()
	if raid != null and raid.inventory_open:
		_drop_channel()
		velocity = Vector2.ZERO
		move_and_slide()
		return
	_aim()
	if Input.is_action_just_pressed("flashlight"):
		flashlight_enabled = not flashlight_enabled
	if Input.is_action_just_pressed("laser"):
		laser_enabled = not laser_enabled
		queue_redraw()
	crouching = Input.is_action_pressed("crouch")
	var slow := false
	if reloading > 0.0:
		reloading -= delta
		reload_ratio = 1.0 - clampf(reloading / reload_time, 0.0, 1.0)
		queue_redraw()
		slow = true
		if reloading <= 0.0:
			_finish_reload()
	else:
		if reload_ratio >= 0.0:
			reload_ratio = -1.0
			queue_redraw()
		_channel(delta)
		slow = channel_target != null
		if channel_target == null and Input.is_action_pressed("fire"):
			_fire()
		if channel_target == null and Input.is_action_just_pressed("reload"):
			_start_reload()
		if Input.is_action_just_pressed("interact"):
			_try_door()
	velocity = _move_velocity(delta, slow)
	_footsteps(delta)
	move_and_slide()

func _aim() -> void:
	var to := get_global_mouse_position() - global_position
	if to.length_squared() > 1.0:
		rotation = to.angle()

func _move_velocity(delta: float, slow: bool) -> Vector2:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var sprinting := Input.is_action_pressed("sprint") and dir.length_squared() > 0.0 and not slow and not crouching
	var speed := 255.0 if sprinting else 170.0
	if slow:
		speed = 40.0
	elif crouching:
		speed = 85.0
	speed *= speed_scale() * loadout_speed
	return velocity.lerp(dir * speed, 1.0 - exp(-14.0 * delta))

func _footsteps(delta: float) -> void:
	if velocity.length() < 20.0:
		return
	step_timer -= delta
	if step_timer > 0.0:
		return
	var sprinting := velocity.length() > 210.0
	var sneaking := crouching
	step_timer = 0.26 if sprinting else (0.48 if sneaking else 0.36)
	var noise_radius := 280.0 if sprinting else (90.0 if sneaking else 160.0)
	NoiseBus.emit_noise(global_position, noise_radius, &"step", get_instance_id())
	NoiseBus.play_at(Sfx.step(), global_position, -18.0 if sprinting else (-26.0 if sneaking else -22.0))

func _fire() -> void:
	if fire_cooldown > 0.0:
		return
	if mag <= 0:
		fire_cooldown = 0.18
		NoiseBus.play_at(Sfx.empty(), global_position, -10.0)
		return
	mag -= 1
	fire_cooldown = weapon_fire_interval
	var dir := Vector2.RIGHT.rotated(rotation)
	var origin := global_position + dir * 22.0
	var spread := weapon_spread * (0.55 if crouching else 1.0)
	var shots: Array = Combat.volley(self, origin, dir, weapon_damage, weapon_range, weapon_pellets, spread)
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
	if raid:
		raid.add_shell(global_position + Vector2.RIGHT.rotated(rotation + PI * 0.5) * 8.0, rotation + PI * 0.5)
		raid.add_flash(origin, 56.0, 0.045)
	NoiseBus.emit_noise(global_position, 700.0, &"gunshot", get_instance_id())
	NoiseBus.play_at(Sfx.shotgun() if weapon_sound == "shotgun" else Sfx.rifle(), global_position, -5.0)
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 4.0

func _start_reload() -> void:
	if reloading > 0.0 or mag >= mag_capacity or reserve <= 0:
		return
	reloading = reload_time
	reload_ratio = 0.0
	NoiseBus.emit_noise(global_position, 120.0, &"reload", get_instance_id())
	NoiseBus.play_at(Sfx.reload(), global_position, -8.0)
	queue_redraw()

func add_reserve(rounds: int) -> int:
	var amount := mini(maxi(rounds, 0), reserve_capacity - reserve)
	reserve += amount
	return amount

func receive_hit(amount: float, is_head: bool, from: Vector2) -> void:
	super.receive_hit(amount * (1.0 - armor_rating), is_head, from)

func _finish_reload() -> void:
	var take := mini(mag_capacity - mag, reserve)
	mag += take
	reserve -= take
	reloading = 0.0
	reload_ratio = -1.0
	queue_redraw()

func _try_door() -> void:
	var target := _nearest_interactable()
	if target != null and target.has_method("interact") and not target.has_method("channel"):
		target.interact(self)

func _channel(delta: float) -> void:
	if not Input.is_action_pressed("interact"):
		_drop_channel()
		return
	var target := _nearest_interactable()
	if target == null or not target.has_method("channel"):
		_drop_channel()
		return
	if target.has_method("can_channel") and not target.can_channel():
		_drop_channel()
		return
	if channel_target != target:
		channel_target = target
		channel_time = 0.0
	channel_time += delta
	target.channel(self, channel_time)
	if channel_time >= float(target.hold_seconds):
		target.complete(self)
		_drop_channel()

func _drop_channel() -> void:
	if channel_target != null and is_instance_valid(channel_target) and channel_target.has_method("cancel_channel"):
		channel_target.cancel_channel()
	channel_target = null
	channel_time = 0.0

func _nearest_interactable() -> Node:
	var best: Node = null
	var best_d := 58.0
	for node in get_tree().get_nodes_in_group("interactable"):
		if not node is Node2D:
			continue
		var d := global_position.distance_to((node as Node2D).global_position)
		if d < best_d:
			best = node
			best_d = d
	return best

func _raid() -> Node:
	return get_tree().get_first_node_in_group("raid")

func _on_hurt(amount: float, is_head: bool, from: Vector2) -> void:
	super._on_hurt(amount, is_head, from)
	pain = 1.0
	var part := "Head" if is_head else _choose_hit_part()
	body_parts[part] = maxf(float(body_parts[part]) - amount, 0.0)
	if body_parts[part] <= 0.0 and part in ["Left Arm", "Right Arm", "Left Leg", "Right Leg"]:
		injuries[part] = "fracture"
	if randf() < 0.18:
		injuries[part] = "bleeding"
	_drop_channel()
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		var kick := global_position - from
		if kick.length_squared() > 1.0:
			cam.offset = kick.normalized() * 8.0

func _on_death() -> void:
	var raid := _raid()
	if raid:
		raid.player_down()

var body_parts := {
	"Head": 100.0,
	"Thorax": 100.0,
	"Stomach": 100.0,
	"Left Arm": 100.0,
	"Right Arm": 100.0,
	"Left Leg": 100.0,
	"Right Leg": 100.0,
}
var injuries: Dictionary = {}
var bleeding_damage := 0.0

func _choose_hit_part() -> String:
	var roll := randi_range(0, 99)
	if roll < 32:
		return "Thorax"
	if roll < 50:
		return "Stomach"
	if roll < 75:
		return "Left Arm" if randf() < 0.5 else "Right Arm"
	return "Left Leg" if randf() < 0.5 else "Right Leg"

func _tick_injuries(delta: float) -> void:
	var bleeding := false
	for part in injuries:
		if injuries[part] == "bleeding":
			bleeding = true
			break
	if bleeding:
		health = maxf(health - delta * 0.75, 0.0)
		if health <= 0.0:
			receive_hit(0.0, false, global_position)

func apply_medical(item: Dictionary, part: String) -> bool:
	if not body_parts.has(part):
		return false
	var item_id: String = item.get("id", "")
	if item_id == "bandage":
		if injuries.get(part, "") != "bleeding":
			return false
		injuries.erase(part)
		return true
	if item_id == "splint":
		if injuries.get(part, "") != "fracture":
			return false
		injuries.erase(part)
		return true
	if item_id == "medkit":
		if body_parts[part] >= 100.0 and health >= max_health and injuries.get(part, "") != "bleeding":
			return false
		body_parts[part] = minf(float(body_parts[part]) + 45.0, 100.0)
		health = minf(health + 20.0, max_health)
		if injuries.get(part, "") == "bleeding":
			injuries.erase(part)
		return true
	return false

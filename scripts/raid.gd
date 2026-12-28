extends Node2D

var occluders: Array = []
var lamps: Array = []
var flashes: Array = []
var effects: Node2D
var stains: Node2D
var mask_vp: SubViewport
var mask_root: Node2D
var mask_cam: Camera2D
var mask_polys: Array[Polygon2D] = []
var mask_used := 0
var fog: ColorRect
var vignette: ColorRect
var ending := false
var mask_bound := false
var raid_overlay: Node
var inventory_open := false
var light_texture: Texture2D

func _ready() -> void:
	add_to_group("raid")
	_bind_inputs()
	_build_mask()
	_build_world()
	_build_overlay()
	print("Warehouse Raid | WASD move | Shift sprint | C crouch | mouse aim | LMB fire | R reload | F flashlight | L laser | E interact/search | TAB inventory | Esc close")
	var shot := OS.get_environment("RAID_SHOT")
	if shot != "":
		_debug_shot(shot)

func _bind_inputs() -> void:
	_bind("move_up", KEY_W)
	_bind("move_down", KEY_S)
	_bind("move_left", KEY_A)
	_bind("move_right", KEY_D)
	_bind("sprint", KEY_SHIFT)
	_bind("reload", KEY_R)
	_bind("flashlight", KEY_F)
	_bind("laser", KEY_L)
	_bind("crouch", KEY_C)
	_bind("interact", KEY_E)
	_bind("inventory", KEY_TAB)
	if InputMap.has_action("fire"):
		return
	InputMap.add_action("fire")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("fire", click)

func _bind(action: String, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		if raid_overlay != null and raid_overlay.is_open():
			raid_overlay.close_inventory()
		else:
			get_tree().quit()
	if Input.is_action_just_pressed("inventory") and raid_overlay != null:
		raid_overlay.toggle_inventory()
	_sync_views()
	_update_mask(delta)

func _draw() -> void:
	draw_rect(Rect2(32, 32, 3136, 2048), Color("4a4c48"), true)
	draw_rect(Rect2(64, 900, 3072, 220), Color("3e403c"), true)
	draw_rect(Rect2(2360, 64, 776, 680), Color("5b5749"), true)
	draw_rect(Rect2(96, 64, 800, 570), Color("4b4d45"), true)
	draw_rect(Rect2(960, 1260, 670, 780), Color("504b40"), true)
	draw_rect(Rect2(1640, 64, 700, 520), Color("4c4e47"), true)
	var grid := Color(1, 1, 1, 0.05)
	var x := 64
	while x < 3168:
		draw_line(Vector2(x, 32), Vector2(x, 2080), grid, 1.0)
		x += 48
	var y := 32
	while y < 2080:
		draw_line(Vector2(32, y), Vector2(3168, y), grid, 1.0)
		y += 48

func _build_world() -> void:
	add_lamp(Vector2(430, 390), 300.0, Color("c4c6ad"), true)
	add_lamp(Vector2(1320, 330), 285.0, Color("c4c6ad"), true)
	add_lamp(Vector2(1980, 820), 310.0, Color("c4c6ad"), true)
	add_lamp(Vector2(2750, 1100), 270.0, Color("c4c6ad"), true)
	_build_floor()
	_build_decals()
	_create_fluorescent_light(Vector2(430, 390), 305.0)
	_create_fluorescent_light(Vector2(1320, 330), 290.0)
	_create_fluorescent_light(Vector2(1980, 820), 315.0)
	_create_fluorescent_light(Vector2(2750, 1100), 275.0)
	for rect in [
		Rect2(0, 0, 3200, 32),
		Rect2(0, 2080, 3200, 32),
		Rect2(0, 0, 32, 2112),
		Rect2(3168, 0, 32, 2112),
		Rect2(900, 32, 28, 500),
		Rect2(900, 740, 28, 1340),
		Rect2(1600, 32, 28, 340),
		Rect2(1600, 570, 28, 420),
		Rect2(1600, 1140, 28, 450),
		Rect2(1600, 1740, 28, 340),
		Rect2(2360, 32, 28, 520),
		Rect2(2360, 760, 28, 560),
		Rect2(2360, 1530, 28, 550),
		Rect2(32, 650, 400, 28),
		Rect2(590, 650, 310, 28),
		Rect2(928, 650, 330, 28),
		Rect2(1410, 650, 950, 28),
		Rect2(32, 1250, 440, 28),
		Rect2(650, 1250, 570, 28),
		Rect2(1380, 1250, 220, 28),
		Rect2(1628, 990, 330, 28),
		Rect2(2070, 990, 290, 28),
		Rect2(2388, 990, 360, 28),
		Rect2(2790, 990, 378, 28),
		Rect2(2388, 1320, 360, 28),
		Rect2(2790, 1320, 378, 28),
		Rect2(760, 350, 78, 64),
		Rect2(1160, 260, 100, 34),
		Rect2(1290, 380, 100, 34),
		Rect2(1840, 230, 150, 44),
		Rect2(1960, 410, 110, 40),
		Rect2(460, 1030, 120, 40),
		Rect2(720, 1050, 130, 40),
		Rect2(1900, 1480, 140, 42),
		Rect2(2110, 1720, 120, 40),
		Rect2(2600, 500, 100, 32),
		Rect2(2800, 550, 100, 32),
	]:
		_wall(rect, false)
	for rect in [
		Rect2(1040, 652, 90, 24),
		Rect2(1170, 652, 90, 24),
		Rect2(1950, 992, 90, 24),
		Rect2(2070, 992, 90, 24),
	]:
		_wall(rect, true)
	_door(Rect2(470, 650, 120, 28), 0.0)
	_door(Rect2(1260, 650, 150, 28), 18.0)
	_door(Rect2(1958, 990, 112, 28), 0.0)
	for container in [
		[Vector2(330, 340), "weapon_crate", "Rifle Case"],
		[Vector2(570, 460), "duffle", "Canvas Duffle"],
		[Vector2(1080, 220), "filing_cabinet", "Records Cabinet"],
		[Vector2(1420, 440), "toolbox", "Maintenance Toolbox"],
		[Vector2(1810, 800), "duffle", "Canvas Duffle"],
		[Vector2(2180, 500), "weapon_crate", "Rifle Case"],
		[Vector2(1160, 1480), "toolbox", "Maintenance Toolbox"],
		[Vector2(1410, 1800), "filing_cabinet", "Records Cabinet"],
		[Vector2(2580, 1120), "duffle", "Canvas Duffle"],
		[Vector2(2920, 1690), "weapon_crate", "Rifle Case"],
	]:
		_crate(container[0], container[1], container[2])
	_spawn_quest_items()
	var player_spawns := _markers_from("PlayerSpawns")
	var player_spawn: Marker2D = player_spawns[randi() % player_spawns.size()]
	_player(player_spawn.global_position)
	for marker in _markers_from("EvacSpawns"):
		_extract(marker.global_position, marker.name)
	_scav(PackedVector2Array([
		Vector2(2680, 1120),
		Vector2(2765, 1120),
		Vector2(2765, 1400),
		Vector2(2200, 1400),
		Vector2(1820, 1400),
		Vector2(1820, 1800),
		Vector2(2200, 1800),
		Vector2(2200, 1400),
		Vector2(2765, 1400),
	]))
	_pmc(Vector2(1820, 460), PackedVector2Array([
		Vector2(1820, 460), Vector2(2180, 460),
		Vector2(2180, 300), Vector2(1820, 300),
	]))
	stains = Node2D.new()
	stains.set_script(load("res://scripts/stains.gd"))
	stains.z_index = 1
	add_child(stains)
	effects = Node2D.new()
	effects.set_script(load("res://scripts/effects.gd"))
	effects.z_index = 80
	effects.z_as_relative = false
	add_child(effects)
	NoiseBus.noise_emitted.connect(_on_noise)

func _markers_from(parent_name: String) -> Array[Marker2D]:
	var result: Array[Marker2D] = []
	var parent := get_node(parent_name)
	for child in parent.get_children():
		if child is Marker2D:
			result.append(child)
	return result

func _spawn_quest_items() -> void:
	var item_root := get_node("QuestItemSpawns")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for quest_id in GameManager.active_quests():
		if GameManager.has_quest_item(quest_id):
			continue
		var markers := _markers_from_node(item_root.get_node(quest_id))
		if markers.is_empty():
			push_warning("No item spawn markers found for accepted quest: %s" % quest_id)
			continue
		var marker: Marker2D = markers[rng.randi_range(0, markers.size() - 1)]
		var quest: Dictionary = GameManager.get_quest(quest_id)
		var item := Node2D.new()
		item.set_script(load("res://scripts/quest_item.gd"))
		item.setup(quest_id, quest.item_name)
		item.position = marker.global_position
		add_child(item)

func _markers_from_node(parent: Node) -> Array[Marker2D]:
	var result: Array[Marker2D] = []
	for child in parent.get_children():
		if child is Marker2D:
			result.append(child)
	return result

func _wall(rect: Rect2, wood: bool) -> void:
	var body := StaticBody2D.new()
	body.position = rect.position + rect.size * 0.5
	body.collision_layer = 2 if wood else 1
	body.collision_mask = 0
	body.add_to_group("wood" if wood else "concrete")
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.add_child(shape)
	var vis := Polygon2D.new()
	var hx := rect.size.x * 0.5
	var hy := rect.size.y * 0.5
	var corners := PackedVector2Array([
		Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy),
	])
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([
		Vector2(-hx + 6.0, -hy + 8.0), Vector2(hx + 6.0, -hy + 8.0),
		Vector2(hx + 6.0, hy + 8.0), Vector2(-hx + 6.0, hy + 8.0),
	])
	shadow.color = Color(0.02, 0.025, 0.022, 0.38)
	body.add_child(shadow)
	vis.polygon = corners
	vis.uv = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var surface := ShaderMaterial.new()
	surface.shader = load("res://shaders/warehouse_surface.gdshader")
	surface.set_shader_parameter("base_color", Color("8d6840") if wood else Color("71766f"))
	surface.set_shader_parameter("texture_scale", 14.0)
	surface.set_shader_parameter("normal_strength", 1.15)
	surface.set_shader_parameter("grain_amount", 0.12)
	vis.material = surface
	body.add_child(vis)
	var bevel := Polygon2D.new()
	bevel.polygon = PackedVector2Array([
		Vector2(-hx, -hy), Vector2(hx, -hy),
		Vector2(hx, -hy + 4.0), Vector2(-hx, -hy + 4.0),
	])
	bevel.color = Color("a17b4c") if wood else Color("a2a59a")
	body.add_child(bevel)
	var occluder := LightOccluder2D.new()
	var occluder_shape := OccluderPolygon2D.new()
	occluder_shape.polygon = corners
	occluder.occluder = occluder_shape
	body.add_child(occluder)
	add_child(body)
	var p := rect.position
	var s := rect.size
	add_occluder(p, p + Vector2(s.x, 0))
	add_occluder(p + Vector2(s.x, 0), p + s)
	add_occluder(p + s, p + Vector2(0, s.y))
	add_occluder(p + Vector2(0, s.y), p)

func _build_floor() -> void:
	var floor := Polygon2D.new()
	floor.name = "ConcreteFloor"
	floor.z_index = 0
	floor.polygon = PackedVector2Array([
		Vector2(32, 32), Vector2(3168, 32), Vector2(3168, 2080), Vector2(32, 2080),
	])
	floor.uv = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/warehouse_surface.gdshader")
	material.set_shader_parameter("base_color", Color("595c55"))
	material.set_shader_parameter("texture_scale", 220.0)
	material.set_shader_parameter("normal_strength", 0.9)
	material.set_shader_parameter("grain_amount", 0.12)
	floor.material = material
	add_child(floor)

func _build_decals() -> void:
	var decals := Node2D.new()
	decals.name = "FloorDecals"
	decals.set_script(load("res://scripts/world/floor_decals.gd"))
	decals.z_index = 0
	add_child(decals)
	var dust := Node2D.new()
	dust.name = "DustMotes"
	dust.set_script(load("res://scripts/world/dust_motes.gd"))
	dust.z_index = 0
	add_child(dust)

func _create_fluorescent_light(at: Vector2, radius: float) -> void:
	if light_texture == null:
		var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var distance := Vector2(x, y).distance_to(Vector2(63.5, 63.5)) / 63.5
				var alpha := pow(maxf(1.0 - distance, 0.0), 2.2)
				image.set_pixel(x, y, Color(0.82, 0.86, 0.76, alpha))
		light_texture = ImageTexture.create_from_image(image)
	var light := PointLight2D.new()
	light.set_script(load("res://scripts/world/flickering_light.gd"))
	light.position = at
	light.texture = light_texture
	light.texture_scale = radius / 64.0
	light.color = Color("c4c6ad")
	light.energy = 0.3
	light.base_energy = 0.3
	light.shadow_enabled = true
	light.shadow_color = Color(0.03, 0.035, 0.03, 0.7)
	add_child(light)

func _door(rect: Rect2, crack: float) -> void:
	var door := Node2D.new()
	door.set_script(load("res://scripts/door.gd"))
	door.setup(rect.size, crack)
	door.position = rect.position + rect.size * 0.5
	add_child(door)
	door.register(self)

func _crate(at: Vector2, kind: String = "duffle", title: String = "Canvas Duffle") -> void:
	var container := Node2D.new()
	container.set_script(load("res://scripts/world/loot_container.gd"))
	container.setup(kind, title)
	container.position = at
	add_child(container)
	container.register(self)

func _extract(at: Vector2, station_name: String) -> void:
	var zone := Area2D.new()
	zone.set_script(load("res://scripts/extract_zone.gd"))
	zone.setup(station_name)
	zone.position = at
	add_child(zone)
	zone.register(self)

func _player(at: Vector2) -> void:
	var player := CharacterBody2D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.position = at
	add_child(player)

func _scav(points: PackedVector2Array) -> void:
	var scav := CharacterBody2D.new()
	scav.set_script(load("res://scripts/scav.gd"))
	scav.position = points[0]
	add_child(scav)
	scav.waypoints = points

func _pmc(at: Vector2, points: PackedVector2Array) -> void:
	var pmc := CharacterBody2D.new()
	pmc.set_script(load("res://scripts/pmc.gd"))
	pmc.position = at
	add_child(pmc)
	pmc.waypoints = points

func _build_mask() -> void:
	mask_vp = SubViewport.new()
	mask_vp.name = "LightMask"
	mask_vp.size = Vector2i(1280, 720)
	mask_vp.transparent_bg = false
	mask_vp.disable_3d = true
	mask_vp.handle_input_locally = false
	mask_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(mask_vp)
	mask_root = Node2D.new()
	mask_vp.add_child(mask_root)
	var bg := Polygon2D.new()
	bg.polygon = PackedVector2Array([
		Vector2(-6000, -6000), Vector2(9000, -6000), Vector2(9000, 9000), Vector2(-6000, 9000),
	])
	bg.color = Color.BLACK
	bg.z_index = -5
	mask_root.add_child(bg)
	mask_cam = Camera2D.new()
	mask_cam.zoom = Vector2(1.35, 1.35)
	mask_root.add_child(mask_cam)
	mask_cam.make_current()

func _build_overlay() -> void:
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	copy.z_index = 48
	copy.z_as_relative = false
	add_child(copy)
	fog = ColorRect.new()
	fog.color = Color.WHITE
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog.z_index = 50
	fog.z_as_relative = false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fog.gdshader")
	fog.material = mat
	add_child(fog)
	vignette = ColorRect.new()
	vignette.color = Color.WHITE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.z_index = 90
	vignette.z_as_relative = false
	var shade := ShaderMaterial.new()
	shade.shader = load("res://shaders/vignette.gdshader")
	shade.set_shader_parameter("intensity", 0.0)
	vignette.material = shade
	add_child(vignette)
	raid_overlay = CanvasLayer.new()
	raid_overlay.name = "RaidOverlay"
	raid_overlay.set_script(load("res://scripts/ui/raid_overlay.gd"))
	add_child(raid_overlay)
	raid_overlay.setup(self)

func _sync_views() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var cam := player.get_node("Camera2D") as Camera2D
	var center := cam.get_screen_center_position()
	var size := get_viewport_rect().size / cam.zoom * 1.2
	fog.size = size
	fog.global_position = center - size * 0.5
	vignette.size = size
	vignette.global_position = fog.global_position
	mask_cam.position = center
	mask_cam.zoom = cam.zoom
	if not mask_bound:
		var tex := mask_vp.get_texture()
		if tex != null:
			(fog.material as ShaderMaterial).set_shader_parameter("mask_tex", tex)
			mask_bound = true
	var hurt: float = player.pain * 0.75
	if player.health < player.max_health:
		hurt = maxf(hurt, (1.0 - player.health / player.max_health) * 0.5)
	(vignette.material as ShaderMaterial).set_shader_parameter("intensity", hurt)

func _update_mask(delta: float) -> void:
	var i := 0
	while i < flashes.size():
		flashes[i].life -= delta
		if flashes[i].life <= 0.0:
			flashes.remove_at(i)
		else:
			i += 1
	mask_used = 0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and player.alive:
		_push_poly(light_polygon(player.global_position, Vector2.RIGHT, PI, 58.0), Color(0.62, 0.62, 0.58))
		var facing := Vector2.RIGHT.rotated(player.rotation)
		if player.flashlight_enabled:
			_push_poly(light_polygon(player.global_position, facing, deg_to_rad(36.0), 420.0), Color(1.0, 0.96, 0.88))
	for lamp in lamps:
		var radius: float = lamp.radius
		if lamp.get("flicker", false):
			var pulse := absf(sin(Time.get_ticks_msec() * 0.005 + lamp.phase))
			radius *= 0.84 + pulse * 0.16
			if sin(Time.get_ticks_msec() * 0.011 + lamp.phase * 2.0) < -0.995:
				radius *= 0.3
		_push_poly(light_polygon(lamp.pos, Vector2.RIGHT, PI, radius), lamp.get("color", Color("ffbd66")))
	for flash in flashes:
		_push_poly(light_polygon(flash.pos, Vector2.RIGHT, PI, flash.radius), Color(1.0, 0.9, 0.65))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.alive:
			continue
		var beam_range: float = enemy.flashlight_range()
		_push_poly(light_polygon(enemy.global_position, Vector2.RIGHT.rotated(enemy.rotation), deg_to_rad(24.0), beam_range), Color(0.68, 0.7, 0.62))
	for j in range(mask_used, mask_polys.size()):
		mask_polys[j].visible = false

func _push_poly(points: PackedVector2Array, color: Color) -> void:
	if points.size() < 3:
		return
	var poly: Polygon2D
	if mask_used < mask_polys.size():
		poly = mask_polys[mask_used]
	else:
		poly = Polygon2D.new()
		mask_root.add_child(poly)
		mask_polys.append(poly)
	mask_used += 1
	poly.visible = true
	poly.color = color
	poly.polygon = points

func add_occluder(a: Vector2, b: Vector2) -> int:
	occluders.append({"a": a, "b": b, "on": true})
	return occluders.size() - 1

func set_occluder(id: int, enabled: bool) -> void:
	occluders[id].on = enabled

func add_lamp(pos: Vector2, radius: float, color: Color = Color("ffbd66"), flicker: bool = false) -> int:
	lamps.append({
		"pos": pos,
		"radius": radius,
		"base_radius": radius,
		"color": color,
		"flicker": flicker,
		"phase": randf_range(0.0, TAU),
	})
	return lamps.size() - 1

func set_lamp(id: int, pos: Vector2, radius: float) -> void:
	if id < 0 or id >= lamps.size():
		return
	lamps[id].pos = pos
	lamps[id].radius = radius
	lamps[id].base_radius = radius

func player_visibility_factor(player: Node2D) -> float:
	var factor := 1.0
	if player.crouching:
		factor *= 0.55
	if player.flashlight_enabled:
		factor *= 1.35
	if is_position_illuminated(player.global_position):
		factor *= 1.2
	return factor

func is_position_illuminated(position: Vector2) -> bool:
	for lamp in lamps:
		if position.distance_to(lamp.pos) <= lamp.radius:
			return true
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not player.alive or not player.flashlight_enabled:
		return false
	var offset := position - player.global_position
	return offset.length() <= 420.0 \
		and absf(Vector2.RIGHT.rotated(player.rotation).angle_to(offset)) <= deg_to_rad(38.0) \
		and line_clear(player.global_position, position)

func open_loot_container(container: Node) -> void:
	if raid_overlay != null:
		raid_overlay.show_loot(container)

func add_flash(pos: Vector2, radius: float, life: float) -> void:
	flashes.append({"pos": pos, "radius": radius, "life": life})

func add_tracer(a: Vector2, b: Vector2) -> void:
	effects.tracer(a, b)

func add_spark(at: Vector2) -> void:
	effects.spark(at)

func add_impact(at: Vector2) -> void:
	effects.impact(at)

func add_shell(at: Vector2, angle: float) -> void:
	effects.shell(at, angle)

func add_stain(at: Vector2) -> void:
	stains.add(at)

func line_clear(from: Vector2, to: Vector2) -> bool:
	for seg in occluders:
		if not seg.on:
			continue
		if Geometry2D.segment_intersects_segment(from, to, seg.a, seg.b) != null:
			return false
	return true

func light_polygon(origin: Vector2, facing: Vector2, half_angle: float, max_range: float) -> PackedVector2Array:
	var base := facing.angle() if facing.length_squared() > 0.0001 else 0.0
	var rels: Array[float] = [-half_angle, half_angle]
	var steps := 10
	for s in steps:
		rels.append(lerpf(-half_angle, half_angle, float(s) / float(steps - 1)))
	for seg in occluders:
		if not seg.on or not _near(origin, seg.a, seg.b, max_range):
			continue
		for endpoint in [seg.a, seg.b]:
			var rel := wrapf((endpoint - origin).angle() - base, -PI, PI)
			if absf(rel) > half_angle:
				continue
			rels.append(clampf(rel - 0.0007, -half_angle, half_angle))
			rels.append(clampf(rel, -half_angle, half_angle))
			rels.append(clampf(rel + 0.0007, -half_angle, half_angle))
	rels.sort()
	var unique: Array[float] = []
	for rel in rels:
		if unique.is_empty() or absf(rel - unique[unique.size() - 1]) > 0.0002:
			unique.append(rel)
	var poly := PackedVector2Array()
	poly.append(origin)
	for rel in unique:
		poly.append(_cast(origin, Vector2.RIGHT.rotated(base + rel), max_range))
	return poly

func _cast(origin: Vector2, dir: Vector2, max_range: float) -> Vector2:
	var dest := origin + dir * max_range
	var best := dest
	var best_d := max_range
	for seg in occluders:
		if not seg.on or not _near(origin, seg.a, seg.b, max_range):
			continue
		var hit = Geometry2D.segment_intersects_segment(origin, dest, seg.a, seg.b)
		if hit == null:
			continue
		var d := origin.distance_to(hit)
		if d < best_d and d > 0.8:
			best_d = d
			best = hit
	return best

func _near(origin: Vector2, a: Vector2, b: Vector2, max_range: float) -> bool:
	var mid := (a + b) * 0.5
	var reach := a.distance_to(b) * 0.5 + max_range
	return origin.distance_squared_to(mid) <= reach * reach

func _on_noise(origin: Vector2, _radius: float, kind: StringName, source: int) -> void:
	if kind != &"gunshot" and kind != &"door" and kind != &"extract" \
		and kind != &"loot" and kind != &"step" and kind != &"grenade":
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and source == player.get_instance_id():
		return
	effects.ripple(origin)

func player_down() -> void:
	if ending:
		return
	ending = true
	GameManager.fail_raid()
	await get_tree().create_timer(1.25).timeout
	if is_inside_tree():
		var error := get_tree().change_scene_to_file("res://scenes/start_screen.tscn")
		if error != OK:
			push_error("Could not return to start screen after death: %s" % error_string(error))

func extracted(_zone: Node = null) -> void:
	if ending:
		return
	ending = true
	GameManager.complete_raid()
	await get_tree().create_timer(1.6).timeout
	if is_inside_tree():
		var error := get_tree().change_scene_to_file("res://scenes/start_screen.tscn")
		if error != OK:
			push_error("Could not return to start screen after extraction: %s" % error_string(error))

func _debug_shot(path: String) -> void:
	await get_tree().create_timer(0.8).timeout
	var image := get_viewport().get_texture().get_image()
	image.save_png(path)
	get_tree().quit()

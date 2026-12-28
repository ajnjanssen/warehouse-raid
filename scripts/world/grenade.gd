extends Node2D

var target := Vector2.ZERO
var fuse := 1.7
var speed := 310.0
var exploded := false

func setup(destination: Vector2) -> void:
	target = destination

func _process(delta: float) -> void:
	if exploded:
		return
	var offset := target - global_position
	if offset.length() > 8.0:
		global_position += offset.normalized() * minf(speed * delta, offset.length())
	fuse -= delta
	queue_redraw()
	if fuse <= 0.0:
		_explode()

func _explode() -> void:
	exploded = true
	var circle := CircleShape2D.new()
	circle.radius = 118.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = 4
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var space := get_world_2d().direct_space_state
	for hit in space.intersect_shape(query, 16):
		var collider: Object = hit.collider
		if collider is Node and collider.has_method("receive_hit"):
			var distance := global_position.distance_to((collider as Node2D).global_position)
			(collider as Node).receive_hit(72.0 * (1.0 - distance / circle.radius), false, global_position)
	var raid := get_tree().get_first_node_in_group("raid")
	if raid != null:
		raid.add_flash(global_position, 190.0, 0.16)
	NoiseBus.emit_noise(global_position, 1050.0, &"grenade", get_instance_id())
	NoiseBus.play_at(Sfx.rifle(), global_position, 0.0)
	queue_free()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, Color("66563b"))
	draw_circle(Vector2.ZERO, 3.0, Color("b18b4e"))

const Sfx = preload("res://scripts/sfx.gd")

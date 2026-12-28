extends "res://scripts/scav.gd"

func _configure() -> void:
	scavenger = false
	can_flank = true
	can_throw_grenade = true
	reaction_seconds = 1.0
	sight_range = 560.0
	turn_speed = 3.7
	base_accuracy = 0.075
	shot_interval = 0.72
	shot_damage = 18.0
	super._configure()

extends Node

signal noise_emitted(origin: Vector2, radius: float, kind: StringName, source: int)

func emit_noise(origin: Vector2, radius: float, kind: StringName, source: int) -> void:
	noise_emitted.emit(origin, radius, kind, source)

func play_at(stream: AudioStream, at: Vector2, volume_db: float = -8.0) -> void:
	var host := get_tree().current_scene
	if host == null or stream == null:
		return
	var voice := AudioStreamPlayer2D.new()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.max_distance = 1400.0
	voice.attenuation = 1.05
	host.add_child(voice)
	voice.global_position = at
	voice.finished.connect(voice.queue_free)
	voice.play()

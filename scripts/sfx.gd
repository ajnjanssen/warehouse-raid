extends RefCounted

static var _cache: Dictionary = {}

static func rifle() -> AudioStream:
	return _once("rifle", _gun(980.0, 0.08, 0.5))

static func shotgun() -> AudioStream:
	return _once("shotgun", _gun(160.0, 0.16, 0.72))

static func step() -> AudioStream:
	return _once("step", _noise(0.03, 0.22, 46.0))

static func door() -> AudioStream:
	return _once("door", _noise(0.1, 0.4, 14.0))

static func empty() -> AudioStream:
	return _once("empty", _tone(1600.0, 0.025, 0.18, 40.0))

static func reload() -> AudioStream:
	return _once("reload", _clicks())

static func beep() -> AudioStream:
	return _once("beep", _tone(720.0, 0.07, 0.2, 12.0))

static func lid() -> AudioStream:
	return _once("lid", _noise(0.07, 0.28, 16.0))

static func _once(key: String, stream: AudioStream) -> AudioStream:
	if not _cache.has(key):
		_cache[key] = stream
	return _cache[key]

static func _wav(samples: PackedFloat32Array, rate: int = 22050) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var s := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = s & 255
		bytes[i * 2 + 1] = (s >> 8) & 255
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav

static func _tone(freq: float, duration: float, volume: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / float(rate)
		samples[i] = sin(TAU * freq * t) * exp(-decay * t) * volume
	return _wav(samples)

static func _noise(duration: float, volume: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / float(rate)
		samples[i] = randf_range(-1.0, 1.0) * exp(-decay * t) * volume
	return _wav(samples)

static func _gun(freq: float, duration: float, volume: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / float(rate)
		var env := exp(-30.0 * t)
		var n := randf_range(-1.0, 1.0)
		samples[i] = (n * 0.78 + sin(TAU * freq * t) * 0.22) * env * volume
	return _wav(samples)

static func _clicks() -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 0.18)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / float(rate)
		var second := exp(-70.0 * maxf(t - 0.09, 0.0)) if t > 0.09 else 0.0
		samples[i] = randf_range(-1.0, 1.0) * (exp(-70.0 * t) + second) * 0.35
	return _wav(samples)

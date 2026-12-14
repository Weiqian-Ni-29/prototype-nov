class_name JourneySound
extends Node
## Original synthesized cues; no downloaded samples or runtime network dependency.
const DAY_CHIME = preload("res://assets/audio/dawn-bronze-bell.wav")
var player: AudioStreamPlayer
var cache: Dictionary = {}
var volume = 0.65
var voices: Array[AudioStreamPlayer] = []
var voice_index = 0

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.volume_db = -18
	add_child(player)
	voices.append(player)
	for i in range(3):
		var voice = AudioStreamPlayer.new()
		voice.volume_db = -18
		add_child(voice)
		voices.append(voice)
	var settings = ConfigFile.new()
	if settings.load("user://settings.cfg") == OK:
		volume = clampf(float(settings.get_value("audio", "volume", 0.65)), 0.0, 1.0)
	set_volume(volume, false)

func set_volume(value: float, persist: bool = true) -> void:
	volume = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, volume)))
	if persist:
		var settings = ConfigFile.new()
		settings.load("user://settings.cfg")
		settings.set_value("audio", "volume", volume)
		settings.save("user://settings.cfg")

func play(kind: String = "click") -> void:
	if player == null or volume <= 0:
		return
	if not cache.has(kind):
		cache[kind] = DAY_CHIME if kind == "day" else _synthesize(kind)
	var voice = voices[voice_index%voices.size()]
	voice_index += 1
	voice.stop()
	voice.stream = cache[kind]
	voice.play()

func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null
	cache.clear()

func _synthesize(kind: String) -> AudioStreamWAV:
	var impact := kind.begins_with("chess_")
	var pack := kind.begins_with("pack_")
	var frequencies = [523.25, 659.25, 783.99] if kind == "victory" else [440.0]
	var sample_rate = 22050
	var duration = 0.13 if impact else 0.11 if kind == "click" else 0.25
	if pack:
		duration = 0.64 if kind in ["pack_burst", "pack_finale"] else 0.47 if kind == "pack_charge" else 0.17
	var pitch := 730.0 if kind == "chess_block" else 340.0 if kind == "chess_shot" else 105.0
	var noise := RandomNumberGenerator.new()
	noise.seed = 721
	var count = int(sample_rate * duration)
	var pcm = PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t = float(i) / sample_rate
		var envelope = sin(PI * t / duration) * exp(-t * 8.0)
		var value = 0.0
		if kind == "deal_paper":
			var scrape := noise.randf_range(-1.0,1.0)*0.31*exp(-t*18)
			value = scrape + sin(TAU*1360.0*t)*0.25*exp(-t*59)
			envelope = minf(1.0,t*1500)
		elif kind == "deal_land":
			value = sin(TAU*218.0*t)*0.46*exp(-t*34) + noise.randf_range(-0.11,0.11)*exp(-t*64)
			envelope = minf(1.0,t*900)
		elif pack:
			value = _pack_sample(kind, t, duration, noise)
			envelope = minf(1.0, t * 850.0)
		elif impact:
			var tone := sin(TAU * pitch * t * (1.0 - t * 1.8)) * exp(-t * 39.0)
			var snap := noise.randf_range(-1.0, 1.0) * exp(-t * 125.0)
			value = tone * 0.68 + snap * 0.30
			envelope = minf(1.0, t * 1200.0)
		else:
			for f in frequencies:
				value += sin(TAU * f * t) / frequencies.size()
		pcm.encode_s16(i * 2, int(clampf(value * envelope, -1.0, 1.0) * 18000))
	var wave = AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = sample_rate
	wave.data = pcm
	return wave

func _pack_sample(kind: String, t: float, duration: float, noise: RandomNumberGenerator) -> float:
	if kind == "pack_charge":
		return sin(TAU * (107.0 + t * 215.0) * t) * (t / duration) * 0.37
	if kind == "pack_flip":
		return (sin(TAU * 580.0 * t) + sin(TAU * 988.0 * t) * 0.36) * exp(-t * 19.0) * 0.32
	var bass := sin(TAU * (82.0 - t * 63.0) * t) * exp(-t * 11.0) * 0.57
	var crack := noise.randf_range(-1.0, 1.0) * exp(-t * 51.0) * 0.37
	var spark := sin(TAU * 1531.0 * t) * exp(-t * 14.0) * 0.14
	if kind == "pack_finale":
		spark += (sin(TAU * 523.25 * t) + sin(TAU * 659.25 * t) + sin(TAU * 783.99 * t)) * exp(-t * 6.0) * 0.14
	return bass + crack + spark

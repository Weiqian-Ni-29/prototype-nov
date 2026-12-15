extends Node2D
## Scene-local sounds are attenuated at the camera, so panning changes the mix.
const BELLS := [Vector2(1259, 95), Vector2(119, 536), Vector2(1228, 336), Vector2(1338, 301)]
const VENTS := [Vector2(825, 345), Vector2(469, 246), Vector2(531, 543), Vector2(120, 276)]
const SPARK := Color("ffcc67")
var chapter: int
var diorama := false
var quiet: bool
var time := 0.0
var steam := 0.0
var ringing := 0.0
var next_steam := 2.3
var next_bell := 6.0
var voices := {}
var wind: AudioStreamPlayer
var loop: AudioStreamPlayer2D
var sounds: Array[Node]

func setup(index: int, reduced: bool) -> void:
	chapter = index
	quiet = reduced
	for cue in ["bell", "steam", "step", "tick", "latch"]:
		var source := AudioStreamPlayer2D.new()
		source.stream = load("res://assets/audio/atlas_%s.wav" % cue)
		source.max_distance = 1950
		source.attenuation = 1.5
		add_child(source)
		voices[cue] = source
	wind = AudioStreamPlayer.new()
	wind.stream = load("res://assets/audio/atlas_wind.wav")
	wind.volume_db = -25 if index != 3 else -19
	add_child(wind)
	wind.play()
	if chapter < 3:
		loop = AudioStreamPlayer2D.new()
		loop.stream = load("res://assets/audio/atlas_%s.wav" % ["water", "water", "forge"][chapter])
		loop.position = [Vector2(1200,760), Vector2(950,320), Vector2(720,710)][chapter]
		loop.max_distance = 2450
		loop.volume_db = -13
		add_child(loop)
		loop.play()
	if chapter == 1:
		var rain := AudioStreamPlayer.new()
		rain.stream = load("res://assets/audio/atlas_rain.wav")
		rain.volume_db = -22
		add_child(rain)
		rain.play()
	# The diorama will also attach its non-audio effects to this canvas.
	sounds = get_children()
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()

func set_reduced(enabled: bool) -> void:
	quiet = enabled
	_sync_visibility()

func _sync_visibility() -> void:
	var showing := is_visible_in_tree()
	set_process(showing and not quiet)
	for player in sounds:
		player.stream_paused = not showing

func _exit_tree() -> void:
	for player in sounds:
		player.stop()
		player.stream = null

func cue(kind: String, at: Vector2, db: float, pitch: float = 1.0) -> void:
	var voice: AudioStreamPlayer2D = voices[kind]
	voice.position = at
	voice.pitch_scale = pitch
	voice.volume_db = db
	voice.play()

func vent_point() -> Vector2:
	return VENTS[chapter]

func bell_point() -> Vector2:
	return BELLS[chapter]

func release_steam() -> void:
	steam = 1.65
	next_steam = 5.6 + chapter * 0.4
	cue("steam", vent_point(), -13.0, 1.0 + chapter * 0.045)

func chime() -> void:
	ringing = 3.5
	next_bell = 18.0 - chapter * 2.5
	cue("bell", bell_point(), -9.0, [1.1, 1.3, 0.85, 1.0][chapter])

func tap(where: Vector2) -> void:
	if where.distance_to(vent_point()) < 65.0:
		release_steam()
	elif where.distance_to(bell_point()) < 85.0:
		chime()

func _process(delta: float) -> void:
	var last := time
	time += delta
	steam = maxf(0, steam - delta)
	ringing = maxf(0, ringing - delta)
	next_bell -= delta
	next_steam -= delta
	if next_steam <= 0:
		release_steam()
	if next_bell <= 0:
		chime()
	if chapter == 3 and int(last) != int(time):
		cue("tick", bell_point(), -15, 1.0 if int(time) % 2 == 0 else 0.84)
	queue_redraw()

func _glow(at: Vector2, radius: float, color: Color) -> void:
	for i in range(8, 0, -1):
		draw_circle(at, radius * i / 8.0, Color(color, 0.08), true, -1, true)

func _draw() -> void:
	match chapter:
		0:
			_tide()
			if not diorama:
				_wheel(Vector2(1002, 238), 53, time * 0.29)
		1:
			_rain()
			if not diorama:
				_wheel(Vector2(771, 670), 21, time * -0.7)
		2:
			_furnace()
			if not diorama:
				_wheel(Vector2(1228, 345), 41, -time * 0.33)
		3:
			_orrery()
	var light := bell_point()
	_glow(light, 40 + 12 * sin(time * 2), SPARK)
	if ringing > 0.0:
		for i in 3:
			var radius := fposmod((3.5 - ringing) * 70 - i * 24, 128)
			draw_arc(light, radius, 0, TAU, 72, Color("ffe394", (1.0 - radius/128) * ringing * 0.18), 2, true)
	var vent := vent_point()
	if not diorama:
		_wheel(vent, 17, -minf(1.0, steam) * TAU)
	for i in 28:
		var phase := fposmod(time * 0.55 + i * 0.087, 1.0)
		var up := Vector2(phase * 54 + sin(phase * 7 + i) * phase * 19, -phase * (78 + i % 4 * 15))
		var opacity := (1.0 - phase) * (0.12 + 0.27 * minf(1, steam))
		draw_circle(vent + up, (4 + phase * 19) * (1 + steam * 0.36), Color("f2ecda", opacity), true, -1, true)

func _tide() -> void:
	for i in 42:
		var p := fposmod(time * 0.45 + i * 0.157, 1.0)
		var at := Vector2(622 + 83 * sin(i * 99.0), 864 + 33 * cos(i * 87.0))
		if i % 2 == 0:
			at += Vector2(625, -103)
		if i % 5 == 1:
			at = Vector2(1240 + sin(i * 34.0) * 84, 535 + cos(i * 86.0) * 31)
		draw_set_transform(at + Vector2(p * 33, 0), 0, Vector2(1,0.18))
		draw_arc(Vector2.ZERO, 3 + 24*p, 0, TAU, 30, Color("fff5ba", sin(PI * p)*0.73), 2.2, true)
	draw_set_transform(Vector2.ZERO)
	var beam := Vector2.from_angle(PI + 0.17 + sin(time * 0.65) * 0.24)
	var beacon: Vector2 = BELLS[0]
	# Feather the sides and the distant end into the harbour haze.
	for i in 7:
		var edge := .028 + i*.014
		var far := beam * (870 + i*57)
		draw_polygon(PackedVector2Array([beacon,beacon+far.rotated(edge),beacon+far.rotated(-edge)]),
			PackedColorArray([Color("ffe5a608"),Color("ffe5a600"),Color("ffe5a600")]))

func _rain() -> void:
	if diorama:
		return
	for i in 93:
		var p := fposmod(time * 1.3 + i * 0.31, 1.0)
		var x := 955 + 32 * sin(i * 15.3)
		var start := Vector2(x, 196 + 222 * p)
		if i % 2 == 0:
			start = Vector2(401 + 48 * sin(i * 14.4) + p * 38, 750 + 186 * p)
		draw_line(start, start + Vector2(3, 21), Color("ffffff", 0.4 * sin(p * PI)), 2.2, true)
	for i in 295:
		var p := Vector2(fposmod(i*193.24 - 207*time, 1672), fposmod(i*71.41 + time * (668 + i%5*41), 941))
		draw_line(p, p + Vector2(-4, 16), Color("dcfaff55"), 1.35, true)
	var t := 0.5 - 0.5*cos(time * 0.22)
	var cable := Vector2(1060,784)
	var end := Vector2(1387,650)
	draw_line(cable, end, Color("372a23"), 1.6, true)
	draw_set_transform(cable.lerp(end,t), sin(time * 2.0)*0.04)
	draw_circle(Vector2.ZERO, 4, Color("402e23"), true, -1, true)
	draw_line(Vector2.ZERO, Vector2(0,19), Color("372a23"), 3, true)
	draw_circle(Vector2(0,26), 17, Color("412820"), true, -1, true)
	draw_circle(Vector2(0,26), 15, Color("b46532"), true, -1, true)
	draw_rect(Rect2(-18,19,36,16), Color("134248"))
	for pane in 4:
		draw_rect(Rect2(-15 + pane*8,21,6,10), SPARK)
	draw_line(Vector2(-18,19),Vector2(18,19), Color("ffdc86"), 2)
	draw_set_transform(Vector2.ZERO)

func _furnace() -> void:
	for i in (0 if diorama else 74):
		var p := fposmod(time * 0.34 + i * 0.087, 1.0)
		var origin := Vector2(709 + 189 * sin(i * 65.0), 722)
		if i % 3 == 0:
			origin = Vector2(1594, 516) + Vector2(20 * cos(i * 52.0), 0)
		var flame := Vector2(p * 35 + 12 * sin(time * 3 + i), -p * (126 + i%7*13))
		draw_circle(origin + flame, 3.1 - p, Color("ffdd77", 1-p), true, -1, true)
	_glow(Vector2(1593,506), 54 + sin(time*9)*6, Color("ff7336"))
	_glow(Vector2(711,690), 66 + sin(time*6)*9, Color("ff7633"))
	if diorama:
		return
	for tray in [Vector2(1017, 273), Vector2(1450, 270)]:
		draw_set_transform(tray, 0, Vector2(1,0.49))
		draw_arc(Vector2.ZERO, 105, 0.18, PI-0.18, 64, Color("fff8ab", 0.3+0.22*sin(time*2)), 3, true)
	draw_set_transform(Vector2.ZERO)

func _orrery() -> void:
	var core := bell_point()
	_glow(core, 90 + sin(time)*19, Color("fff4a5"))
	for i in 3:
		var radius := 90 + 36*i
		var angle := time*(0.32 - i*0.06) * (1 if i % 2 else -1)
		draw_arc(core, radius, angle, angle+PI*1.46, 90, Color("fff5bcaa"), 1.5, true)
		draw_circle(core + Vector2.from_angle(angle)*radius, 6, SPARK, true, -1, true)
	for i in (0 if diorama else 95):
		var at := Vector2(fposmod(i*129.69+time*9, 1672), fposmod(i*173.71 - time*(7+i%9), 941))
		draw_circle(at, 1.9 + sin(time*2+i*27), Color("fff9caaa"), true, -1, true)
	if diorama:
		return
	for i in 2:
		var tip := core + Vector2.from_angle((floorf(time) if i == 0 else time / 12)*TAU/60 - PI/2) * (77 - i*33)
		draw_line(core, tip, Color("61351d"), 4, true)
		draw_line(core, tip, SPARK, 1.5, true)

func _wheel(center: Vector2, radius: float, angle: float) -> void:
	draw_arc(center, radius, 0, TAU, 44, Color("4f291f"), 6, true)
	draw_arc(center, radius, 0, TAU, 44, Color("d3934f"), 2, true)
	for i in 6:
		var end := center + Vector2.from_angle(angle + TAU * i / 6) * radius
		draw_line(center, end, Color("5c331e"), 5, true)
		draw_line(center, end, Color("da9a58"), 1.8, true)
	draw_circle(center, 5, Color("ffc563"))

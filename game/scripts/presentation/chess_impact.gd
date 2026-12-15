extends Control
## One strike at the actor's position. The board owns the clock so damage,
## counterattack, the 3D pose and the final seal never drift apart.
const Letters = preload("res://scripts/presentation/lettering.gd")
const Particles = preload("res://scripts/presentation/chess_particles.gd")
const GOLD := Color("e3b773")
const CREAM := Color("fff0c4")
const ICE := Color("99cfe5")
const JADE := Color("a3d5bf")
const EMBER := Color("e49267")
const INK := Color("071521")
const LAST_BEAT := 1.38
const QUICK_BEAT := 0.46
const SHED_AT := 0.085
const MODES := ["melee", "ranged", "spell", "block", "minor", "victory", "defeat"]

var mode := "melee"
var ending := ""
var quiet := false
var secondary := false
var actor_name := ""
var age := -1.0
var point := Vector2.ZERO
var direction := Vector2.UP
var _preview_tween: Tween
var _bursts: Array[Particles] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func setup(kind: String, finish: String, reduced: bool, unit_name: String = "") -> void:
	_clear_bursts()
	mode = kind
	ending = finish
	quiet = reduced
	secondary = false
	actor_name = unit_name
	age = -1.0
	show()
	queue_redraw()

func seek(seconds: float, focus: Vector2, heading: Vector2 = Vector2.UP) -> void:
	var previous := age
	age = seconds
	point = focus
	direction = Vector2.UP if heading.is_zero_approx() else heading.normalized()
	if not quiet and age >= 0.0:
		if previous < 0.0 and age < Particles.HIT_TIME and mode != "fatigue":
			_emit(mode, _tint())
		if previous < SHED_AT and age >= SHED_AT and age < lifetime() and not ending.is_empty():
			_emit(ending, EMBER if ending == "defeat" else GOLD)
		for burst in _bursts:
			burst.position = point
			burst.scale = Vector2.ONE * _factor() * _strength()
	if age >= lifetime() or age < 0.0:
		_clear_bursts()
	queue_redraw()

func _emit(kind: String, tint: Color) -> void:
	var burst := Particles.new()
	burst.burst(kind, tint, direction, secondary and not is_finale())
	add_child(burst)
	_bursts.append(burst)

func _clear_bursts() -> void:
	for burst in _bursts:
		burst.hide()
		burst.queue_free()
	_bursts.clear()

func _factor() -> float:
	return clampf(minf(size.x / 1160.0, size.y / 690.0), 0.42, 1.2)

func _strength() -> float:
	return 0.65 if secondary and not is_finale() else 1.0

func _tint() -> Color:
	return ICE if mode in ["block", "ranged"] else JADE if mode == "spell" else GOLD

# A scene or gallery can replay a single cue without creating a battle or save.
func preview(kind: String, reduced := false) -> void:
	if _preview_tween:
		_preview_tween.kill()
	var fall := kind if kind in ["minor", "victory", "defeat"] else ""
	setup("melee" if not fall.is_empty() else kind, fall, reduced, "守灯人" if kind == "victory" else "邮差")
	var length := lifetime()
	_preview_tween = create_tween()
	_preview_tween.tween_method(func(t: float):
		seek(t, size * Vector2(0.5, 0.36 if is_finale() else 0.5)), 0.0, length, length)
	_preview_tween.tween_callback(hide)

func is_finale() -> bool:
	return ending == "victory" or ending == "defeat"

func lifetime() -> float:
	if is_finale():
		return QUICK_BEAT if quiet else LAST_BEAT
	return 0.24 if quiet else 0.51

func _draw() -> void:
	if age < 0.0 or age >= lifetime():
		return
	var scale_factor := _factor()
	var reduced_age := 0.10 if quiet else age
	var tint := _tint()
	if is_finale():
		var curtain := 0.38 if quiet else 0.58 * smoothstep(0.02, 0.31, age) * (1.0 - smoothstep(1.04, LAST_BEAT, age))
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, curtain))
	draw_set_transform(point, 0, Vector2.ONE * scale_factor * _strength())
	var t := clampf(reduced_age / 0.37, 0.0, 1.0)
	var spread := 1.0 - pow(1.0 - t, 3)
	var fade := 1.0 - smoothstep(0.02, 1.0, t)
	# Subpixel ribbon widths collapse to a line on the last faded frame.
	if fade > 0.003:
		if quiet:
			draw_arc(Vector2.ZERO, 36.0, 0, TAU, 40, Color(tint,0.75), 2, true)
		else:
			for i in range(6, 0, -1):
				draw_circle(Vector2.ZERO, i * (4.0 + 5.0*spread), Color(tint, 0.10*fade))
			match mode:
				"spell": _sigil(spread, fade)
				"block": _guard(spread, fade)
				"ranged": _pierce(spread, fade)
				"fatigue": draw_arc(Vector2.ZERO, 25.0 + 19.0 * spread, 0, TAU, 36, Color(EMBER, fade), 2, true)
				_: _slash(spread, fade)
	if not quiet and not ending.is_empty():
		_broken_ring(EMBER if ending == "defeat" else GOLD)
	draw_set_transform(Vector2.ZERO)
	if is_finale() and (quiet or age > 0.25):
		_seal(scale_factor)

func _slash(spread: float, fade: float) -> void:
	# A tapered brush stroke. Draw each facet separately to avoid winding
	# problems along the narrowing tip.
	var along := direction.rotated(0.68)
	var side := along.orthogonal()
	var length := 49.0 + 83.0 * spread
	for band in 3:
		var color: Color = [INK, GOLD, CREAM][band]
		var width: float = [13.0, 8.0, 3.0][band] * fade
		var a := -along * length + side * 28
		var b := a
		for i in range(1, 19):
			var u := float(i) / 18.0
			var x := u*2.0 - 1.0
			var tip := along * x * length + side * x*x*28.0
			var offset := side * sin(PI*u) * width
			# Both ends have one shared vertex. Never submit duplicate
			# corners to the canvas triangulator.
			if i == 1:
				draw_colored_polygon(PackedVector2Array([a,tip+offset,tip-offset]), Color(color,fade))
			elif i == 18:
				draw_colored_polygon(PackedVector2Array([a,tip,b]), Color(color,fade))
			else:
				draw_colored_polygon(PackedVector2Array([a,tip+offset,tip-offset,b]), Color(color,fade))
			a = tip + offset
			b = tip - offset
	draw_line(-along*54 + side*24, along*44 + side*12, Color(CREAM,fade*0.8), 1.8, true)

func _sigil(spread: float, fade: float) -> void:
	var radius := 18.0 + 51.0 * spread
	draw_circle(Vector2.ZERO, radius, Color(INK, 0.3*fade))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(JADE, fade), 2.0, true)
	draw_arc(Vector2.ZERO, radius*0.79, 0, TAU, 48, Color(CREAM, 0.65*fade), 1.0, true)
	for i in 6:
		var angle := TAU*i/6.0 + spread*0.68
		var axis := Vector2.from_angle(angle)
		var p := axis*radius
		draw_arc(Vector2.ZERO, radius+6, angle+0.10, angle+0.94, 9, Color(JADE,fade), 2.2, true)
		draw_line(p*0.8, p.rotated(TAU/3.0)*0.8, Color(CREAM,0.8*fade), 1.6, true)
		_shard(p, axis, 4, 10, Color(CREAM,fade))

func _guard(spread: float, fade: float) -> void:
	var r := 23.0 + 22.0 * spread
	var shield := PackedVector2Array([Vector2(0,-1),Vector2(0.82,-0.68),Vector2(0.67,0.38),
		Vector2(0,1),Vector2(-0.67,0.38),Vector2(-0.82,-0.68),Vector2(0,-1)])
	for i in shield.size():
		shield[i] *= r
	draw_colored_polygon(shield.slice(0,shield.size()-1), Color(INK,0.74*fade))
	draw_polyline(shield, Color(ICE,fade), 3, true)
	_shard(Vector2.ZERO, Vector2.UP, 8, 22, Color(CREAM,fade))

func _pierce(spread: float, fade: float) -> void:
	var r := 16.0 + 28.0 * spread
	for i in 3:
		draw_arc(direction*18*i, r-i*5, direction.angle()-1.35, direction.angle()+1.35, 25,
			Color(ICE, (1.0-i*0.24)*fade), 3, true)
	_shard(direction*12, direction, 5.0*fade, 96.0, Color(CREAM,fade))

func _shard(at: Vector2, axis: Vector2, width: float, length: float, dye: Color) -> void:
	var side := axis.orthogonal() * width
	var tip := axis * length
	draw_colored_polygon(PackedVector2Array([at-tip,at+side,at+tip,at-side]), dye)

func _broken_ring(tint: Color) -> void:
	var t := smoothstep(0.035, 0.95 if is_finale() else 0.51, age)
	if t <= 0.0 or t >= 1.0:
		return
	var alpha := sin(PI * pow(t, 0.55))
	for i in 7:
		var start := TAU*i/7.0 + 0.12*t
		draw_arc(Vector2.ZERO, 42.0 + t*(72 + i%3*9), start, start + 0.76, 14, Color(tint,alpha), 2, true)

func _seal(factor: float) -> void:
	var won := ending == "victory"
	var tone := GOLD if won else EMBER
	var alpha := 1.0 if quiet else smoothstep(0.25, 0.46, age) * (1.0-smoothstep(1.05, LAST_BEAT, age))
	var center := size * Vector2(0.5, 0.57 if point.y < size.y*0.40 else 0.22)
	draw_set_transform(center, 0, Vector2.ONE * factor)
	for i in range(10,0,-1):
		draw_circle(Vector2.ZERO, 10.0 + i*12.0, Color(INK, 0.16*alpha))
	for side: int in [-1,1]:
		var start := PI*0.5*side - 1.30
		draw_arc(Vector2.ZERO, 90.0, start, start+2.60, 44, Color(tone,alpha*0.62), 1.5, true)
		var flank := Vector2.RIGHT*side
		draw_line(flank*80, flank*172, Color(tone,alpha*0.6), 1.5, true)
		_shard(flank*104, flank, 4.5, 10, Color(tone,alpha))
	var title := "破阵" if won else "灯落"
	draw_string(Letters.BRUSH, Vector2(-120,15), title,HORIZONTAL_ALIGNMENT_CENTER,240,66,Color(tone,alpha))
	var caption := ("敌将" if won else "我方主将") + " · " + actor_name
	draw_string(Letters.WRITING, Vector2(-160,49), caption,HORIZONTAL_ALIGNMENT_CENTER,320,19,Color(CREAM,alpha))

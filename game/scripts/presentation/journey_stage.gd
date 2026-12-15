extends Control
## One clock drives the portrait, scene details and choice highlights. No
## gameplay timers or rolls run while the player is considering an action.
const Journey = preload("res://scripts/domain/journey.gd")
const Traveler = preload("res://scripts/domain/traveler.gd")
const Portrait = preload("res://scripts/presentation/journey_portrait.gdshader")
const Door = preload("res://scripts/presentation/journey_door.gd")
const Choice = preload("res://scripts/presentation/journey_choice.gd")
const Diorama = preload("res://scripts/presentation/atlas_diorama.gd")
const Trail = preload("res://scripts/presentation/atlas_trail.gd")
const SKY = [Color("ffbd79"), Color("8bfff1"), Color("ff8557"), Color("acbaff")]
const LAMPS := {"courier": Vector2(0.846, 0.609), "xiaoman": Vector2(0.65, 0.725)}

var chapter: int
var time := 0.0
var reduced := false
var selected := -1
var emphasis := Vector3.ZERO
var look := Vector2.ZERO
var background := Node2D.new()
var city := Diorama.new()
var lantern := 0.0
var landmark: Vector2
var zoom: float
var actor: String
var avatar := TextureRect.new()
var lighting := ShaderMaterial.new()
var air := Node2D.new()
var halo := GradientTexture2D.new()
var house: Door
var ribbons: Array[Choice] = []
var stamp: Label
var stamp_time := -1.0

func setup(game: Node, weather: Node2D, passage: Dictionary, district: int, focus: Vector2, magnification: float, local_step: int, branch: int, width: int) -> void:
	name = "JourneyStage"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	chapter = district
	# Place a live diorama under the weather and foreground. No route HUD,
	# save operations or extra simulated expedition are needed for the shot.
	city.name = "StationCity"
	add_child(city)
	city.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)
	background.add_child(weather)
	weather.diorama = true
	weather.setup(chapter,game.reduce_chess_movement)
	var route := Trail.new()
	route.visible = false
	background.add_child(route)
	route.setup(chapter,local_step,branch,weather,true,width)
	city.setup(chapter,route,weather,game.reduce_chess_movement)
	city.walker.hide()
	city.landing_light.hide()
	city.courier.pause()
	city.dress(city.walker, Traveler.normalize(game.run.data.get("traveler", {})).coat)
	landmark = focus
	zoom = magnification
	actor = passage.portrait if not passage.portrait.is_empty() else "courier"
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0, 0.27, 0.65, 1])
	gradient.colors = PackedColorArray([Color.WHITE, Color("ffffff94"), Color("ffffff26"), Color("ffffff00")])
	halo.gradient = gradient
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1, 0.5)
	halo.width = 160
	halo.height = 160
	if Journey.node_id(game.run.data) == "woods":
		house = Door.new()
		house.name = "ErasedNumber"
		house.halo = halo
		background.add_child(house)
	avatar.name = "JourneyPortrait"
	avatar.texture = game._story_portrait(actor)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if actor == "courier" else TEXTURE_FILTER_NEAREST
	lighting.shader = Portrait
	lighting.set_shader_parameter("sky", SKY[chapter])
	if actor == "courier":
		lighting.set_shader_parameter("coat", Traveler.normalize(game.run.data.get("traveler", {})).coat)
	if LAMPS.has(actor):
		lighting.set_shader_parameter("lamp", LAMPS[actor])
	avatar.material = lighting
	add_child(avatar)
	add_child(air)
	air.draw.connect(_draw_air)
	visibility_changed.connect(_sync_processing)
	resized.connect(_compose)
	set_reduced(game.reduce_chess_movement)

func set_reduced(enabled: bool) -> void:
	reduced = enabled
	city.reduced = reduced
	city.dust.active(is_visible_in_tree() and not reduced)
	city.sights.quiet = reduced
	if reduced:
		time = 0
		lantern = 0.0
		stamp_time = -1.0
		look = Vector2.ZERO
	_sync_processing()
	_present(1.0)

func _sync_processing() -> void:
	var playing := is_visible_in_tree() and not reduced
	set_process(playing)
	city.set_process(playing)
	for motor in city.mechanisms:
		if playing:
			motor.play()
		else:
			motor.pause()

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var point: Vector2 = background.to_local(event.global_position)
	for i in city.landmarks().size():
		var site: Dictionary = city.landmarks()[i]
		if point.distance_to(site.point / city.units) < 80.0:
			city.activate_landmark(i)
			return
	if avatar.get_rect().has_point(event.position):
		city.weather.cue("tick",point,-13,1.16)
		if not reduced:
			lantern = 1.0
		return
	var toy := city.toy_at(event.position)
	if toy:
		city.nudge(toy)

func set_stamp(label: Label, index: int) -> void:
	if not ribbons.is_empty() and not reduced:
		stamp_time = time
	ribbons.clear()
	stamp = label
	selected = index
	_present(1.0)

func add_choice(ribbon: Choice) -> void:
	var button := ribbon.get_parent() as Button
	var index := ribbons.size()
	ribbons.append(ribbon)
	if not button.disabled:
		button.mouse_entered.connect(_highlight.bind(index))
		button.mouse_exited.connect(_release.bind(index))
		button.focus_entered.connect(_highlight.bind(index))
		button.focus_exited.connect(_release.bind(index))
	ribbon.present(0.0, 0.0, reduced)

func _highlight(index: int) -> void:
	selected = index
	if reduced:
		_present(1.0)

func _release(index: int) -> void:
	if selected != index:
		return
	for i in ribbons.size():
		var button := ribbons[i].get_parent() as Button
		if not button.disabled and (button.has_focus() or button.is_hovered()):
			_highlight(i)
			return
	_highlight(-1)

func _process(delta: float) -> void:
	time += delta
	lantern = move_toward(lantern,0.0,delta*1.2)
	if size.x <= 0 or size.y <= 0:
		return
	var pointer := (get_local_mouse_position() / size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	look = look.lerp(pointer, 1.0 - exp(-4.0 * delta))
	_present(1.0 - exp(-12.0 * delta))

func _present(blend: float) -> void:
	var target := Vector3.ZERO
	if selected >= 0:
		target[selected] = 1.0
	emphasis = emphasis.lerp(target, blend)
	if emphasis.distance_squared_to(target) < 0.000001:
		emphasis = target
	for i in ribbons.size():
		ribbons[i].present(time, emphasis[i], reduced)
	if stamp:
		var imprint := 1.0 if reduced else smoothstep(0.04, 0.28, time - stamp_time)
		stamp.pivot_offset = stamp.size * 0.5
		stamp.scale = Vector2.ONE * (1.5 - 0.5 * imprint)
		stamp.rotation = -0.20 + 0.10 * imprint
		stamp.modulate.a = imprint
	if house:
		house.update_scene(time, emphasis)
	lighting.set_shader_parameter("attention", emphasis.length())
	lighting.set_shader_parameter("light", _flame())
	_compose()

func _flame() -> float:
	return 0.43 + 0.12 * sin(time * 5.1) + 0.07 * sin(time * 13.7) + 0.22 * emphasis.length() + 0.72 * lantern

func _compose() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var canvas := city.painting.get_size()
	var fit := maxf(size.x / canvas.x, size.y / canvas.y)
	var entry := 0.0 if reduced or (stamp and stamp_time < 0) else 1.0 - smoothstep(0, 0.85, time)
	background.scale = Vector2.ONE * fit * zoom * (1.0 + 0.025 * entry)
	var offset := size * Vector2(0.56, 0.42) - landmark * background.scale - look * 9.0
	if house:
		# Keep the door clear of the courier's sleeve in narrower windows.
		offset.x = size.x * 0.58 - Door.WINDOW.x * background.scale.x - look.x * 9.0
	background.position = offset.clamp((size - canvas * background.scale).min(Vector2.ZERO), Vector2.ZERO)
	var camera_anchor := (size*.5 - background.position) / background.scale
	city.frame(camera_anchor * city.units, background.scale.x / city.units)
	var span := minf(size.y * (0.77 if actor == "courier" else 0.71), size.x * 0.46)
	avatar.size = avatar.texture.get_size() * (span / avatar.texture.get_height())
	avatar.position = Vector2(size.x * 0.235 - avatar.size.x * 0.5, size.y * 0.137)
	avatar.position += look * Vector2(11, 5) + Vector2(-42 * entry, 4 * entry)
	avatar.position.y += 2.0*sin(time*1.9) - 4.0*lantern
	queue_redraw()
	air.queue_redraw()

func _draw() -> void:
	var center := avatar.position + avatar.size * Vector2(0.54, 0.32)
	draw_texture_rect(halo, Rect2(center - avatar.size * 0.65, avatar.size * 1.3), false, Color("142034ac"))
	# The gulls bank past the roof in a staggered formation.
	if chapter == 0 and not reduced:
		for i in 3:
			var t := fmod(time * 0.065 + 0.22 - i * 0.04, 1.0)
			var point := size * Vector2(1.18 - 1.4 * t, 0.24 + 0.063 * sin(t * 7 + i * 1.4))
			var reach := 14.0 - i * 2
			var tip := reach * (0.08 + 0.53 * sin(time * 5.7 + i * 2.6))
			draw_line(point + Vector2(-4, 0), point + Vector2(4, 1), Color("fff1cf"), 2.6, true)
			for wing in [-1, 1]:
				var joint := point + Vector2(wing * reach * 0.55, tip * 0.6 - 4.0)
				var end := point + Vector2(wing * reach, tip)
				draw_polyline(PackedVector2Array([point, joint, end]), Color("422921df"), 3, true)
				draw_colored_polygon(PackedVector2Array([point + Vector2.UP, joint + Vector2.UP * 2,
					end, joint + Vector2.DOWN, point + Vector2.DOWN]), Color("ffedc8"))

func _glint(center: Vector2, delay: float) -> void:
	var t := fmod(time + delay, 5.5)
	if t > 0.65:
		return
	var strength := sin(PI * t / 0.65)
	var point := avatar.position + avatar.size * (center + Vector2((t - 0.325) * 0.05, 0))
	var ray := Vector2(2, -9) * strength
	air.draw_texture_rect(halo, Rect2(point - Vector2(19, 19), Vector2(38, 38)), false, Color("fff1b2", strength * 0.63))
	air.draw_line(point - ray, point + ray, Color("fff4cb", strength), 1.6, true)
	air.draw_line(point - ray.orthogonal(), point + ray.orthogonal(), Color("fff4cb", strength), 1.4, true)

func _draw_air() -> void:
	if LAMPS.has(actor):
		var heart := avatar.position + avatar.size * Vector2(LAMPS[actor])
		var radius := avatar.size.y * (0.15 + 0.10 * _flame())
		air.draw_texture_rect(halo, Rect2(heart - Vector2.ONE * radius, Vector2.ONE * 2 * radius),
			false, Color("ffad36", 0.16 + 0.29 * _flame()))
		if not reduced:
			for i in 13:
				var life := fmod(time * (0.33 + 0.05 * (i % 4)) + i * 0.61, 1.0)
				var drift := sin(i * 12.31 + life * 5) * (0.012 + 0.05 * life) + life * life * 0.095
				var at := heart + avatar.size * Vector2(drift, -0.08 - life * 0.29)
				air.draw_circle(at, 1.0 + i % 3 * 0.55, Color("ffdf8a", sin(PI * life) * 0.87), true, -1, true)
	if reduced:
		return
	if actor == "amo":
		_glint(Vector2(0.51, 0.29), 3.5)
		_glint(Vector2(0.59, 0.30), 3.32)
	elif actor == "courier":
		_glint(Vector2(0.591, 0.483), 2.85)
	# Salt spray, falling leaves, forge embers and stars pass at a nearer depth.
	for i in 26:
		var phase := fmod(time * (0.074 + 0.013 * (i % 5)) + i * 0.379, 1.0)
		var pos := Vector2(fposmod(0.618 * i + 0.18 * phase, 1.0), 0.78 - phase * 0.66) * size
		pos.x += sin(time + i * 7) * 18
		var tint := Color(SKY[chapter].lightened(0.38), sin(phase * PI) * 0.76)
		match chapter:
			1:
				pos.y = size.y * (0.09 + phase * 0.62)
				var axis := Vector2.from_angle(time * 2.5 + 12.1 * i) * 5.0
				air.draw_line(pos - axis, pos + axis, tint, 2.7, true)
			2:
				air.draw_line(pos, pos + Vector2(-3, 8), tint, 1.9, true)
			3:
				var ray := 3.5 + sin(time * 3 + i) * 2.5
				air.draw_line(pos - Vector2.UP * ray, pos + Vector2.UP * ray, tint, 1.6, true)
				air.draw_line(pos - Vector2.LEFT * ray, pos + Vector2.LEFT * ray, tint, 1.6, true)
			_:
				air.draw_circle(pos, 1.1 + i % 4 * 0.46, tint, true, -1, true)

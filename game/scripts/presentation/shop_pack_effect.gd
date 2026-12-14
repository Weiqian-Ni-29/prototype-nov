extends Control
## Draws the sealed parcel, its rupture, and the card that takes center stage.

const UI = preload("res://scripts/presentation/card_ui.gd")
const BACK = preload("res://assets/ui/lantern-card-back-slate.png")
const IMPACT = 0.48
const OPEN_TIME = 1.76
const FINALE_TIME = 1.38
const FINALE_IMPACT = 0.43
const GOLD = Color("ffc777")
const FIRE = Color("ee8145")
const JADE = Color("95f3d3")

static var glow_texture := _radial_texture()

var mode := "sealed"
var type := "card"
var age := 0.0
var compact := false
var drag_offset := Vector2.ZERO
var targets: Array[Rect2] = []
var icons: Array[Texture2D] = []
var hero_art: Texture2D
var hero_card := {}
var from_rect := Rect2()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func show_package(kind: String, small: bool = false) -> void:
	mode = "sealed"
	type = kind
	compact = small
	drag_offset = Vector2.ZERO
	queue_redraw()

func origin() -> Vector2:
	return Vector2(size.x * 0.5, size.y * (0.47 if mode == "sealed" else 0.50))

func drop_point() -> Vector2:
	return origin() + Vector2(0, _parcel_size().y * 0.55)

func parcel_bounds() -> Rect2:
	var dimensions := _parcel_size()
	return Rect2(origin() - dimensions / 2.0 + drag_offset, dimensions)

func _parcel_size() -> Vector2:
	if type == "relic":
		return Vector2(49, 32) if compact else Vector2(152, 104)
	return Vector2(116, 153).limit_length(maxf(76.0, size.y * 0.78))

func _draw() -> void:
	match mode:
		"sealed":
			if not compact:
				_sigil(drop_point(), minf(size.x * 0.43, 146), 0.64, 0.0)
			var rect := parcel_bounds()
			_parcel(rect.get_center(), rect.size, -0.12 if type == "card" else 0.0, 1.0)
		"open":
			_opening()
		"finale":
			_finale()

func _opening() -> void:
	var center := origin()
	var dimensions := _parcel_size()
	var charge := clampf(age / IMPACT, 0.0, 1.0)
	var burst := age - IMPACT
	if burst < 0.0:
		var lift := ease(charge, 0.52)
		center.y += lerpf(28.0, -15.0, lift)
		_sigil(drop_point(), lerpf(100.0, 157.0, lift), 0.78, charge * 0.45)
		_light(center, Vector2(166, 142), GOLD, charge * 0.45)
		_embers(center, age, IMPACT, 30, true)
		_parcel(center, dimensions * lerpf(0.94, 1.10, lift), sin(age * 27.0) * charge * 0.06, 1.0)
		_crack(center, dimensions, maxf(0.0, (charge - 0.40) / 0.60))
	else:
		_sigil(drop_point(), 165 + burst * 26, 0.85 * maxf(0.0, 1.0 - burst), burst)
		_eruption(center - Vector2(0, 10), burst, 1.0)
		_split(center - Vector2(0, 15), dimensions, burst)
		_embers(center, burst, 0.90, 80)
		_flight(center, burst)

func _flight(center: Vector2, elapsed: float) -> void:
	for index in targets.size():
		var progress := (elapsed - 0.13 - index * 0.082) / 0.71
		if progress < 0.0:
			continue
		var phase := clampf(progress, 0.0, 1.0)
		var eased := ease(phase, 0.57)
		var target := targets[index]
		var destination := target.get_center()
		var here := center.lerp(destination, eased) - Vector2(0, sin(phase * PI) * 99)
		var tile_size := target.size * lerpf(0.18, 1.0, eased)
		var angle := clampf((destination.x - center.x) * 0.0014, -0.55, 0.55) * sin(phase * PI)
		var alpha := smoothstep(0.0, 0.21, phase)
		var tail := maxf(0.0, 1.0 - phase)
		_light(here, Vector2(49, 103) * maxf(0.3, eased), GOLD, tail * 0.40)
		draw_line(here, center.lerp(here, 0.61) + Vector2(0, 29), Color(GOLD, tail * 0.70), 2.8, true)
		draw_set_transform(here, angle)
		var rect := Rect2(-tile_size / 2.0, tile_size)
		if type == "card":
			draw_texture_rect(BACK, rect, false, Color(1, 1, 1, alpha))
			draw_rect(rect, Color(GOLD, 0.65 * alpha), false, 1.7)
		elif index < icons.size() and icons[index] != null:
			draw_texture_rect(icons[index], rect, false, Color(1, 1, 1, alpha))
		draw_set_transform(Vector2.ZERO)

func _finale() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.48)
	var source := from_rect.get_center()
	var enter := smoothstep(0.0, 0.33, age)
	var back := smoothstep(1.02, FINALE_TIME, age)
	var face := 1.0 - absf(cos(clampf((age - 0.29) / 0.26, 0.0, 1.0) * PI))
	var here := source.lerp(center, enter * (1.0 - back))
	var pulse := maxf(0.0, 1.0 - absf(age - 0.48) / 0.30)
	var height := minf(size.y * 0.81, 300.0)
	var card_size := from_rect.size.lerp(Vector2(height * 0.665, height) * (1.0 + pulse * 0.08), enter * (1.0 - back))
	var shade := smoothstep(0.0, 0.26, age) * (1.0 - smoothstep(0.94, FINALE_TIME, age))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.022, 0.043, 0.034, shade * 0.87))
	_light(center, Vector2(235, 198), JADE, shade * 0.35)
	_sigil(center, minf(size.x * 0.44, 230.0), shade * 0.94, age * 0.72)
	_eruption(center, age - FINALE_IMPACT, 0.86)
	_embers(center, age - FINALE_IMPACT, 0.76, 44)
	var turn := maxf(0.035, 1.0 - face)
	draw_set_transform(here, sin(enter * PI) * -0.16 + pulse * 0.043, Vector2(turn, 1.0))
	var rect := Rect2(-card_size / 2.0, card_size)
	if age < FINALE_IMPACT:
		draw_texture_rect(BACK, rect, false)
	else:
		draw_style_box(UI.box(Color("1b2330"), GOLD, 0, 6), rect)
		var art_height := rect.size.y * 0.71
		if hero_art != null:
			var region := hero_art.get_size()
			var desired := rect.size.x / art_height
			var crop := Vector2(minf(region.x, region.y * desired), minf(region.y, region.x / desired))
			draw_texture_rect_region(hero_art, Rect2(rect.position, Vector2(rect.size.x, art_height)),
				Rect2((region - crop) / 2.0, crop))
		var text_size := clampi(roundi(rect.size.x * 0.115), 14, 23)
		var font: Font = get_theme_default_font()
		draw_string(font, rect.position + Vector2(0, art_height + 20), "压轴 · %s · %d 费" % [hero_card.kind, hero_card.cost],
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, maxi(12, text_size - 4), GOLD)
		draw_string(font, rect.position + Vector2(0, art_height + 20 + text_size), str(hero_card.name),
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, text_size, UI.INK)
	draw_rect(rect, Color(GOLD, 0.83), false, 2.4)
	draw_set_transform(Vector2.ZERO)

func _parcel(center: Vector2, dimensions: Vector2, tilt: float, opacity: float) -> void:
	draw_set_transform(center, tilt)
	var rect := Rect2(-dimensions / 2.0, dimensions)
	if type == "card":
		draw_style_box(UI.box(Color("312f23"), GOLD, 0), rect)
		draw_texture_rect(BACK, rect.grow(-3), false, Color(1, 1, 1, opacity))
		for sign in [-1, 1]:
			var rail := Rect2(rect.position.x, sign * dimensions.y * 0.47 - 4, dimensions.x, 8)
			draw_rect(rail, Color("8a623d"))
			for i in int(dimensions.x / 4):
				draw_line(rail.position + Vector2(i * 4, 0), rail.position + Vector2(i * 4 + 1, 8), Color(GOLD, 0.6), 1.0)
	else:
		draw_style_box(UI.box(Color("543a24"), GOLD, 0, 8), rect)
		for i in 4:
			var y := rect.position.y + dimensions.y * float(i) / 4.0
			draw_line(Vector2(rect.position.x + 4, y), Vector2(rect.end.x - 4, y), Color("8d6b48"), 2.0)
		for sign in [-1, 1]:
			draw_rect(Rect2(sign * dimensions.x * 0.36 - dimensions.x * 0.035, rect.position.y,
				dimensions.x * 0.07, dimensions.y), Color("c39354"))
		draw_rect(Rect2(Vector2(-dimensions.x, -dimensions.y) * 0.1, dimensions * 0.2), GOLD)
	draw_set_transform(Vector2.ZERO)

func _split(center: Vector2, dimensions: Vector2, elapsed: float) -> void:
	var fade := maxf(0.0, 1.0 - elapsed / 0.61)
	if fade <= 0:
		return
	var split := ease(1.0 - fade, 0.53)
	for piece in [-1, 1]:
		var horizontal := type == "card"
		var drift := Vector2(piece * 161.0, -56.0 + piece * 37.0) if horizontal else Vector2(-piece * 33.0, piece * 105.0)
		var half_size := dimensions * (Vector2(0.50, 1) if horizontal else Vector2(1, 0.50))
		var point := center + drift * split + (Vector2(piece * dimensions.x * 0.25, 0) if horizontal else Vector2(0, piece * dimensions.y * 0.25))
		draw_set_transform(point, piece * split * 1.46, Vector2.ONE * (1.0 - split * 0.38))
		var rect := Rect2(-half_size / 2.0, half_size)
		if horizontal:
			var region := Rect2(Vector2(0 if piece == -1 else BACK.get_width() / 2.0, 0), BACK.get_size() * Vector2(0.50, 1))
			draw_texture_rect_region(BACK, rect, region, Color(1, 1, 1, fade))
		else:
			draw_style_box(UI.box(Color(0.43, 0.25, 0.12, fade), Color(GOLD, fade), 0, 4), rect)
		draw_rect(rect, Color(GOLD, fade * .84), false, 2.3)
		draw_set_transform(Vector2.ZERO)

func _crack(center: Vector2, dimensions: Vector2, strength: float) -> void:
	var path := PackedVector2Array()
	for i in 8:
		path.append(center + Vector2((float(i % 2) - 0.5) * dimensions.x * 0.12, (float(i) / 7.0 - 0.5) * dimensions.y * 0.96))
	if type == "relic":
		path = PackedVector2Array([center - Vector2(dimensions.x * 0.51, 0), center + Vector2(dimensions.x * 0.51, 0)])
	draw_polyline(path, Color(FIRE, strength * 0.46), 9, true)
	draw_polyline(path, Color("fff3b5", strength), 2.5, true)

func _sigil(center: Vector2, radius: float, strength: float, spin: float) -> void:
	if strength <= 0.0:
		return
	draw_set_transform(center, 0, Vector2(1.0, 0.43))
	for ring in 5:
		draw_arc(Vector2.ZERO, radius * (0.46 + ring * .135), 0, TAU, 80, Color(GOLD, strength * (0.62 if ring == 4 else .29)), 1.5, true)
	for index in 24:
		var angle := index * TAU / 24.0 + spin
		var direction := Vector2.from_angle(angle)
		draw_line(direction * radius * 0.83, direction * radius * 0.92, Color(GOLD, strength * 0.83), 2.2, true)
	draw_set_transform(Vector2.ZERO)

func _eruption(center: Vector2, elapsed: float, scale_value: float) -> void:
	if elapsed < 0.0 or elapsed >= 0.93:
		return
	var flash := maxf(0.0, 1.0 - elapsed / 0.38)
	var power := flash * flash * scale_value
	_light(center, Vector2(minf(size.x * 0.49, 420), 137), FIRE, power * 0.84)
	_light(center, Vector2(91, size.y * 0.75), GOLD, power * 0.96)
	_light(center, Vector2(19, size.y * 0.55), Color("fff5d5"), power * 0.92)
	_light(center, Vector2(minf(size.x * 0.59, 520.0), 14.0), Color("ffdf96"), power)
	for ray in 11:
		var angle := 0.7 + ray * TAU / 11.0
		var normal := Vector2.from_angle(angle)
		var distance := minf(size.x * .47, 440.0) * (0.65 + float(ray % 4) * 0.09)
		var tip := center + normal * distance
		var edge := normal.orthogonal()
		var tint := JADE if ray % 4 == 0 else GOLD
		var warm := Color(tint, power * 0.83)
		var cold := Color(tint, 0)
		draw_polygon(PackedVector2Array([center + edge, tip + edge * 13, tip - edge * 11, center - edge]),
			PackedColorArray([warm, cold, cold, warm]))
	for ring in 4:
		var phase := (elapsed - ring * 0.065) / 0.72
		if phase < 0.0 or phase > 1.0:
			continue
		var radius := lerpf(28, minf(size.x * 0.75, 720), ease(phase, 0.45)) * scale_value
		var color := JADE if ring == 2 else FIRE if ring == 1 else GOLD
		draw_set_transform(center + Vector2(0, ring * 6.0), 0, Vector2(1.0, 0.44))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 112, Color(color, (1.0 - phase) * .29), 9.0, true)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 112, Color(color, (1.0 - phase) * .85), 2.3, true)
		draw_set_transform(Vector2.ZERO)

func _light(center: Vector2, radii: Vector2, tint: Color, strength: float) -> void:
	if strength <= 0.0:
		return
	draw_texture_rect(glow_texture, Rect2(center - radii, radii * 2.0), false, Color(tint, strength))

static func _radial_texture() -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.16, 0.38, 0.72, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.82), Color(1, 1, 1, 0.55),
		Color(1, 1, 1, 0.23), Color(1, 1, 1, 0.052), Color(1, 1, 1, 0.0)])
	var texture := GradientTexture2D.new()
	texture.width = 96
	texture.height = 96
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	texture.gradient = ramp
	return texture

func _embers(center: Vector2, elapsed: float, duration: float, count: int, inward: bool = false) -> void:
	if elapsed < 0.0 or elapsed >= duration:
		return
	for index in count:
		var phase := (elapsed - float(index * 19 % 95) / 1000.0) / (duration * (0.61 + float(index % 8) * .045))
		if phase < 0.0 or phase >= 1.0:
			continue
		var direction := Vector2.from_angle(float(index) * 2.39996)
		var reach := (0.23 + float(index * 73 % 100) / 100.0) * minf(size.x * 0.53, 470)
		var step := 1.0 - phase if inward else ease(phase, 0.47)
		var point := center + direction * reach * step * Vector2(1.0, 0.52) + Vector2(0, 75 * phase * phase if not inward else 0)
		var color := JADE if index % 8 == 0 else FIRE if index % 4 == 0 else GOLD
		var opacity := smoothstep(0, 0.15, phase) * (1.0 - phase)
		if index % 4 == 0 and not inward:
			draw_line(point, point - direction * (6 + float(index % 7) * 4), Color(color, opacity), 2.3, true)
		else:
			draw_circle(point, 1.5 + float(index % 5) * 0.49, Color(color, opacity), true, -1, true)

extends Control

signal contact
signal released

const UI = preload("res://scripts/presentation/card_ui.gd")
const SHIELD = preload("res://assets/ui/chess-armor.png")
const GREEN := Color("a6edb7")
const CORE := Color("e6ffd2")
const BLUE := Color("aee8ff")
const ICE := Color("e1faff")
const FLIGHT := 0.155
const SHIELD_FORM := 0.165
const RELEASE := 0.370
const NUMBER_HOLD := 1.10

var restored: Array[Dictionary] = []
var armor_gains: Array[Dictionary] = []
var tiles: Array[Button]
var launch: Vector2
var target: int
var reduced: bool
var numbers_only: bool
var elapsed := 0.0
var landed := false
var land_time: float
var numbers: Array[PanelContainer] = []
var number_groups := {}

func play(event: Dictionary, start: Vector2, board_tiles: Array[Button], reduce: bool, only_numbers: bool = false) -> void:
	name = "ChessStatGainEffect"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 30
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	restored.assign(event.get("restored", []))
	armor_gains.assign(event.get("armor_gains", []))
	tiles = board_tiles
	launch = start
	target = event.get("target", -1)
	reduced = reduce
	numbers_only = only_numbers
	land_time = 0.0 if reduced or numbers_only else (FLIGHT if armor_gains.is_empty() else SHIELD_FORM)
	var release_time := 0.11 if reduced else RELEASE

	var animation := create_tween()
	if is_zero_approx(land_time):
		_land()
	else:
		animation.tween_method(_animate, 0.0, land_time, land_time)
		animation.tween_callback(_land)
	animation.tween_method(_animate, land_time, release_time, release_time - land_time)
	animation.tween_callback(released.emit)
	animation.tween_method(_animate, release_time, land_time + NUMBER_HOLD, land_time + NUMBER_HOLD - release_time)
	animation.tween_callback(queue_free)

func _land() -> void:
	landed = true
	for gain in armor_gains:
		_add_number(gain, true)
	for result in restored:
		_add_number(result, false)
	_animate(land_time)
	contact.emit()

func _add_number(result: Dictionary, armor: bool) -> void:
	var number := PanelContainer.new()
	number.name = ("ArmorAmount%d" if armor else "HealAmount%d") % result.square
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var accent := BLUE if armor else GREEN
	var style := UI.box(Color("143743") if armor else Color("183b2e"), accent, 5, 5)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.shadow_color = Color(accent, 0.27)
	style.shadow_size = 5
	number.add_theme_stylebox_override("panel", style)
	add_child(number)
	var label := UI.label(number, ("护甲 +%d" if armor else "生命 +%d") % result.amount, 23, ICE if armor else CORE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	numbers.append(number)
	if not number_groups.has(result.square):
		number_groups[result.square] = []
	number_groups[result.square].append(number)

func _tile_rect(square: int) -> Rect2:
	return _rect_in_layer(tiles[square])

func _rect_in_layer(control: Control) -> Rect2:
	var transform := get_global_transform_with_canvas().affine_inverse() * control.get_global_transform_with_canvas()
	return transform * Rect2(Vector2.ZERO, control.size)

func _animate(time: float) -> void:
	elapsed = time
	if landed:
		var age := elapsed - land_time
		var lift := 0.0 if reduced else 22.0 * smoothstep(0.0, NUMBER_HOLD, age)
		for square: int in number_groups:
			var group: Array = number_groups[square]
			var tile := _tile_rect(square)
			var width := 0.0
			for frame: Control in group:
				width += frame.get_combined_minimum_size().x
			width += 8.0 * (group.size() - 1)
			var stacked := width > tile.size.x - 8.0
			var x := tile.get_center().x - width * 0.5
			var y := maxf(6.0, tile.position.y + tile.size.y * 0.16 - lift)
			for frame: Control in group:
				var caption_size := frame.get_combined_minimum_size()
				frame.position = Vector2(tile.get_center().x - caption_size.x * 0.5 if stacked else x, y)
				frame.modulate.a = 1.0 - smoothstep(0.78, NUMBER_HOLD, age)
				x += caption_size.x + 8.0
				if stacked:
					y += caption_size.y + 3.0
	queue_redraw()

func _draw() -> void:
	if tiles.is_empty() or numbers_only:
		return
	if not landed:
		var progress := smoothstep(0.0, land_time, elapsed)
		if not restored.is_empty():
			_draw_healing_flight(progress)
		for gain in armor_gains:
			_draw_shield_form(_tile_rect(gain.square), progress)
		return
	var age := elapsed - land_time
	var glow := 1.0 - smoothstep(0.0, (0.18 if reduced else 0.46), age)
	if glow <= 0.0:
		return
	for result in restored:
		_draw_healing_landing(_tile_rect(result.square), age, glow)
	for gain in armor_gains:
		_draw_shield_landing(gain.square, age, glow)

func _draw_healing_flight(progress: float) -> void:
	var target_center := _tile_rect(target).get_center()
	var head := _flight_point(target_center, progress)
	var tail := _flight_point(target_center, maxf(0.0, progress - 0.20))
	draw_line(tail, head, Color(GREEN, 0.38), 11.0, true)
	draw_line(tail, head, Color(GREEN, 0.8), 3.0, true)
	draw_circle(head, 10.0, Color(GREEN, 0.25), true, -1.0, true)
	draw_circle(head, 5.5, CORE, true, -1.0, true)

func _flight_point(destination: Vector2, progress: float) -> Vector2:
	return launch.lerp(destination, progress) + Vector2(20.0, -8.0) * sin(PI * progress)

func _draw_healing_landing(tile: Rect2, age: float, glow: float) -> void:
	var point := tile.get_center() + Vector2(0, tile.size.y * 0.1)
	var spread := 1.0 if reduced else lerpf(0.52, 1.3, smoothstep(0.0, 0.46, age))
	var radius := minf(89.0, tile.size.x * 0.31) * spread
	draw_set_transform(point, 0.0, Vector2(1, 0.36))
	draw_circle(Vector2.ZERO, radius * 0.92, Color(GREEN, glow * 0.16), true, -1.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(GREEN, glow * 0.32), 7.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(CORE, glow * 0.83), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	if reduced:
		return
	for index in 8:
		var direction := Vector2.from_angle(0.27 + TAU * float(index) / 8.0)
		var spark := point + direction * Vector2(radius * 0.69, 8.0 + age * 24.0) - Vector2(0, age * 65.0)
		draw_circle(spark, 2.6, Color(CORE, glow), true, -1.0, true)

func _draw_shield_form(tile: Rect2, progress: float) -> void:
	var radius := minf(76.0, tile.size.x * 0.28)
	for side in [-1.0, 1.0]:
		var offset := Vector2(float(side) * radius * (1.0 - progress) * 0.75, 0)
		var angle := 0.0 if side > 0.0 else PI
		draw_set_transform(tile.get_center() + offset, 0.0, Vector2(1, 0.38))
		draw_arc(Vector2.ZERO, radius, angle - PI * 0.44, angle + PI * 0.44, 26, Color(BLUE, progress * 0.32), 7.0, true)
		draw_arc(Vector2.ZERO, radius, angle - PI * 0.44, angle + PI * 0.44, 26, Color(ICE, progress * 0.88), 2.4, true)
	draw_set_transform(Vector2.ZERO)

func _draw_shield_landing(square: int, age: float, glow: float) -> void:
	var tile := _tile_rect(square)
	var point := tile.get_center()
	var spread := 1.0 if reduced else lerpf(0.78, 1.35, smoothstep(0.0, 0.46, age))
	var radius := minf(89.0, tile.size.x * 0.31) * spread
	draw_set_transform(point, 0.0, Vector2(1, 0.38))
	draw_circle(Vector2.ZERO, radius, Color(BLUE, glow * 0.18), true, -1.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(BLUE, glow * 0.33), 8.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(ICE, glow * 0.9), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	var badge := tiles[square].get_node_or_null("Armor") as Control
	if badge != null:
		var badge_rect := _rect_in_layer(badge)
		draw_arc(badge_rect.get_center(), badge_rect.size.x * 0.48, 0.0, TAU, 32, Color(BLUE, glow * 0.73), 1.8, true)
	if reduced:
		return
	var crest_size := minf(64.0, minf(tile.size.x * 0.55, tile.size.y * 0.7))
	crest_size *= 0.78 + 0.24 * smoothstep(0.0, 0.18, age)
	var crest := Vector2.ONE * crest_size
	draw_texture_rect(SHIELD, Rect2(point - crest * 0.5, crest), false, Color(0.75, 0.94, 1.0, glow))
	for index in 7:
		var angle := TAU * float(index) / 7.0
		var spark := point + Vector2.from_angle(angle) * Vector2(radius * 0.72, 7.0 + 40.0 * age)
		var diamond := PackedVector2Array([spark + Vector2(0, -3), spark + Vector2(2.5, 0),
			spark + Vector2(0, 3), spark - Vector2(2.5, 0)])
		draw_colored_polygon(diamond, Color(ICE, glow))

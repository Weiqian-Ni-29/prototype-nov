extends Control

signal contact

const CONTACT_TIME := 0.19
const DURATION := 0.52
const REDUCED_DURATION := 0.18
const GOLD := Color("ffe3ab")
const STEEL := Color("caebfc")
const VIOLET := Color("e4cafa")
const SLOT_TINTS := {"weapon": GOLD, "armor": STEEL, "accessory": VIOLET}
static var _blade := PackedVector2Array([
	Vector2(-67, 11), Vector2(-46, -2), Vector2(-23, -11), Vector2(1, -16),
	Vector2(23, -17), Vector2(44, -14), Vector2(62, -7), Vector2(42, -10),
	Vector2(21, -10), Vector2(-1, -8), Vector2(-25, -3), Vector2(-48, 4)
])
static var _blade_edge := PackedVector2Array([
	Vector2(-55, 5), Vector2(-36, -4), Vector2(-16, -11), Vector2(4, -15),
	Vector2(24, -16), Vector2(43, -13), Vector2(59, -8)
])
static var _embers := PackedVector2Array([
	Vector2(-13, -9), Vector2(5, -16), Vector2(14, -4), Vector2(-7, 9), Vector2(-19, 1)
])
static var _plate := PackedVector2Array([
	Vector2(-1, -35), Vector2(-11, -36), Vector2(-21, -33), Vector2(-31, -27), Vector2(-39, -20),
	Vector2(-35, -7), Vector2(-31, 4), Vector2(-25, 16), Vector2(-17, 27), Vector2(-8, 34), Vector2(-1, 38)
])
static var _plate_inlay := PackedVector2Array([
	Vector2(-4, -29), Vector2(-14, -29), Vector2(-25, -25), Vector2(-33, -18),
	Vector2(-28, -2), Vector2(-23, 8), Vector2(-14, 21), Vector2(-4, 29)
])
static var _plate_ridge := PackedVector2Array([
	Vector2(-32, -11), Vector2(-22, -15), Vector2(-13, -12), Vector2(-6, -5)
])
static var _plate_lower_ridge := PackedVector2Array([Vector2(-24, 7), Vector2(-13, 14), Vector2(-6, 13)])
static var _rivets := PackedVector2Array([Vector2(-28, -19), Vector2(-20, -24), Vector2(-25, -3), Vector2(-14, 16)])

var tile: Control
var slot: String
var reduced_motion: bool
var elapsed := 0.0
var landed := false
var _slot_rect := Rect2()
var _portrait_rect := Rect2()

func play(target: Control, slot_name: String, reduced: bool) -> void:
	name = "ChessEquipmentEffect"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 29
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tile = target
	slot = slot_name
	reduced_motion = reduced
	_update_bounds()
	var animation := create_tween()
	if reduced:
		_land()
		animation.tween_method(_animate, 0.0, REDUCED_DURATION, REDUCED_DURATION)
	else:
		animation.tween_method(_animate, 0.0, CONTACT_TIME, CONTACT_TIME)
		animation.tween_callback(_land)
		animation.tween_method(_animate, CONTACT_TIME, DURATION, DURATION - CONTACT_TIME)
	animation.tween_callback(queue_free)

func _land() -> void:
	landed = true
	contact.emit()

func _animate(time: float) -> void:
	elapsed = time
	_update_bounds()
	queue_redraw()

func _update_bounds() -> void:
	# The board rebuilds the slot on contact. Retain its last layout until the new controls are sized.
	var socket := tile.get_node_or_null("PieceFace/EquipmentSlots/%s/Socket" % slot) as Control
	if socket != null and socket.size.x > 4.0 and socket.size.y > 4.0:
		_slot_rect = _local_rect(socket)
	var portrait := tile.get_node_or_null("PieceFace/Identity/Portrait") as Control
	if portrait != null and portrait.size.x > 4.0 and portrait.size.y > 4.0:
		_portrait_rect = _local_rect(portrait)

func _local_rect(control: Control) -> Rect2:
	var transform := get_global_transform_with_canvas().affine_inverse() * control.get_global_transform_with_canvas()
	return transform * Rect2(Vector2.ZERO, control.size)

func _draw() -> void:
	if not _slot_rect.has_area():
		return
	var tint: Color = SLOT_TINTS[slot]
	if reduced_motion:
		_draw_corners(tint, 1.0 - smoothstep(0.035, REDUCED_DURATION, elapsed))
		return
	var progress := elapsed / DURATION
	match slot:
		"weapon":
			_draw_weapon(progress)
		"armor":
			if _portrait_rect.has_area():
				_draw_armor(progress)
		"accessory":
			_draw_accessory(progress)
	_draw_corners(tint, _fade(progress, 0.30, 0.42, 0.54, 0.86))

func _draw_weapon(progress: float) -> void:
	var scale := minf(1.04, _slot_rect.size.x / 94.0)
	var travel := smoothstep(0.0, 0.50, progress)
	var sweep_origin := _slot_rect.position + _slot_rect.size * Vector2(0.27 + 0.29 * travel, 0.62 - 0.20 * travel)
	var strength := _fade(progress, 0.01, 0.22, 0.34, 0.77)
	draw_set_transform(sweep_origin, -0.65 + travel * 0.10, Vector2.ONE * scale)
	draw_polyline(_blade_edge, Color(Color("ed9c55"), strength * 0.15), 7.0, true)
	var metal := PackedColorArray()
	for point in _blade:
		var hot := smoothstep(-58.0, 62.0, point.x)
		metal.append(Color(Color("b76732").lerp(Color("fff3d5"), hot), hot * strength))
	draw_polygon(_blade, metal)
	draw_polyline(_blade_edge, Color(GOLD, strength * 0.63), 1.2, true)
	draw_set_transform(Vector2.ZERO)

	var tip := _slot_rect.position + _slot_rect.size * Vector2(0.76, 0.20)
	_draw_glint(tip, 8.7 * scale, Color("fff2d1"), _fade(progress, 0.27, 0.40, 0.43, 0.58))
	var drift := smoothstep(0.33, 0.75, progress)
	var ember_alpha := _fade(progress, 0.32, 0.47, 0.55, 0.94)
	for index in _embers.size():
		var movement := _embers[index]
		var point := tip + movement * (drift * scale)
		var length := (4.5 - float(index) * 0.53) * scale * (1.15 - drift * 0.60)
		draw_line(point, point + movement.normalized() * length, Color(GOLD, ember_alpha), 1.2, true)

func _draw_armor(progress: float) -> void:
	var origin := _portrait_rect.position + _portrait_rect.size * Vector2(0.52, 0.55)
	var scale := minf(1.2, minf(_portrait_rect.size.x / 93.0, _portrait_rect.size.y / 84.0))
	var fold := smoothstep(0.05, 0.38, progress)
	var strength := _fade(progress, 0.015, 0.22, 0.55, 0.93)
	_draw_plate(origin, scale, 1.0, fold, strength)
	_draw_plate(origin, scale, -1.0, fold, strength)
	var seam := smoothstep(0.34, 0.69, progress)
	var seam_point := origin + Vector2(0.0, (-24.0 + seam * 55.0) * scale)
	var light := _fade(progress, 0.30, 0.42, 0.54, 0.75)
	draw_line(seam_point - Vector2(0.0, 12.0 * scale), seam_point + Vector2(0.0, 9.0 * scale),
		Color(STEEL, light * 0.34), 3.0, true)
	_draw_glint(seam_point, 5.8 * scale, Color("fff0d5"), _fade(progress, 0.35, 0.45, 0.55, 0.67))

func _draw_plate(origin: Vector2, scale: float, side: float, fold: float, alpha: float) -> void:
	var spread := 1.0 - fold
	draw_set_transform(origin + Vector2(-side * spread * 24.0, -spread * 6.0) * scale,
		-spread * 0.25 * side, Vector2(side, 1.0) * scale)
	var metal := PackedColorArray()
	for point in _plate:
		var blend := smoothstep(-31.0, 38.0, point.y)
		metal.append(Color(Color("b8e3f8").lerp(Color("3f617c"), blend), alpha * 0.41))
	draw_polygon(_plate, metal)
	var outline := _plate.duplicate()
	outline.append(_plate[0])
	draw_polyline(outline, Color(STEEL, alpha * 0.18), 4.8, true)
	draw_polyline(outline, Color(STEEL, alpha * 0.86), 1.55, true)
	draw_polyline(_plate_inlay, Color(STEEL, alpha * 0.55), 0.9, true)
	draw_polyline(_plate_ridge, Color(GOLD, alpha * 0.58), 0.9, true)
	draw_polyline(_plate_lower_ridge, Color(GOLD, alpha * 0.46), 0.8, true)
	for rivet in _rivets:
		draw_circle(rivet, 1.4, Color(Color("233442"), alpha * 0.54), true, -1.0, true)
		draw_circle(rivet + Vector2(-0.4, -0.5), 0.85, Color(STEEL, alpha * 0.90), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)

func _draw_accessory(progress: float) -> void:
	var center := _slot_rect.position + _slot_rect.size * Vector2(0.50, 0.44)
	var shrink := smoothstep(0.0, 1.0, progress)
	var size_limit := minf(_slot_rect.size.x, _slot_rect.size.y) * 0.47
	var radius := size_limit * lerpf(1.31, 0.20, shrink)
	var brightness := _fade(progress, 0.06, 0.35, 0.48, 0.96)
	var spin := lerpf(-0.52, 2.04, shrink)
	draw_arc(center, radius, 0.0, TAU, 50, Color(VIOLET, brightness * 0.15), 6.2, true)
	for index in 16:
		var angle := spin + TAU * float(index) / 16.0
		draw_arc(center, radius, angle, angle + 0.24, 5, Color(VIOLET, brightness), 1.55, true)
	for index in 20:
		var angle := -spin + TAU * float(index) / 20.0
		draw_circle(center + Vector2.from_angle(angle) * radius * 0.63, 1.05,
			Color(Color("f8d9fb"), brightness * 0.83), true, -1.0, true)
	var flash := _fade(progress, 0.26, 0.42, 0.48, 0.79)
	draw_circle(center, radius * 0.50, Color(VIOLET, flash * 0.12), true, -1.0, true)
	draw_circle(center, radius * 0.28, Color(VIOLET, flash * 0.30), true, -1.0, true)
	_draw_glint(center, radius * 0.33, Color("fff0fc"), flash)

func _draw_glint(point: Vector2, size: float, tint: Color, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var star := PackedVector2Array([
		Vector2(-1, 0), Vector2(-0.13, -0.13), Vector2(0, -0.69), Vector2(0.13, -0.13),
		Vector2(1, 0), Vector2(0.13, 0.13), Vector2(0, 0.69), Vector2(-0.13, 0.13)
	])
	draw_set_transform(point, 0.0, Vector2.ONE * size)
	draw_colored_polygon(star, Color(tint, alpha))
	draw_set_transform(Vector2.ZERO)

func _draw_corners(tint: Color, alpha: float) -> void:
	var rect := _slot_rect.grow(-1.5)
	var length := minf(14.0, rect.size.x * 0.22)
	var corner := PackedVector2Array([Vector2(0, length), Vector2(0, 4), Vector2(1, 1),
		Vector2(4, 0), Vector2(length, 0)])
	for origin in [rect.position, rect.end]:
		var direction := 1.0 if origin == rect.position else -1.0
		draw_set_transform(origin, 0.0, Vector2.ONE * direction)
		draw_polyline(corner, Color(tint, alpha * 0.20), 5.0, true)
		draw_polyline(corner, Color(tint, alpha * 0.9), 1.45, true)
	draw_set_transform(Vector2.ZERO)

static func _fade(progress: float, start: float, peak: float, hold: float, fade_end: float) -> float:
	return smoothstep(start, peak, progress) * (1.0 - smoothstep(hold, fade_end, progress))

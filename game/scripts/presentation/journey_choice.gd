extends Control
## The original Button owns the accessible name, hit area, focus, tooltip and
## callback. Only its ink, lettering and brass fittings move.
const Lettering = preload("res://scripts/presentation/lettering.gd")
const PAPER := Color("ffefd2")
const DARK := Color("0b1828")
const SEALS := ["壹", "贰", "叁"]
var number: int
var ink: Color
var words: PackedStringArray
var button: Button
var heat := 0.0
var entrance := 1.0
var glint := 0.0

func setup(source: Button, index: int, color: Color) -> void:
	name = "ChoiceLettering"
	button = source
	number = index
	ink = Color("9ca4ae") if button.disabled else color
	words = button.text.split("    ·    ", false, 1)
	button.custom_minimum_size.y = 58
	button.accessibility_name = button.text
	button.self_modulate = Color.TRANSPARENT
	button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
	button.add_child(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	button.button_down.connect(queue_redraw)
	button.button_up.connect(queue_redraw)

func present(seconds: float, weight: float, reduced: bool) -> void:
	var reveal := 1.0 if reduced else smoothstep(0.09 * number, 0.36 + 0.09 * number, seconds)
	var shine := 0.0 if reduced or weight < 0.01 else fmod(seconds * 0.6, 1.0)
	if is_equal_approx(heat, weight) and is_equal_approx(entrance, reveal) and is_equal_approx(glint, shine):
		return
	heat = weight
	entrance = reveal
	glint = shine
	queue_redraw()

func _draw() -> void:
	var middle := size.y * 0.5
	var width := size.x
	var indent := 12.0 * (1.0 - entrance) + 4.0 * heat
	var pressed := 2.0 if button.button_pressed else 0.0
	draw_set_transform(Vector2(indent, pressed))
	width -= indent
	var paper := Color("a8abb0") if button.disabled else PAPER
	var outline := Color(ink, 0.31 + 0.62 * heat)
	var corners := PackedVector2Array([Vector2(11, 1), Vector2(width - 8, 1), Vector2(width, 9),
		Vector2(width, size.y - 11), Vector2(width - 10, size.y - 1), Vector2(10, size.y - 1),
		Vector2(0, size.y - 11), Vector2(0, 12), Vector2(11, 1)])
	draw_colored_polygon(corners, Color("12273c").lerp(ink, 0.16 * heat))
	draw_texture_rect_region(Lettering.STROKES, Rect2(0, 0, width, size.y),
		Lettering.SWATCHES[Lettering.Paint.GOLD], Color(ink, 0.045 + 0.13 * heat))
	draw_polyline(corners, outline, 1.2 + heat, true)
	if glint > 0:
		var x := 20 + (width - 40) * glint
		draw_line(Vector2(x - 10, 1), Vector2(x + 10, 1), Color(PAPER, sin(glint * PI) * heat), 2.2, true)
	# A numbered seal doubles as a lock on a closed branch.
	var seal := Vector2(35, middle)
	draw_set_transform(seal + Vector2(indent, pressed), PI / 4, Vector2.ONE * (1.0 + 0.08 * heat))
	draw_rect(Rect2(-14, -14, 28, 28), DARK.lerp(ink, 0.87 * heat))
	draw_rect(Rect2(-14, -14, 28, 28), ink, false, 1.25, true)
	for side in [-1, 1]:
		draw_circle(Vector2(11, 11) * side, 1.35, ink)
	draw_set_transform(Vector2(indent, pressed))
	if button.disabled:
		draw_arc(seal + Vector2.UP * 2, 5, PI, TAU, 12, ink, 2, true)
		draw_rect(Rect2(seal - Vector2(7, 2), Vector2(14, 10)), ink)
	else:
		draw_string(Lettering.BRUSH, seal + Vector2(-10, 7), SEALS[number], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink.lerp(DARK, heat))
	var face := button.get_theme_font("font")
	var x0 := 70.0 + 5.0 * heat
	var right := width - 41.0
	if words.size() > 1:
		var badge := face.get_string_size(words[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		right -= badge
		draw_string(face, Vector2(right, middle + 6), words[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
		for i in 3:
			var mark := Vector2(right - 15 - i * 10, middle)
			draw_set_transform(mark + Vector2(indent, pressed), PI / 4)
			draw_rect(Rect2(-2.7, -2.7, 5.4, 5.4), Color(ink, 1.0 if 2 - i <= number else 0.24))
		draw_set_transform(Vector2(indent, pressed))
		right -= 50.0
	var points := 23
	while points > 15 and face.get_string_size(words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > right - x0:
		points -= 1
	draw_string(face, Vector2(x0, middle + points * 0.34), words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, points, paper)
	if not button.disabled:
		var tip := Vector2(width - 20 + heat * 4.0, middle)
		draw_polyline(PackedVector2Array([tip + Vector2(-6, -6), tip, tip + Vector2(-6, 6)]),
			Color(ink, 0.62 + 0.38 * heat), 2.0, true)

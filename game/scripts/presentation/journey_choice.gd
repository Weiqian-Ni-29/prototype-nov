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
	var indent := 10.0 * (1.0 - entrance)
	var width := size.x - indent
	var pressed := 2.0 if button.button_pressed else 0.0
	draw_set_transform(Vector2(indent,pressed))
	var tint := Color("202f3b").lerp(ink,0.14*heat)
	var box := preload("res://scripts/presentation/river_ui.gd").box(tint,11,0,0)
	if heat > 0.01:
		box.border_color = Color(ink,heat*.72)
		box.set_border_width_all(1)
	draw_style_box(box, Rect2(0,0,width,size.y-pressed))
	# Use just one small seal for the shortcut and one short stakes caption.
	var seal := Vector2(29,middle)
	draw_circle(seal,15,Color(ink,0.12+0.68*heat),true,-1,true)
	if button.disabled:
		draw_arc(seal + Vector2.UP*2,5,PI,TAU,12,ink,2,true)
		draw_rect(Rect2(seal-Vector2(7,2),Vector2(14,10)),ink)
	else:
		draw_string(Lettering.BRUSH,seal+Vector2(-10,7),SEALS[number],HORIZONTAL_ALIGNMENT_LEFT,-1,20,ink.lerp(DARK,heat))
	var face := button.get_theme_font("font")
	var x0 := 57.0 + 4.0*heat
	var right := width - 39.0
	if words.size() > 1:
		right -= face.get_string_size(words[1],HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		draw_string(face, Vector2(right,middle+6),words[1],HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
		right -= 15.0
	var points := 23
	while points > 15 and face.get_string_size(words[0],HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > right-x0:
		points -= 1
	draw_string(face,Vector2(x0,middle+points*.34),words[0],HORIZONTAL_ALIGNMENT_LEFT,right-x0,points,
			Color("a8abb0") if button.disabled else PAPER)
	if not button.disabled:
		var tip := Vector2(width-20+heat*3,middle)
		draw_polyline(PackedVector2Array([tip+Vector2(-5,-5),tip,tip+Vector2(-5,5)]),Color(ink,.65+.35*heat),2.0,true)
	if glint > 0:
		var x := 24+(width-48)*glint
		draw_line(Vector2(x-9,1),Vector2(x+9,1),Color(PAPER,sin(glint*PI)*heat*.6),1.8,true)

extends Button
## A landing label and its hit target share the same bounds. The compact end
## marker remains connected to its landing even when labels must move apart.
const River = preload("res://scripts/presentation/river_ui.gd")
enum State { LATER, VISITED, HERE, AVAILABLE, SELECTED, INSPECT }
const TINT := [Color("b8c1bc"), Color("86aa9f"), River.MINT, River.PAPER, River.GOLD, River.GOLD]
var state := State.LATER
var station := 0
var landing := Vector2.ZERO

func setup(title: String, number: int, mode: State) -> void:
	text = title
	station = number
	state = mode
	accessibility_name = "第%d站  %s" % [number,title]
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for key in ["normal","hover","pressed","hover_pressed","focus"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	# Draw the name once using the theme's writing face.
	for key in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		add_theme_color_override(key,Color.TRANSPARENT)
	custom_minimum_size = Vector2(51 + 20 * title.length(),48)
	size = get_combined_minimum_size()
	for sig in [mouse_entered,mouse_exited,focus_entered,focus_exited,button_down,button_up]:
		sig.connect(queue_redraw)

func align_to(point: Vector2) -> void:
	if not landing.is_equal_approx(point):
		landing = point
		queue_redraw()

func _draw() -> void:
	var focus := has_focus() or is_hovered()
	var live := state in [State.HERE,State.SELECTED,State.AVAILABLE,State.INSPECT]
	var hue: Color = TINT[state]
	var fill := Color("0c1b24d4") if not live else Color("11222bf5")
	if state == State.HERE:
		fill = Color("1c4141fa")
	elif state in [State.SELECTED,State.INSPECT]:
		fill = Color("65442af5")
	var box := River.box(fill.lightened(.12) if focus else fill, 11, 0, 0)
	if focus or live:
		box.set_border_width_all(1)
		box.border_color = Color(hue,.94 if focus else .68)
	var frame := Rect2(0, 2 if live or focus else 5, size.x, 44 if live or focus else 38)
	var stem := Vector2(clampf(landing.x,12,size.x-12),frame.end.y if landing.y > size.y*.5 else frame.position.y)
	# A label above the current landing already points at the courier.
	# Its connector would cut through the character's head and coat.
	if stem.distance_to(landing) > 13 and (state != State.HERE or landing.y < 0):
		draw_line(stem,landing.move_toward(stem,10),Color(hue,.64),1.4,true)
	draw_style_box(box,frame)
	var badge := Vector2(21,24)
	if state == State.HERE:
		draw_circle(badge,7,hue,false,1.5,true)
		draw_circle(badge,3,hue,true,-1,true)
	elif state == State.VISITED:
		draw_polyline(PackedVector2Array([badge+Vector2(-6,-1),badge+Vector2(-2,4),badge+Vector2(6,-5)]),hue,2.0,true)
	else:
		draw_string(get_theme_font("font"),Vector2(6,30),"%02d" % station,HORIZONTAL_ALIGNMENT_CENTER,30,16,hue)
	draw_string(get_theme_font("font"),Vector2(35,31),text,HORIZONTAL_ALIGNMENT_CENTER,size.x-45,20 if live else 18,
			River.PAPER if live or focus else Color("ccd3ce"))

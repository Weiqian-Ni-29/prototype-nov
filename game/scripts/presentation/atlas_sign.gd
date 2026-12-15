extends Button
## The clickable area is centred on a real 3D flag. An idle sign paints
## nothing, so the street stays readable without an itinerary over it.
const River = preload("res://scripts/presentation/river_ui.gd")
enum State { LATER, VISITED, HERE, AVAILABLE, SELECTED, INSPECT }
var state := State.LATER
var station := 0
var caption := ""
var frame := Rect2()

func setup(title: String, number: int, mode: State) -> void:
	caption = title
	station = number
	state = mode
	accessibility_name = "第%d站  %s" % [number,title]
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key in ["normal","hover","pressed","hover_pressed","focus"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	for sig in [mouse_entered,mouse_exited,focus_entered,focus_exited,button_down,button_up]:
		sig.connect(queue_redraw)
	resized.connect(queue_redraw)

func lit() -> bool:
	return visible and (is_hovered() or has_focus() or state == State.INSPECT)

func place_caption(occupied: Array[Rect2]) -> void:
	var width := 59.0 + 20.0*caption.length()
	var viewport: Vector2 = get_parent().size
	var centre := get_rect().get_center()
	var offset := Vector2((width+size.x)*.5+6.,(39.+size.y)*.5+6.)
	var bounds := Vector2(width,39)
	var best := Rect2()
	var least := INF
	# The final clock's interactive glint is directly above its pennant.
	# Move the caption around the flag, leaving the glint itself stationary.
	for side in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var origin: Vector2 = centre + side*offset - bounds*.5
		var rect := Rect2(origin.clamp(Vector2(12,10),viewport-bounds-Vector2(12,126)),bounds)
		var overlap := 0.0
		for obstacle in occupied:
			overlap += rect.intersection(obstacle.grow(3)).get_area()
		if overlap < least:
			best = rect
			least = overlap
		if is_zero_approx(least):
			break
	occupied.append(best)
	var local := Rect2(best.position-position,best.size)
	if not local.is_equal_approx(frame):
		frame = local
		queue_redraw()

func _draw() -> void:
	if not lit() or not frame.has_area():
		return
	var hue := River.MINT if state == State.HERE or state == State.VISITED else River.GOLD
	var label := River.sheet(0,Color("14242bf0"),9)
	label.set_border_width_all(1)
	label.border_color = Color(hue,.74)
	draw_style_box(label,frame)
	var baseline := frame.position+Vector2(12,26)
	draw_string(get_theme_font("font"),baseline,"%02d"%station,HORIZONTAL_ALIGNMENT_LEFT,29,16,hue)
	draw_string(get_theme_font("font"),baseline+Vector2(28,0),caption,HORIZONTAL_ALIGNMENT_LEFT,frame.size.x-42,20,River.PAPER)

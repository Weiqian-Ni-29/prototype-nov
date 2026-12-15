extends Button
## A small brass pin on the model. Padding around the icon is also tappable.
const River = preload("res://scripts/presentation/river_ui.gd")
var found := false
var highlight := false

func _ready() -> void:
	size = Vector2(54,54)
	custom_minimum_size = size
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for key in ["normal","hover","pressed","hover_pressed","focus"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	for sig in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		sig.connect(queue_redraw)

func _draw() -> void:
	var p := size*.5
	var lit := is_hovered() or has_focus() or highlight
	var tint := River.MINT if found else Color("f0cf95")
	draw_circle(p,16 if lit else 13,Color("101b23e8"),true,-1,true)
	draw_circle(p,16 if lit else 13,Color(tint,.85),false,1.5,true)
	if found:
		draw_polyline(PackedVector2Array([p+Vector2(-6,0),p+Vector2(-2,4),p+Vector2(6,-5)]),tint,2.2,true)
	else:
		for k in 4:
			var a := Vector2.from_angle(k*PI*.5)
			draw_colored_polygon(PackedVector2Array([p+a*9,p+a.orthogonal()*3,p-a.orthogonal()*3]),tint)
	if lit:
		draw_arc(p,22,-.34,PI*.63,22,tint,1.75,true)
		draw_arc(p,22,PI-.34,PI*1.63,22,tint,1.75,true)

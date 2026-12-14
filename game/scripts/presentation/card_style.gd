extends RefCounted
const UI = preload("res://scripts/presentation/card_ui.gd")
const Lettering = preload("res://scripts/presentation/lettering.gd")
const PAPER := Color("ffedc8")
const GOLD := Color("ffd686")
const JADE := Color("83e2c5")
const MIST := Color("b2caca")
const INK := Color("0c1d27")
const LINE := Color("816043")
const SHADES := {"partner":"215056","spell":"283e60","weapon":"714333","armor":"544235","accessory":"473454"}

static func panel(frame: PanelContainer, pad := 12, bg := Color("0d202bf9")) -> void:
	var wood := UI.box(bg,Color("b78b54"),pad,8)
	wood.set_border_width_all(2)
	wood.shadow_size = 9
	wood.shadow_offset = Vector2(0,5)
	wood.shadow_color = Color("0009136a")
	frame.add_theme_stylebox_override("panel",wood)

static func button(control: Button, size := 18) -> void:
	control.add_theme_font_size_override("font_size",size)
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for mode: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var picked := mode in ["pressed","hover_pressed"]
		var hover := mode in ["hover","hover_pressed"]
		var text := JADE if picked else GOLD if hover else PAPER
		var edge := Color("69d9ba") if picked else GOLD if hover else Color("506069")
		var fill := Color("164d4d") if picked else Color("273f4a") if hover else Color("142a36")
		var style := UI.box(fill,edge,3,5)
		if mode == "focus":
			style.draw_center = false
			style.border_color = GOLD
			style.set_border_width_all(2)
		control.add_theme_stylebox_override(mode,style)
		var suffix := "" if mode == "normal" else "_"+mode
		control.add_theme_color_override("font"+suffix+"_color",text if mode!="disabled" else Color("75888b"))

static func primary(control: Button, size := 22) -> void:
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.custom_minimum_size.y = 48
	Lettering.stroke(control,Lettering.Paint.GOLD,size)

static func title(label: Label, size := 21) -> void:
	label.theme_type_variation = &"BrushHeading"
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",GOLD)
	label.add_theme_color_override("font_shadow_color",Color("09111cba"))
	label.add_theme_constant_override("shadow_offset_y",2)

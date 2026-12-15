extends RefCounted
const UI = preload("res://scripts/presentation/card_ui.gd")
const Lettering = preload("res://scripts/presentation/lettering.gd")
const River = preload("res://scripts/presentation/river_ui.gd")
const PAPER := River.PAPER
const GOLD := River.GOLD
const JADE := River.MINT
const MIST := River.MUTED
const INK := River.INK
const LINE := Color("816043")
const SHADES := {"partner":"215056","spell":"283e60","weapon":"714333","armor":"544235","accessory":"473454"}

static func panel(frame: PanelContainer, pad := 12, bg := Color("0d202bf9")) -> void:
	frame.add_theme_stylebox_override("panel",River.sheet(pad,bg))

static func button(control: Button, size := 18) -> void:
	control.add_theme_font_size_override("font_size",size)
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for mode: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var picked := mode in ["pressed","hover_pressed"]
		var hover := mode in ["hover","hover_pressed"]
		var text := JADE if picked else GOLD if hover else PAPER
		var fill := Color("314f4b") if picked else Color("364952") if hover else River.SOFT
		var style := River.box(fill, 10, 5, 4)
		if picked:
			style.border_color = Color("91b6a7")
			style.set_border_width_all(1)
		if mode == "focus":
			style = River.ring(10)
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

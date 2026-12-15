extends RefCounted
## One hierarchy for controls over paintings, opaque sheets and primary actions.
const PAPER := Color("e4dfcf")
const MUTED := Color("b0bdbb")
const INK := Color("111e27")
const MINT := Color("a4d7c5")
const GOLD := Color("deb983")
const PANEL := Color("101e29ed")
const SOFT := Color("293d48db")
const GLASS := Color("11232ee8")

static func box(bg: Color, radius: int, x: int, y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = x
	s.content_margin_right = x
	s.content_margin_top = y
	s.content_margin_bottom = y
	return s

static func sheet(pad: int, fill := PANEL, radius := 20) -> StyleBoxFlat:
	var s := box(fill, radius, pad, pad)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0,4)
	s.shadow_color = Color("070f1740")
	return s

static func ring(radius: int = 12) -> StyleBoxFlat:
	var s := box(Color.TRANSPARENT,radius,0,0)
	s.set_border_width_all(2)
	s.border_color = Color("edc48b")
	s.set_expand_margin_all(2)
	return s

static func theme(t: Theme) -> void:
	t.set_stylebox("normal", "Button", box(SOFT, 11, 12, 9))
	t.set_stylebox("hover", "Button", box(Color("395563"), 11, 12, 9))
	t.set_stylebox("pressed", "Button", box(Color("30524e"), 11, 12, 9))
	t.set_stylebox("disabled", "Button", box(Color("1a2a33"), 11, 12, 9))
	t.set_stylebox("focus", "Button", ring())
	t.set_color("font_color","Button",PAPER)
	t.set_color("font_hover_color","Button",Color("f3d8ab"))
	t.set_color("font_pressed_color","Button",MINT)
	t.set_color("font_disabled_color","Button",Color("899aa0"))
	t.set_stylebox("panel", "TooltipPanel", sheet(11))
	t.set_stylebox("panel", "PopupMenu", sheet(9))
	t.set_stylebox("normal", "LineEdit", box(Color("09171f"), 11, 12, 9))
	t.set_stylebox("focus", "LineEdit", ring())
	t.set_stylebox("separator", "HSeparator", box(Color("bbcccf26"), 1, 0, 1))

static func action(b: Button, primary: bool, points: int, padding := 18) -> void:
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", points)
	var fills := [GOLD,Color("eaca98"),Color("cba374")] if primary else [GLASS,Color("314956"),Color("263a48")]
	for i in 3:
		var mode: String = ["normal","hover","pressed"][i]
		b.add_theme_stylebox_override(mode, box(fills[i],14,padding,7))
		var suffix := "" if i == 0 else "_" + mode
		b.add_theme_color_override("font"+suffix+"_color", INK if primary else PAPER)
	b.add_theme_color_override("font_focus_color",INK if primary else PAPER)
	b.add_theme_stylebox_override("focus",ring(14))

static func toolbar(row: HBoxContainer) -> void:
	row.add_theme_constant_override("separation", 2)
	for button in row.get_children():
		if button is Button:
			button.custom_minimum_size.y = 48
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.add_theme_stylebox_override("normal",box(Color.TRANSPARENT,10,15,6))
			button.add_theme_stylebox_override("hover",box(Color("355461ba"),10,15,6))
			button.add_theme_stylebox_override("pressed",box(Color("467067ca"),10,15,6))

static func backdrop(picture: TextureRect, chapter: int) -> void:
	var grade := ShaderMaterial.new()
	grade.shader = preload("res://scripts/presentation/river_paint.gdshader")
	grade.set_shader_parameter("chroma", [0.69,0.59,0.51,0.55][chapter])
	picture.material = grade

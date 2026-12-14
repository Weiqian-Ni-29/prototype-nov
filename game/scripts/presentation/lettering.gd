extends RefCounted
## The painted words are fixed titles. All live copy uses scalable fonts.
const WRITING = preload("res://assets/fonts/LXGWWenKai-Medium.ttf")
const BRUSH = preload("res://assets/fonts/MaShanZheng-Regular.ttf")
const NUMBERS = preload("res://assets/fonts/NotoSansSC.ttf")
const TITLE = preload("res://assets/atlas/lettering.png")
const DISTRICTS = preload("res://assets/atlas/districts.png")
const STROKES = preload("res://assets/atlas/ink.png")
const CHAPTER_ROWS := [Rect2(38,21,1188,299),Rect2(38,333,1188,299),Rect2(38,644,1188,299),Rect2(38,947,1188,299)]
const SWATCHES := [Rect2(12,64,1658,215),Rect2(12,370,1658,215),Rect2(12,678,1658,215)]
enum Paint { GOLD, INK, RED }

static func install(theme: Theme) -> void:
	var body := FontVariation.new()
	body.base_font = WRITING
	body.variation_embolden = 0.32
	body.fallbacks = [NUMBERS]
	theme.default_font = body
	theme.default_font_size = 19
	var brush := FontVariation.new()
	brush.base_font = BRUSH
	brush.fallbacks = [body]
	theme.set_type_variation("BrushHeading", "Label")
	theme.set_font("font","BrushHeading",brush)
	theme.set_type_variation("BrushButton","Button")
	theme.set_font("font","BrushButton",brush)
	var digits := FontVariation.new()
	digits.base_font = NUMBERS
	digits.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 620.0}
	theme.set_type_variation("CombatDigits","Label")
	theme.set_font("font","CombatDigits",digits)

static func title(parent: Container, text: String, chapter: int = -1) -> TextureRect:
	var label := TextureRect.new()
	label.name = "PaintedTitle"
	label.accessibility_name = text
	label.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if chapter < 0:
		label.texture = TITLE
		label.custom_minimum_size = Vector2(0,152)
	else:
		var region := AtlasTexture.new()
		region.atlas = DISTRICTS
		region.region = CHAPTER_ROWS[chapter]
		region.filter_clip = true
		label.texture = region
		label.custom_minimum_size = Vector2(247,62)
		label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(label)
	return label

static func stroke(button: Button, paint: Paint, points: int) -> void:
	button.theme_type_variation = &"BrushButton"
	button.add_theme_font_size_override("font_size",points)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var dark := Color("251914")
	var paper := Color("fff2d3")
	for state in ["normal","hover","pressed"]:
		var index := paint
		if state == "hover":
			index = Paint.GOLD if paint != Paint.GOLD else Paint.RED
		elif state == "pressed":
			index = Paint.INK if paint == Paint.RED else Paint.RED
		var style := StyleBoxTexture.new()
		style.texture = STROKES
		style.region_rect = SWATCHES[index]
		style.content_margin_left = 24
		style.content_margin_right = 24
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		button.add_theme_stylebox_override(state,style)
		var color := dark if index == Paint.GOLD else paper
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color", color)
		if state == "normal":
			button.add_theme_color_override("font_focus_color",color)

extends RefCounted

const Cards = preload("res://scripts/domain/card_catalog.gd")
const Marks = preload("res://scripts/presentation/card_marks.gd")
const InventoryPage = preload("res://scripts/presentation/inventory_page.gd")
const PieceMotion = preload("res://scripts/presentation/piece_motion.gd")
const SHIELD = preload("res://assets/ui/shield-badge.svg")
const BOW = preload("res://assets/ui/chess-bow.svg")
const CARD_FRAME = preload("res://assets/ui/card-art/frame.png")
const GOLD = Color("dec38e")
const INK = Color("e9e5dc")
const MUTED = Color("b8c1cf")
const GREEN = Color("aad5b6")
const ORANGE = Color("efb58f")
const MARK_INK := {
	"近战": Color("ffda95"), "远程": Color("9ee8ff"), "法攻": Color("ffab8f"),
	"治疗": Color("87edba"), "防护": Color("abd1ff"), "支援": Color("8be3d4"),
	"位移": Color("d9c0ff"), "防具": Color("bdd5fa"), "饰品": Color("f4c3f7"),
}

static func box(bg: Color, border: Color, margin: int = 6, radius: int = 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style

static func label(parent: Node, text: String, size: int = 16, color: Color = INK, wrap: bool = false) -> Label:
	var value := Label.new()
	if size >= 21:
		value.theme_type_variation = &"BrushHeading"
	value.text = text
	value.add_theme_font_size_override("font_size", size)
	value.add_theme_color_override("font_color", color)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(value)
	return value

static func cost_badge(parent: Node, cost: int) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.name = "CardCost"
	badge.custom_minimum_size = Vector2(28, 26)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", box(Color("2a364b"), Color("717e94"), 2, 5))
	parent.add_child(badge)
	var caption := label(badge, str(cost), 16, Color("d6efea"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return badge

static func button(parent: Node, text: String, action: Callable) -> Button:
	var value := Button.new()
	value.text = text
	value.custom_minimum_size.y = 39
	value.pressed.connect(action)
	parent.add_child(value)
	return value

static func accent(button: Button) -> void:
	button.add_theme_stylebox_override("normal", box(Color("dac18c"), GOLD, 8))
	button.add_theme_stylebox_override("hover", box(Color("efd6a1"), GOLD, 8))
	button.add_theme_stylebox_override("pressed", box(Color("bc9f65"), GOLD, 8))
	for role in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(role, Color("202630"))

static func panel(parent: Node, color: Color = Color("202b3b"), border: Color = Color("596a80")) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", box(color, border, 9))
	parent.add_child(frame)
	var content := VBoxContainer.new()
	frame.add_child(content)
	return content

static func scroll(parent: Container) -> ScrollContainer:
	var result := ScrollContainer.new()
	result.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.size_flags_vertical = Control.SIZE_EXPAND_FILL
	result.follow_focus = true
	parent.add_child(result)
	return result

static func art(parent: Node, entry: Dictionary, minimum: Vector2, full_portrait: bool = false) -> TextureRect:
	var texture: Texture2D
	var story_portrait: String = entry.get("story_portrait", "")
	if not story_portrait.is_empty():
		var path := "res://assets/portraits/harvest/%s.png" % story_portrait
		if ResourceLoader.exists(path, "Texture2D"):
			texture = load(path) as Texture2D
	var portrait: String = entry.get("portrait", "")
	if portrait == "hero" and not full_portrait:
		texture = PieceMotion.courier_portrait()
	elif not portrait.is_empty():
		var path := "res://assets/portraits/%s.png" % portrait
		if ResourceLoader.exists(path, "Texture2D"):
			var original := load(path) as Texture2D
			texture = original
			if not full_portrait:
				var cropped := AtlasTexture.new()
				cropped.atlas = original
				var size := original.get_size()
				cropped.region = Rect2(size.x * 0.17, 0, size.x * 0.66, size.y * 0.64)
				cropped.filter_clip = true
				texture = cropped
	var enemy: String = entry.get("enemy_art", "")
	if texture == null and not enemy.is_empty():
		var art_path := "res://assets/portraits/enemies/%s.png" % enemy
		if ResourceLoader.exists(art_path, "Texture2D"):
			texture = load(art_path) as Texture2D
	var icon: String = entry.get("icon", "")
	var illustration: String = entry.get("art", icon)
	if texture == null and not illustration.is_empty():
		var path := "res://assets/ui/card-art/%s.webp" % illustration
		if ResourceLoader.exists(path, "Texture2D"):
			texture = load(path) as Texture2D
	if texture == null:
		texture = SHIELD if icon == "shield" else BOW if icon == "chess_bow" else InventoryPage.icon(icon)
	var image := InventoryPage.item_image(texture)
	image.custom_minimum_size = minimum
	if not story_portrait.is_empty():
		image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(image)
	return image

static func card_art(parent: Control, card: Dictionary, minimum := Vector2.ZERO) -> TextureRect:
	var image := art(parent, card, minimum)
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.clip_contents = true
	if card.kind == "partner" and image.texture is AtlasTexture:
		image.resized.connect(_fit_card_portrait.bind(image))
	return image

static func _fit_card_portrait(image: TextureRect) -> void:
	# Keep the head in the frame, below the cost and range strip. Only the
	# per-card AtlasTexture changes, never the shared portrait resource.
	if image.size.x <= 0 or image.size.y <= 0:
		return
	var crop := image.texture as AtlasTexture
	var source := crop.atlas.get_size()
	var aspect := image.size.aspect()
	var width := clampf(source.y * 0.36 * aspect, source.x * 0.45, source.x)
	crop.region = Rect2((source.x - width) * 0.5, 0, width, minf(source.y, width / aspect))

static func frame(parent: Control) -> void:
	var border := NinePatchRect.new()
	border.texture = CARD_FRAME
	border.draw_center = false
	border.patch_margin_left = 9
	border.patch_margin_right = 9
	border.patch_margin_top = 9
	border.patch_margin_bottom = 9
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(border)
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.set_offset(SIDE_LEFT, 1)
	border.set_offset(SIDE_TOP, 1)
	border.set_offset(SIDE_RIGHT, -1)
	border.set_offset(SIDE_BOTTOM, -1)

static func attack_tag(parent: Node, entry: Dictionary, font_size: int = 12) -> PanelContainer:
	var ranged := Cards.is_ranged(entry)
	var ink := Color("acdce6") if ranged else Color("f0cda2")
	var tag := PanelContainer.new()
	tag.name = "AttackType"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := box(Color("253c42") if ranged else Color("493729"),
		Color("517783") if ranged else Color("82654b"), 0, 3)
	style.content_margin_left = 3
	style.content_margin_right = 3
	tag.add_theme_stylebox_override("panel", style)
	parent.add_child(tag)
	var caption := label(tag, Cards.attack_type(entry), font_size, ink)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return tag

static func card_tag(parent: Control, card: Dictionary, pt: int = 14, inset: int = 6) -> HBoxContainer:
	var band := HBoxContainer.new()
	band.name = "CardTag"
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_theme_constant_override("separation", 0)
	parent.add_child(band)
	var role := Marks.role(card)
	var scope := Marks.scope(card)
	var accent: Color = MARK_INK.get(role, GOLD)
	for text in [role, scope]:
		if text.is_empty():
			continue
		var primary: bool = text == role
		var tag := PanelContainer.new()
		tag.name = "AttackType" if primary else "CardScope"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := Color("081923").lerp(accent, 0.14 if primary else 0.0)
		var style := box(bg, accent.darkened(0.33), 0, 3)
		style.content_margin_left = roundf(pt * 0.28)
		style.content_margin_right = style.content_margin_left
		style.content_margin_top = roundf(pt * 0.08)
		style.content_margin_bottom = style.content_margin_top
		if not scope.is_empty():
			style.set_corner_radius(CORNER_TOP_RIGHT if primary else CORNER_TOP_LEFT, 0)
			style.set_corner_radius(CORNER_BOTTOM_RIGHT if primary else CORNER_BOTTOM_LEFT, 0)
			if not primary:
				style.border_width_left = 0
		tag.add_theme_stylebox_override("panel", style)
		band.add_child(tag)
		label(tag, text, pt, accent if primary else Color("fff1cf"))
	band.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, inset)
	band.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return band

static func card_effect(parent: Control, card: Dictionary, pt: int = 14) -> Label:
	var extra := Marks.condition(card)
	var text := Marks.effect(card) + ("\n" + extra if not extra.is_empty() else "")
	var effect := label(parent, text, pt, Color("ffedc8"))
	effect.name = "CardEffect"
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	effect.add_theme_constant_override("line_spacing", 0)
	if card.has("self_damage"):
		effect.add_theme_color_override("font_color", Color("ffb49c"))
	return effect

static func card_stats(parent: Control, card: Dictionary, pt: int = 15) -> void:
	if card.kind != "partner":
		return
	var stats := label(parent, Cards.stats(card), pt, Color("ffefce"))
	stats.add_theme_color_override("font_outline_color", Color("08151e"))
	stats.add_theme_constant_override("outline_size", maxi(3, pt / 4))
	stats.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 7)

static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func button_body(button: Control, content: Control, margin: float = 5.0) -> void:
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = margin
	content.offset_top = margin
	content.offset_right = -margin
	content.offset_bottom = -margin

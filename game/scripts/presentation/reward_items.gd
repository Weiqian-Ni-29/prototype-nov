extends HBoxContainer

const CardUI = preload("res://scripts/presentation/card_ui.gd")
const Art = preload("res://scripts/presentation/card_style.gd")
const Table = preload("res://scripts/presentation/card_table.gd")
const GOLD = Color("dec38e")
const INK = Color("e9e5dc")
const MUTED = Color("abb4c3")

var details: VBoxContainer
var detail_scroll: ScrollContainer
var card_receipt := false
var quiet := false

func setup(items: Array[Dictionary], detail_title: String = "物品详情", cards := false, reduced := false) -> void:
	name = "RewardItems"
	card_receipt = cards
	quiet = reduced
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 18)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.05
	add_child(left)
	var heading := _label(left, "本次获得", 16, MUTED)
	if cards:
		var total := 0
		for entry in items:
			total += int(entry.count)
		heading.text = "本次获得   %d 张" % total
		Art.title(heading, 19)
	var list := _scroll_column(left)
	list.add_theme_constant_override("separation", 8)

	add_child(VSeparator.new())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	var caption := _label(right, detail_title, 16, MUTED)
	var frame := PanelContainer.new()
	if cards:
		Art.title(caption, 19)
		Art.panel(frame, 12, Color("081721"))
	else:
		frame.add_theme_stylebox_override("panel", _style(Color("1e242f"), Color("535c6c"), 12))
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(frame)
	details = _scroll_column(frame)
	detail_scroll = details.get_parent()
	details.name = "RewardDetails"
	details.add_theme_constant_override("separation", 8)

	var group := ButtonGroup.new()
	var first: Button
	for item in items:
		var button := _row(item, group)
		list.add_child(button)
		if first == null:
			first = button
	if first != null:
		first.set_pressed_no_signal(true)
		_select(items[0])

func _row(item: Dictionary, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 69
	button.toggle_mode = true
	button.button_group = group
	button.accessibility_name = "%s ×%d" % [item.title, item.count]
	if card_receipt:
		Art.button(button)
	else:
		button.add_theme_stylebox_override("normal", _style(Color("2e3643"), Color("586273")))
		button.add_theme_stylebox_override("hover", _style(Color("3a4250"), Color("abb4c3")))
		button.add_theme_stylebox_override("pressed", _style(Color("3d4450"), GOLD))
		button.add_theme_stylebox_override("hover_pressed", _style(Color("3d4450"), GOLD))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_top = 7
	row.offset_right = -12
	row.offset_bottom = -7
	var image := CardUI.art(row, item, Vector2(52, 0))
	if card_receipt:
		image.custom_minimum_size.x = 82
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.clip_contents = true
	var caption := VBoxContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	caption.add_theme_constant_override("separation", 1)
	row.add_child(caption)
	_label(caption, item.title, 18, INK)
	var kind := "%d 费   ·   %s" % [item.cost, item.category] if card_receipt else str(item.category)
	if card_receipt:
		kind = "%d 费 · %s" % [item.cost, CardUI.Marks.summary(item)]
		button.accessibility_description = CardUI.Marks.description(item)
	elif item.has("card"):
		kind = CardUI.Marks.summary(item.card)
		button.accessibility_description = CardUI.Marks.description(item.card)
	_label(caption, kind, 14, Art.JADE if card_receipt else MUTED)
	var quantity := _label(row, "×%d" % item.count, 17, GOLD)
	quantity.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.pressed.connect(_select.bind(item))
	return button

func _select(item: Dictionary) -> void:
	var switching := details.get_child_count() > 0
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	detail_scroll.scroll_vertical = 0
	if card_receipt:
		_show_card(item, switching and not quiet)
		var effect := _label(details, item.effect, 18, Art.PAPER)
		effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		CardUI.art(details, item, Vector2(0, 108)).name = "RewardIllustration"
		_label(details, item.title, 21, GOLD)
		if item.has("card"):
			_label(details, CardUI.Marks.summary(item.card), 16, Art.JADE)
		_label(details, item.effect, 16, INK)
	if not item.story.is_empty():
		details.add_child(HSeparator.new())
		_label(details, item.story, 15, MUTED)

func _show_card(item: Dictionary, turn: bool) -> void:
	var mount := Control.new()
	mount.name = "RewardIllustration"
	mount.custom_minimum_size.y = 286
	mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mount.accessibility_name = "%s，%d 费" % [item.title, item.cost]
	details.add_child(mount)
	var table := Table.new()
	mount.add_child(table)
	table.setup()
	var card := table.add_leaf(0, item, "unseal")
	var pose := func(progress: float):
		table.pose(0, table.size * 0.5, minf(195, table.size.x * 0.91), 0, progress)
	table.resized.connect(func(): pose.call(card.progress))
	pose.call(0.0 if turn else 1.0)
	if turn:
		table.create_tween().tween_method(pose, 0.0, 1.0, 0.32)

func _scroll_column(parent: Container) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column

func _label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _style(background: Color, border: Color, margin: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.set_content_margin_all(margin)
	return style

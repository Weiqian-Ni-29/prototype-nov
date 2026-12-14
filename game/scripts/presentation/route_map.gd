extends Control
## The same painted chart is used for departure, navigation and the three forks.
const Journey = preload("res://scripts/domain/journey.gd")
const GOLD := Color("ffdb89")
const PAPER := Color("fff1cf")
const NIGHT := Color("0c1523")
const HERE := Color("91f8e2")
const DIM := Color("c1cdd6")
const LANDMARKS := {0: "砂港", 2: "港闸", 6: "医院", 10: "议事厅", 13: "借光钟"}
# Coordinates on the 1672 × 941 paintings. First 14 follow story order.
# The last three are the lower alternatives at the first, fifth and ninth stops.
const POINTS := {
	"old_port": [
		Vector2(160, 775), Vector2(175, 553), Vector2(378, 525), Vector2(477, 538),
		Vector2(560, 507), Vector2(639, 335), Vector2(822, 423), Vector2(918, 452),
		Vector2(998, 446), Vector2(1073, 240), Vector2(1245, 365), Vector2(1328, 349),
		Vector2(1420, 291), Vector2(1487, 188),
		Vector2(388, 725), Vector2(751, 608), Vector2(1168, 541)],
	"tide": [
		Vector2(137, 780), Vector2(175, 558), Vector2(440, 519), Vector2(518, 546),
		Vector2(602, 516), Vector2(650, 322), Vector2(853, 428), Vector2(935, 495),
		Vector2(1008, 471), Vector2(1072, 284), Vector2(1212, 493), Vector2(1316, 438),
		Vector2(1414, 316), Vector2(1490, 191),
		Vector2(396, 740), Vector2(781, 625), Vector2(1141, 646)],
	"kiln": [
		Vector2(170, 785), Vector2(168, 518), Vector2(416, 551), Vector2(506, 550),
		Vector2(583, 516), Vector2(663, 323), Vector2(847, 476), Vector2(916, 529),
		Vector2(994, 455), Vector2(1054, 255), Vector2(1210, 394), Vector2(1318, 369),
		Vector2(1406, 298), Vector2(1501, 185),
		Vector2(413, 733), Vector2(758, 655), Vector2(1182, 555)],
}

var game: Node
var picking_map: bool
var journey: Dictionary
var step := -1
var map_id: String
var options: Array = []
var selected: String
var buttons: Array[Button] = []
var pins: Array[Button] = []
var confirm: Button
var artwork: Texture2D
var shade: GradientTexture2D

func setup(host: Node, departure: bool) -> void:
	game = host
	name = "RouteMap"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picking_map = departure
	if picking_map:
		map_id = game.chosen_map
		options = Journey.MAPS.keys()
		selected = map_id
	else:
		var data: Dictionary = game.run.data
		journey = data.journey
		map_id = Journey.map_id(journey)
		step = int(journey.step)
		if Journey.at_fork(step) and Journey.can_advance(data, step):
			options = Journey.roads(journey, Journey.chapter_index(step))
			selected = journey.route[step + 1]
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.23, 0.68, 0.9, 1.0])
	gradient.colors = PackedColorArray([Color("080f1de8"), Color("08101d38"), Color("08101d2a"), Color("09111e"), Color("080f1d")])
	shade = GradientTexture2D.new()
	shade.gradient = gradient
	shade.fill_to = Vector2(0, 1)
	_header()
	_footer()
	if not picking_map and not options.is_empty():
		for id in options:
			var pin: Button = game._button(self, Journey.STATIONS[id][0], _select.bind(id))
			pin.name = "Pin_" + id
			pin.custom_minimum_size = Vector2(126, 44)
			pin.tooltip_text = Journey.SIGNPOSTS[Journey.STATIONS[id][1]]
			pins.append(pin)
		resized.connect(_place_pins)
		_place_pins()
	_select(selected)
	if not options.is_empty():
		confirm.grab_focus()

func _header() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(114, 32)
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	var title := "选择地图" if picking_map else ("选择下一站" if not options.is_empty() else "旅途地图")
	_label(box, title, 39, PAPER)
	var detail := "三章 · 十四段旅途 · 每章有一次岔路选择"
	if not picking_map:
		var guidance: String = Journey.ENCOUNTERS[journey.route[step]][0]
		if not options.is_empty():
			guidance = "两条路在%s会合，确认后不能折返" % LANDMARKS[step + 2]
		detail = "%s   /   第 %d 段   ·   %s" % [Journey.MAPS[map_id].title, step + 1, guidance]
	_label(box, detail, 17, GOLD)
	var back: Button = game._button(self, "返回主菜单" if picking_map else "返回旅途", game._close_modal)
	back.name = "MapBack"
	back.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	back.offset_left = -190
	back.offset_right = -45
	back.offset_top = 42
	back.offset_bottom = 90
	_style_button(back, false)
	if options.is_empty():
		back.grab_focus()

func _footer() -> void:
	var bar := HBoxContainer.new()
	add_child(bar)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 49
	bar.offset_right = -49
	bar.offset_top = -134
	bar.offset_bottom = -36
	bar.add_theme_constant_override("separation", 18)
	if options.is_empty():
		var info := VBoxContainer.new()
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(info)
		var message := "本段结算后，选择下一站"
		if game.run.data.status != "exploring":
			message = "本次远征已结束"
		elif step == Journey.STOPS - 1:
			message = "已抵达借光钟"
		elif not Journey.at_fork(step):
			message = "下一站    " + Journey.ENCOUNTERS[journey.route[step + 1]][0]
		_label(info, message, 26, PAPER)
		_label(info, "青色光环标记当前位置，金色实线记录走过的路。", 17, DIM)
		return
	for id in options:
		var button: Button = game._button(bar, "", _select.bind(id))
		button.name = "MapOption_" + id
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		row.add_theme_constant_override("separation", 18)
		var title: String
		var hint: String
		if picking_map:
			title = Journey.MAPS[id].title
			hint = Journey.MAPS[id].hint
			var thumb := TextureRect.new()
			thumb.custom_minimum_size.x = 94
			thumb.texture = game._story_texture("map_" + id)
			thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(thumb)
		else:
			title = Journey.STATIONS[id][0]
			hint = Journey.SIGNPOSTS[Journey.STATIONS[id][1]]
			var index := _label(row, "  0%d" % (buttons.size() + 1), 29, GOLD)
			index.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var text := VBoxContainer.new()
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(text)
		_label(text, title, 24, PAPER)
		_label(text, hint, 16, DIM)
		button.accessibility_name = title + "，" + hint
		buttons.append(button)
	confirm = game._button(bar, "确认地图  →", _confirm)
	confirm.name = "MapConfirm"
	confirm.custom_minimum_size.x = 245
	confirm.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	confirm.add_theme_font_size_override("font_size", 23)
	for state in ["normal", "hover", "pressed"]:
		var color := Color("e9c58b") if state == "normal" else PAPER
		confirm.add_theme_stylebox_override(state, game._style(color, PAPER, 6))
		confirm.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", NIGHT)
	confirm.add_theme_color_override("font_focus_color", NIGHT)
	confirm.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _input(event: InputEvent) -> void:
	if options.is_empty():
		return
	var direction := int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left"))
	if direction != 0:
		get_viewport().set_input_as_handled()
		_select(options[posmod(options.find(selected) + direction, options.size())])
		confirm.grab_focus()

func _label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var label: Label = game._text(parent, text, font_size, color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return label

func _style_button(button: Button, active: bool) -> void:
	var fill := Color("3d3940f8") if active else Color("101c2bf5")
	var style: StyleBoxFlat = game._style(fill, GOLD if active else Color("677282"), 6)
	style.set_border_width_all(2 if active else 1)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", game._style(Color("314357"), GOLD, 6))
	var focus: StyleBoxFlat = game._style(Color.TRANSPARENT, Color(HERE, 0.8), 6)
	focus.set_expand_margin_all(3)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", GOLD if active else PAPER)

func _select(id: String) -> void:
	selected = id
	if picking_map:
		map_id = selected
	elif not options.is_empty():
		confirm.text = "前往%s  →" % Journey.STATIONS[id][0]
	for index in options.size():
		var active: bool = options[index] == selected
		_style_button(buttons[index], active)
		if not pins.is_empty():
			_style_button(pins[index], active)
	if artwork == null or picking_map:
		artwork = game._story_texture("map_" + map_id)
	queue_redraw()

func _confirm() -> void:
	if picking_map:
		game._begin_opening_story(selected)
	else:
		game._advance_journey(step, selected)

func _place_pins() -> void:
	for index in pins.size():
		var pin := pins[index]
		pin.size = pin.get_combined_minimum_size()
		pin.position = _point(_branch_point(step, index)) - pin.size * 0.5

func _branch_point(fork: int, branch: int) -> int:
	return fork + 1 if branch == 0 else Journey.STOPS + Journey.chapter_index(fork)

func _picture() -> Rect2:
	# Keep the clock face and the pier visible above the controls on wide screens.
	var canvas := Vector2(minf(size.x, size.y * 1.95), size.y * 0.9)
	return Rect2(Vector2((size.x - canvas.x) * 0.5, 0), canvas)

func _point(index: int) -> Vector2:
	var frame := _picture()
	return frame.position + frame.size * (POINTS[map_id][index] / Vector2(1672, 941))

func _draw() -> void:
	if artwork == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	draw_texture_rect(artwork, _picture(), false)
	draw_texture_rect(shade, Rect2(Vector2.ZERO, size), false)
	_compass(Vector2(72, 78))
	var visited := {}
	var current_pin := step
	for i in Journey.STOPS - 1:
		if Journey.at_fork(i - 1):
			continue
		if Journey.at_fork(i):
			var chapter := Journey.chapter_index(i)
			var forks: Array = Journey.MAPS[map_id].roads[chapter] if picking_map else Journey.roads(journey, chapter)
			for branch in 2:
				var point := _branch_point(i, branch)
				if step > i and journey.route[i + 1] != forks[branch]:
					continue
				var active: bool = (i == step and selected == forks[branch])
				_segment(i, point, step > i, active)
				_segment(point, i + 2, step > i + 1, active)
				if i != step or pins.is_empty():
					_marker(point, step == i + 1, step > i + 1)
				if step >= i + 1:
					visited[point] = forks[branch]
					if step == i + 1:
						current_pin = point
		else:
			_segment(i, i + 1, i < step, false)
	for i in Journey.STOPS:
		if Journey.at_fork(i - 1):
			continue
		_marker(i, step == i or (picking_map and i == 0), i < step)
		if LANDMARKS.has(i):
			_caption(_point(i), LANDMARKS[i], i != 0, i == step)
	for point in visited:
		_caption(_point(point), Journey.STATIONS[visited[point]][0], point >= Journey.STOPS, point == current_pin)
	if step >= 0 and not LANDMARKS.has(step) and not visited.has(current_pin):
		_caption(_point(step), "当前位置", false, true)

func _segment(start: int, end: int, travelled: bool, preview: bool) -> void:
	var a := _point(start)
	var b := _point(end)
	var direction := a.direction_to(b)
	var distance := a.distance_to(b)
	var color := GOLD if travelled or preview else Color("ffedc8d9")
	draw_line(a, b, Color("090f1dd9"), 7.0, true)
	if travelled or preview:
		draw_line(a, b, color, 3.5, true)
	else:
		var count := maxi(2, roundi(distance / 16))
		for i in count:
			draw_line(a.lerp(b, float(i) / count), a.lerp(b, (i + 0.52) / count), color, 2.5, true)
	if distance > 100:
		var center := a.lerp(b, 0.5)
		var wing := direction.orthogonal() * 5.0
		var arrow := PackedVector2Array([center + wing - direction * 4.0, center + direction * 4.0, center - wing - direction * 4.0])
		draw_polyline(arrow, NIGHT, 6.0, true)
		draw_polyline(arrow, color, 3.0, true)

func _marker(index: int, current: bool, travelled: bool) -> void:
	var p := _point(index)
	var large := LANDMARKS.has(index) or current
	var color := HERE if current else GOLD if travelled else PAPER
	var radius := 13.0 if large else 7.0
	if current:
		for i in 6:
			draw_circle(p, 36.0 - i * 3, Color(HERE, 0.08), true, -1, true)
		draw_arc(p, 21, 0, TAU, 48, HERE, 2, true)
	draw_circle(p, radius + 2, NIGHT, true, -1, true)
	draw_arc(p, radius, 0, TAU, 42, color, 2.5, true)
	if large or travelled:
		_diamond(p, 7.5 if large else 4.0, color)

func _caption(point: Vector2, text: String, below: bool, active: bool) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 30
	var center := point + Vector2(0.0, 43.0 if below else -43.0)
	var rect := Rect2(center - Vector2(width * 0.5, 17), Vector2(width, 34))
	draw_rect(rect, Color("101a29f5"))
	draw_rect(rect, HERE if active else Color("ac996c"), false, 1)
	draw_string(font, rect.position + Vector2(0, 24), text, HORIZONTAL_ALIGNMENT_CENTER, width, 18, HERE if active else PAPER)

func _compass(center: Vector2) -> void:
	draw_arc(center, 26.0, 0, TAU, 56, Color(GOLD, 0.7), 1.4, true)
	for i in 8:
		var axis := Vector2.UP.rotated(i * PI / 4)
		var length := 36.0 if i % 2 == 0 else 21.0
		var tip := center + axis * length
		var wing := axis.orthogonal() * 6
		draw_colored_polygon(PackedVector2Array([center, tip, center + wing]), GOLD)
		draw_colored_polygon(PackedVector2Array([center, tip, center - wing]), Color("a37c4d"))
	_diamond(center, 6, NIGHT)

func _diamond(center: Vector2, radius: float, color: Color) -> void:
	var dx := Vector2.RIGHT * radius
	var dy := Vector2.DOWN * radius
	draw_colored_polygon(PackedVector2Array([center - dx, center - dy, center + dx, center + dy]), color)

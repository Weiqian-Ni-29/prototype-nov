extends Control
## A pan-and-zoom viewport onto one district. HUD is in screen space, everything
## else (including the positional sound sources) shares the chart transform.
const Journey = preload("res://scripts/domain/journey.gd")
const Trail = preload("res://scripts/presentation/atlas_trail.gd")
const Weather = preload("res://scripts/presentation/atlas_weather.gd")
const Shutter = preload("res://scripts/presentation/stage_shutter.gd")
const Diorama = preload("res://scripts/presentation/atlas_diorama.gd")
const Lettering = preload("res://scripts/presentation/lettering.gd")
const PAPER := Color("fff2d6")
const GOLD := Color("ffcf79")
const INK := Color("0b2130")
const PAINTING := Vector2(1672,941)
const MOODS := ["涨潮前，先穿过鲸口闸。", "沿着水声，向悬崖上的温室走。", "秤的一头是金子，另一头是整座城。", "云海之上，只剩最后一次投递。"]

var game: Node
var departure: bool
var step := 0
var chapter: int
var local_step: int
var chapter_size: int
var district: Dictionary
var following := false
var can_go := false
var next_chapter := false
var options: Array = []
var selected := ""
var choosing := false
var world: Node2D
var diorama: Diorama
var trail: Trail
var weather: Weather
var pins := {}
var controls: Array[Button] = []
var confirm: Button
var detail: Label
var overview: Button
var scenic_button: Button
var scenic := false
var hud: Array[Control] = []
var saved_view: Vector3
var zoom := 1.0
var extent := PAINTING
var center := PAINTING*0.5
var target_zoom := 1.0
var target_center := PAINTING*0.5
var tail: Array
var dragging := false
var down := Vector2.ZERO
var moved := false
var destination: String

func setup(host: Node, intro: bool) -> void:
	game = host
	departure = intro
	name = "RouteMap"
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	var journey: Dictionary = {} if departure else game.run.data.journey
	var width := Journey.span(journey)
	step = 0 if departure else int(journey.step)
	chapter = Journey.chapter_index(step, journey)
	local_step = step % width
	chapter_size = width - 2 if chapter == 3 else width
	tail = Journey.chapter_tail(chapter, width)
	district = Journey.district(step, journey)
	can_go = not departure and Journey.can_advance(game.run.data, step)
	choosing = can_go and Journey.at_fork(step, journey)
	next_chapter = can_go and Journey.crosses_chapter(step, journey)
	var branch := 0
	if chapter < 3:
		options = district.roads if departure else Journey.roads(journey, chapter)
		branch = 0 if departure else maxi(0, options.find(journey.route[chapter*width+1]))
		selected = options[branch]
	diorama = Diorama.new()
	add_child(diorama)
	diorama.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world = Node2D.new()
	world.name = "District"
	world.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(world)
	weather = Weather.new()
	weather.diorama = true
	world.add_child(weather)
	weather.setup(chapter, game.reduce_chess_movement)
	trail = Trail.new()
	trail.z_index = 1
	world.add_child(trail)
	trail.setup(chapter, local_step, branch, weather, game.reduce_chess_movement, width)
	extent = PAINTING * trail.units
	weather.scale = Vector2.ONE * trail.units
	diorama.setup(chapter, trail, weather, game.reduce_chess_movement)
	var profile: Dictionary = game.departure_draft if departure else game.run.data.get("traveler",{})
	diorama.dress(diorama.walker,int(profile.get("coat",0)))
	_shade()
	_header()
	_footer()
	_make_pins()
	if choosing:
		_preview(branch, false)
	else:
		destination = _stop_title(trail.current_point)
		if can_go:
			destination = Journey.district(step + 1, journey).name if next_chapter else _stop_title(trail.next_stop())
		var arriving: bool = local_step == 0 and step > 0 and Journey.current(game.run.data).is_empty() and game.run.data.status == "exploring"
		if departure:
			confirm.text = "出发  →"
		elif can_go:
			confirm.text = "前往" + destination + "  →"
		elif arriving:
			confirm.text = "进入" + destination + "  →"
		else:
			confirm.text = "回到现场  →"
		detail.text = MOODS[chapter] if departure or can_go or arriving else "本站结算后才能前进。" if game.run.data.status == "exploring" else "旅途已经结束。"
	confirm.grab_focus()
	resized.connect(_resize_chart)
	_resize_chart()
	_locate()
	zoom = target_zoom
	center = target_center
	_transform_chart()

func _stop_title(index: int) -> String:
	if chapter < 3 and index == 0:
		return district.landmarks[0]
	if chapter < 3 and index in [1,2]:
		return Journey.STATIONS[options[index - 1]][0]
	var id: String = tail[index if chapter == 3 else index - 3]
	if Journey.STATIONS.has(id):
		return Journey.STATIONS[id][0]
	if chapter == 3:
		return district.landmarks[1 if id == "clock_core" else 0]
	return district.landmarks[2 if index == trail.stops.size() - 1 else 1]

func _shade() -> void:
	var pane := TextureRect.new()
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0,0.18,0.79,0.92,1.0])
	fade.gradient.colors = PackedColorArray([Color("081326d9"), Color("08132600"), Color("08132600"), Color("071320e9"), Color("071320")])
	fade.fill_to = Vector2(0,1)
	pane.texture = fade
	add_child(pane)
	hud.append(pane)
	pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _label(owner: Control, text: String, size_pt: int, color: Color) -> Label:
	var label: Label = game._text(owner,text,size_pt,color)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_shadow_color",Color("0a1424ba"))
	label.add_theme_constant_override("shadow_offset_y",2)
	return label

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button: Button = game._button(parent, text, action)
	button.custom_minimum_size = Vector2(96, 46)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal",game._style(Color("102539ed"),Color("c69756"),5))
	button.add_theme_stylebox_override("hover",game._style(Color("21536a"),GOLD,5))
	return button

func _header() -> void:
	var title := VBoxContainer.new()
	title.z_index = 2
	title.position = Vector2(54,30)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	hud.append(title)
	var caption := "%s     /     %s     ·     %02d   —   %02d" % [district.chapter, district.sky, local_step+1, chapter_size]
	_label(title,caption,17,GOLD)
	Lettering.title(title, district.name, chapter)
	var tools := HBoxContainer.new()
	tools.z_index = 2
	add_child(tools)
	tools.add_theme_constant_override("separation",10)
	tools.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tools.offset_left = -497
	tools.offset_top = 41
	tools.alignment = BoxContainer.ALIGNMENT_END
	tools.offset_right = -45
	var locate := _button(tools,"定位", _locate)
	locate.name = "LocateCourier"
	overview = _button(tools,"全景", _overview)
	overview.name = "MapOverview"
	scenic_button = _button(tools,"观景", _toggle_scenery)
	scenic_button.name = "Scenery"
	var leave := _button(tools,"返回整装" if departure else "返回旅途",back)
	leave.name = "MapBack"
	hud.append_array([locate, overview, leave])

func _toggle_scenery() -> void:
	if following or game.stage_transition:
		return
	scenic = not scenic
	for item in hud:
		item.visible = not scenic
	trail.visible = not scenic
	scenic_button.text = "回行图" if scenic else "观景"
	if scenic:
		saved_view = Vector3(target_center.x, target_center.y, target_zoom)
		target_center = extent * 0.5
		target_zoom = _min_zoom()
		scenic_button.grab_focus()
	else:
		target_center = Vector2(saved_view.x, saved_view.y)
		target_zoom = clampf(saved_view.z, _min_zoom(), _min_zoom()*2.75*trail.units)
		confirm.grab_focus()
	_transform_chart()

func _footer() -> void:
	var bar := HBoxContainer.new()
	bar.z_index = 2
	add_child(bar)
	hud.append(bar)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 49
	bar.offset_right = -49
	bar.offset_top = -136
	bar.offset_bottom = -43
	bar.add_theme_constant_override("separation",16)
	var status := VBoxContainer.new()
	bar.add_child(status)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	detail = _label(status,"",20,PAPER)
	_label(status,"点栈桥行走  ·  拖动查看  ·  滚轮缩放  ·  空格定位",15,Color("c3d6dd"))
	if choosing:
		for i in options.size():
			var button := _button(bar, Journey.STATIONS[options[i]][0], _preview.bind(i))
			button.name = "MapOption_" + options[i]
			button.custom_minimum_size.x = 168
			button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			button.custom_minimum_size.y = 62
			controls.append(button)
	confirm = _button(bar,"",_travel)
	confirm.name = "MapConfirm" if can_go or departure else "ReturnToStop"
	confirm.custom_minimum_size = Vector2(260,64)
	confirm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Lettering.stroke(confirm,Lettering.Paint.GOLD,26)
	confirm.add_theme_stylebox_override("focus",StyleBoxEmpty.new())

func _make_pins() -> void:
	for i in trail.stops.size():
		if chapter < 3 and local_step > 0 and i in [1,2] and i != trail.chosen+1:
			continue
		var enabled := choosing and i in [1,2]
		var next_index := trail.next_stop()
		var next := can_go and not choosing and not next_chapter and i == next_index
		var current := i == trail.current_point
		var lead := "●  " if current else "◆  " if enabled or next else ""
		var pin := _button(self,lead + _stop_title(i),_pin_clicked.bind(i))
		pin.z_index = 2
		pin.name = "Pin_" + (str(options[i-1]) if enabled else str(i))
		pin.theme_type_variation = &"BrushButton"
		pin.add_theme_font_size_override("font_size",22 if enabled or current or next else 19)
		pin.custom_minimum_size = Vector2(111,41)
		if current or next:
			pin.add_theme_stylebox_override("normal",game._style(Color("104649") if current else INK,GOLD,6))
			pin.add_theme_color_override("font_color",Color("a6fbe7") if current else GOLD)
		if not (enabled or next or current):
			pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pin.focus_mode = Control.FOCUS_NONE
			pin.modulate.a = 0.94
		if enabled:
			pin.tooltip_text = Journey.SIGNPOSTS[Journey.STATIONS[options[i-1]][1]] + " · 点击动身"
		pin.size = pin.get_combined_minimum_size()
		pins[i] = pin

func _pin_clicked(index: int) -> void:
	if following or game.stage_transition:
		return
	if choosing and index in [1,2]:
		_preview(index - 1, false)
	elif index == trail.current_point and can_go:
		_locate()
		return
	_travel()

func _preview(index: int, move_focus: bool = true) -> void:
	if following:
		return
	selected = options[index]
	destination = Journey.STATIONS[selected][0]
	detail.text = Journey.SIGNPOSTS[Journey.STATIONS[selected][1]] + "   ·   确认后不可折返"
	confirm.text = "前往" + destination + "  →"
	trail.focus_branch = index
	trail.queue_redraw()
	for i in options.size():
		var active := i == index
		Lettering.stroke(controls[i], Lettering.Paint.RED if active else Lettering.Paint.INK, 23)
		var style: StyleBoxFlat = game._style(Color("8c3d24") if active else Color("102539ee"), GOLD if active else Color("b59261"), 5)
		style.set_border_width_all(2 if active else 1)
		pins[i+1].add_theme_stylebox_override("normal",style)
		pins[i+1].add_theme_color_override("font_color",PAPER)
	if move_focus:
		target_center = trail.stops[index+1]
		confirm.grab_focus()

func _min_zoom() -> float:
	if scenic:
		return minf(size.x / extent.x, size.y / extent.y)
	return minf(size.x / extent.x, (size.y - 108.0) / extent.y)

func _normal_zoom() -> float:
	return minf(_min_zoom()*2.55*trail.units,maxf(size.x / PAINTING.x, size.y / PAINTING.y)*(1.12 if trail.units > 1 else 1.38))

func _resize_chart() -> void:
	if trail == null:
		return
	target_zoom = clampf(target_zoom,_min_zoom(),_min_zoom()*2.75*trail.units)
	_transform_chart()

func _locate() -> void:
	target_center = trail.walker
	target_zoom = _normal_zoom()
	if choosing:
		var bounds := Rect2(trail.walker,Vector2.ZERO).expand(trail.stops[1]).expand(trail.stops[2])
		target_center = bounds.get_center()
		target_zoom = minf(target_zoom * 0.93, minf((size.x-168)/bounds.size.x, (size.y-332)/bounds.size.y))

func _overview() -> void:
	if is_equal_approx(target_zoom,_min_zoom()):
		_locate()
	else:
		target_center = extent * 0.5
		target_zoom = _min_zoom()

func _zoom_at(point: Vector2, factor: float) -> void:
	var anchor := (point - world.position) / zoom
	target_zoom = clampf(target_zoom * factor,_min_zoom(),_min_zoom()*2.75*trail.units)
	target_center = anchor - (point - size * 0.5) / target_zoom

func _transform_chart() -> void:
	var half := _pan_limits(zoom)
	center = center.clamp(half, extent - half)
	world.scale = Vector2.ONE * zoom
	world.position = size * 0.5 - center * zoom
	diorama.frame(center,zoom)
	overview.text = "近看" if is_equal_approx(target_zoom,_min_zoom()) else "全景"
	var occupied: Array[Rect2] = []
	for i in pins:
		var pin: Button = pins[i]
		var point := world.position + trail.stops[i]*zoom
		pin.visible = not scenic and not following and Rect2(Vector2(0,75),size-Vector2(0,194)).has_point(point)
		if not pin.visible:
			continue
		var bottom_label: bool = i == trail.current_point or (chapter == 3 and i == trail.stops.size() - 1)
		var y := 31.0 if bottom_label else -64.0
		if point.y + y > size.y-162:
			y = -(Trail.HEIGHT * zoom + 55.0) if i == trail.current_point else -66.0
		if point.y+y < 105:
			y = 31
		var x := clampf(point.x - pin.size.x*0.5,12,size.x-pin.size.x-12)
		# At panorama scale adjacent docks can be closer than the sign width.
		var rect := Rect2(Vector2(x,point.y+y),pin.size)
		for other in occupied:
			if rect.intersects(other):
				var below := point.y + 23.0
				rect.position.y = below if below + pin.size.y <= size.y - 139 and below > other.end.y else other.position.y-pin.size.y-7
		pin.position = rect.position
		occupied.append(rect.grow(5))

func _pan_limits(magnification: float) -> Vector2:
	var room := smoothstep(_min_zoom(),_normal_zoom(),magnification)
	return (size*0.5/magnification - Vector2(85,98)*room).min(extent*0.5)

func _process(delta: float) -> void:
	if trail.walking:
		trail.walk(delta)
		if game.reduce_chess_movement:
			diorama._update_courier(0)
		if following:
			if not game.reduce_chess_movement:
				target_center = trail.walker - Vector2(0,60)
			if not trail.walking:
				_finish_walk()
				return
	if not following:
		var pan := Vector2(Input.get_axis("ui_left","ui_right"), Input.get_axis("ui_up","ui_down"))
		pan += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
		if not pan.is_zero_approx():
			target_center = center + pan.normalized()*640*delta/zoom
			center = target_center
	var weight := 1.0 if dragging or game.reduce_chess_movement else 1.0 - exp(-12*delta)
	zoom = lerpf(zoom,target_zoom,weight)
	var bounds := _pan_limits(target_zoom)
	target_center = target_center.clamp(bounds,extent-bounds)
	center = center.lerp(target_center,weight)
	_transform_chart()

func _input(event: InputEvent) -> void:
	if game.stage_transition or following:
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_at(event.position,1.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.18)
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_H: _toggle_scenery()
			KEY_SPACE, KEY_HOME: _locate()
			KEY_EQUAL, KEY_KP_ADD: _zoom_at(size*0.5,1.22)
			KEY_MINUS, KEY_KP_SUBTRACT: _zoom_at(size*0.5,1.0/1.22)
			KEY_1, KEY_2:
				if choosing and not scenic:
					_preview(0 if event.keycode == KEY_1 else 1)
			KEY_RIGHT, KEY_LEFT, KEY_DOWN, KEY_UP: pass
			_: return
		get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if following or game.stage_transition:
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
		dragging = event.pressed
		if dragging:
			down = event.position
			moved = false
		elif not moved and event.button_index == MOUSE_BUTTON_LEFT:
			for i in pins:
				var pin: Button = pins[i]
				var point := world.position + trail.stops[i]*zoom
				if pin.visible and pin.mouse_filter != Control.MOUSE_FILTER_IGNORE and point.distance_to(event.position) < maxf(25, 21*zoom):
					_pin_clicked(i)
					return
			var point: Vector2 = (event.position-world.position)/zoom
			var painted := point / trail.units
			if painted.distance_to(weather.bell_point())<85 or painted.distance_to(weather.vent_point())<65:
				weather.tap(painted)
			elif not scenic:
				trail.explore(point, departure or can_go)
	elif event is InputEventMouseMotion and dragging:
		moved = moved or event.position.distance_to(down) > 4.0
		target_center -= event.relative / zoom
		center = target_center
		_transform_chart()
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position,event.factor)
	elif event is InputEventPanGesture:
		target_center += event.delta*24.0 / zoom

func back() -> void:
	if not following and not game.stage_transition:
		if scenic:
			_toggle_scenery()
		elif departure:
			game._prepare(game.departure_draft)
		else:
			game._close_modal()

func _travel() -> void:
	if scenic or following or game.stage_transition:
		return
	trail.walk_to_stop(can_go)
	following = true
	dragging = false
	confirm.disabled = true
	confirm.text = "行进中"
	game.stage_transition = true
	for button in controls:
		button.disabled = true
	if not trail.walking:
		_finish_walk()
		return
	detail.text = "去往  ·  " + destination
	if game.reduce_chess_movement:
		target_zoom = _min_zoom()
		target_center = extent * 0.5
	else:
		weather.release_steam()
		target_zoom = _normal_zoom()*1.1
		target_center = trail.walker

func _finish_walk() -> void:
	if not departure and not can_go:
		game.stage_transition = false
		game._close_modal()
		return
	if game.reduce_chess_movement:
		game.stage_transition = false
		_arrive()
		return
	weather.chime()
	var door := Shutter.new()
	game.modal_layer.get_parent().add_child(door)
	door.play(game,_arrive,destination)

func _arrive() -> void:
	if departure:
		game._depart(game.departure_draft)
		return
	game._advance_journey(step,selected if choosing else "")
	if next_chapter and int(game.run.data.journey.step) == step+1:
		game._route_map()

extends Control
## A pan-and-zoom viewport onto one district. HUD is in screen space, everything
## else (including the positional sound sources) shares the chart transform.
const Journey = preload("res://scripts/domain/journey.gd")
const Trail = preload("res://scripts/presentation/atlas_trail.gd")
const Weather = preload("res://scripts/presentation/atlas_weather.gd")
const Shutter = preload("res://scripts/presentation/stage_shutter.gd")
const Diorama = preload("res://scripts/presentation/atlas_diorama.gd")
const Lettering = preload("res://scripts/presentation/lettering.gd")
const Sign = preload("res://scripts/presentation/atlas_sign.gd")
const Stamp = preload("res://scripts/presentation/atlas_stamp.gd")
const River = preload("res://scripts/presentation/river_ui.gd")
const PAPER := River.PAPER
const GOLD := River.GOLD
const TENDENCIES := {"shop":"商店","event":"事件","chest":"宝箱","rest":"休整","elite":"精英"}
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
var stamps: Array[Stamp] = []
var collect: Button
var sight_cursor := -1
var status: Label
var inspecting := -1
var notice_time := 0.0
var base_detail := ""
var controls_bg: PanelContainer
var heading: VBoxContainer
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
var guiding := false
var on_road := false
var held_time := 0.0
var pointer := Vector2.ZERO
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
	_make_sights()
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
	base_detail = detail.text
	status.text = _hint()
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
	pane.z_index = 1
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0,0.18,0.79,0.92,1.0])
	fade.gradient.colors = PackedColorArray([Color("09151dcf"), Color("0c1c2600"), Color("0b1d2700"), Color("0c1821f5"), Color("09141c")])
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
	button.custom_minimum_size = Vector2(80, 50)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button

func _header() -> void:
	var title := VBoxContainer.new()
	heading = title
	title.z_index = 2
	title.position = Vector2(54,30)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	hud.append(title)
	var caption := "%s     /     %s     ·     %02d   —   %02d" % [district.chapter, district.sky, local_step+1, chapter_size]
	_label(title,caption,17,GOLD)
	Lettering.title(title, district.name, chapter)
	controls_bg = PanelContainer.new()
	controls_bg.z_index = 3
	controls_bg.add_theme_stylebox_override("panel",River.sheet(5,River.GLASS,16))
	add_child(controls_bg)
	controls_bg.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	controls_bg.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	controls_bg.offset_right = -44
	controls_bg.offset_left = -44
	controls_bg.offset_top = 32
	controls_bg.offset_bottom = 32
	var tools := HBoxContainer.new()
	controls_bg.add_child(tools)
	collect = _button(tools,"",_find_sight)
	collect.name = "FindSeal"
	collect.custom_minimum_size.x = 130
	collect.add_theme_color_override("font_color",GOLD)
	var locate := _button(tools,"定位", _locate)
	locate.name = "LocateCourier"
	overview = _button(tools,"全景", _overview)
	overview.name = "MapOverview"
	scenic_button = _button(tools,"观景", _toggle_scenery)
	scenic_button.name = "Scenery"
	var leave := _button(tools,"返回整装" if departure else "返回旅途",back)
	leave.name = "MapBack"
	hud.append_array([collect,locate, overview, leave])
	River.toolbar(tools)

func _toggle_scenery() -> void:
	if following or game.stage_transition:
		return
	_end_gesture()
	_reset_notice()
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
	bar.offset_top = -126
	bar.offset_bottom = -32
	bar.add_theme_constant_override("separation",16)
	var readout := VBoxContainer.new()
	bar.add_child(readout)
	readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	readout.alignment = BoxContainer.ALIGNMENT_CENTER
	readout.add_theme_constant_override("separation",6)
	status = _label(readout,"",15,GOLD)
	detail = _label(readout,"",19,PAPER)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if choosing:
		for i in options.size():
			var station: Array = Journey.STATIONS[options[i]]
			var button := _button(bar,station[0],_preview.bind(i))
			button.name = "MapOption_" + options[i]
			button.custom_minimum_size = Vector2(180,68)
			button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			button.tooltip_text = Journey.SIGNPOSTS[station[1]]
			button.accessibility_name = station[0] + "，" + button.tooltip_text
			button.text += "  ·  " + TENDENCIES[station[1]]
			controls.append(button)
	confirm = _button(bar,"",_travel)
	confirm.name = "MapConfirm" if can_go or departure else "ReturnToStop"
	confirm.custom_minimum_size = Vector2(244,68)
	confirm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Lettering.stroke(confirm,Lettering.Paint.GOLD,26)
	confirm.focus_mode = Control.FOCUS_CLICK

func _make_pins() -> void:
	for i in trail.stops.size():
		if chapter < 3 and local_step > 0 and i in [1,2] and i != trail.chosen+1:
			continue
		var pin := Sign.new()
		var number: int = (i if chapter < 3 and i >= 2 else i+1)
		pin.setup(_stop_title(i),number,_sign_state(i))
		pin.name = "Pin_" + (str(options[i-1]) if choosing and i in [1,2] else str(i))
		pin.z_index = 2
		pin.accessibility_description = _stop_info(i)
		pin.pressed.connect(_pin_clicked.bind(i))
		add_child(pin)
		pins[i] = pin

func _sign_state(i: int) -> Sign.State:
	if i == inspecting:
		return Sign.State.INSPECT
	if i == trail.current_point:
		return Sign.State.HERE
	if choosing and i in [1,2]:
		return Sign.State.SELECTED if trail.focus_branch == i-1 else Sign.State.AVAILABLE
	if can_go and not next_chapter and i == trail.next_stop():
		return Sign.State.SELECTED
	return Sign.State.VISITED if i < trail.current_point else Sign.State.LATER

func _stop_info(i: int) -> String:
	var kind: String
	if chapter < 3 and i == 0:
		return MOODS[chapter]
	elif chapter < 3 and i in [1,2]:
		kind = options[i-1]
	else:
		kind = tail[i if chapter == 3 else i-3]
	if Journey.STATIONS.has(kind):
		return Journey.SIGNPOSTS[Journey.STATIONS[kind][1]]
	if Journey.BOSSES.has(kind):
		return "关口之战，出发前记得整备卡组。"
	return "灯路尽头，去听一封回信。" if kind != "clock_core" else "最后一站，亲手决定这座城的明天。"

func _hint() -> String:
	if departure:
		return "点路试走   ·   按住跟随   ·   拖空地看景"
	if not can_go:
		return "点驿旗看沿途   ·   拖空地看景"
	return "点路行走   ·   按住跟随   ·   点驿旗进站"

func _signs_changed() -> void:
	for i in pins:
		pins[i].state = _sign_state(i)
		pins[i].queue_redraw()

func _reset_notice() -> void:
	notice_time = 0.0
	inspecting = -1
	status.text = _hint()
	detail.text = base_detail
	for stamp in stamps:
		stamp.highlight = false
		stamp.queue_redraw()
	_signs_changed()

func _notice(heading: String, text: String) -> void:
	status.text = heading
	detail.text = text
	notice_time = 5.5

func _make_sights() -> void:
	for i in diorama.landmarks().size():
		var site: Dictionary = diorama.landmarks()[i]
		var stamp := Stamp.new()
		stamp.name = "Sight%d" % i
		stamp.z_index = 2
		stamp.tooltip_text = site.name + "  ·  " + site.verb
		stamp.accessibility_name = stamp.tooltip_text
		add_child(stamp)
		stamp.pressed.connect(_activate.bind(i))
		stamps.append(stamp)
	_refresh_seals()

func _refresh_seals() -> void:
	var bits := 0 if departure else Journey.atlas_marks(game.run.data.journey,chapter)
	var n := 0
	for i in stamps.size():
		var stamp := stamps[i]
		stamp.found = (bits & (1 << i)) != 0
		n += int(stamp.found)
		stamp.queue_redraw()
	collect.text = "寻机关" if departure else "拾印  %d / %d" % [n,stamps.size()]
	collect.tooltip_text = "定位下一处机关" if n < stamps.size() else "本章已集齐，重访机关"

func _find_sight() -> void:
	if following or scenic or game.stage_transition:
		return
	_reset_notice()
	for k in stamps.size():
		sight_cursor = (sight_cursor + 1) % stamps.size()
		if not stamps[sight_cursor].found or stamps.all(func(s): return s.found):
			break
	var site: Dictionary = diorama.landmarks()[sight_cursor]
	target_zoom = _normal_zoom()
	target_center = site.point
	stamps[sight_cursor].highlight = true
	stamps[sight_cursor].queue_redraw()
	_notice("机关  /  "+site.name, "点星芒" + site.verb + "。")

func _activate(index: int) -> void:
	if following or game.stage_transition:
		return
	_reset_notice()
	sight_cursor = index
	var site: Dictionary = diorama.landmarks()[index]
	diorama.activate_landmark(index)
	var prefix := "重访"
	if departure or game.run.data.status != "exploring":
		prefix = "赏景"
	elif not stamps[index].found:
		if game.run.collect_atlas_mark(chapter,index):
			_refresh_seals()
			prefix = "本章印记已集齐" if stamps.all(func(s): return s.found) else "拾得新印"
		else:
			prefix = "未能存档，请重试"
	_notice(prefix + "  /  " + site.name, site.note)

func _pin_clicked(index: int) -> void:
	if following or game.stage_transition:
		return
	if choosing and index in [1,2]:
		_preview(index - 1, false)
	elif index == trail.current_point:
		if can_go:
			_locate()
			return
	elif not can_go or next_chapter or index != trail.next_stop():
		_reset_notice()
		inspecting = index
		_signs_changed()
		var prefix := "已走过" if index < trail.current_point else "沿途预览"
		_notice(prefix + "  /  " + _stop_title(index), _stop_info(index))
		target_center = trail.stops[index] - Vector2(0,80)
		target_zoom = _normal_zoom()
		return
	_travel()

func _preview(index: int, move_focus: bool = true) -> void:
	if following:
		return
	selected = options[index]
	destination = Journey.STATIONS[selected][0]
	base_detail = Journey.SIGNPOSTS[Journey.STATIONS[selected][1]]
	confirm.text = "前往" + destination + "  →"
	trail.focus_branch = index
	trail.queue_redraw()
	_reset_notice()
	for i in options.size():
		var active := i == index
		var button := controls[i]
		button.add_theme_stylebox_override("normal",River.box(Color("30544e") if active else River.SOFT,14,12,6))
		button.add_theme_color_override("font_color",River.MINT if active else PAPER)
		button.add_theme_font_size_override("font_size",20)
		button.toggle_mode = true
		button.set_pressed_no_signal(active)
		var picked := River.box(Color("304f4a"),14,12,6)
		picked.set_border_width_all(1)
		picked.border_color = Color("95bcae")
		button.add_theme_stylebox_override("pressed",picked)
		button.add_theme_stylebox_override("hover_pressed",picked)
		button.add_theme_color_override("font_pressed_color",River.MINT)
	if move_focus:
		# Compare both routes without panning the other choice off screen.
		_locate()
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
	_reset_notice()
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
	var occupied: Array[Rect2] = [heading.get_rect().grow(5),controls_bg.get_rect().grow(6)]
	for i in pins:
		var pin: Sign = pins[i]
		# Only the flag takes a click. Walking across the landing, even at
		# the exact centre, cannot accidentally commit the player's choice.
		var point := diorama.flag_position(i)
		var radius := clampf(29.0*sqrt(trail.units)*zoom,20.,35.)
		pin.size = Vector2.ONE*radius*2.0
		pin.position = point - pin.size*.5
		var hidden := occupied[0].has_point(point) or occupied[1].has_point(point)
		pin.visible = not scenic and not following and not hidden and Rect2(Vector2(4,10),size-Vector2(8,136)).has_point(point)
		diorama.wayposts[i].set_active(pin.lit())
		if pin.visible:
			occupied.append(pin.get_rect())
	for i in stamps.size():
		var stamp := stamps[i]
		var spot: Vector2 = world.position + diorama.landmarks()[i].point*zoom
		stamp.visible = not scenic and not following and Rect2(26,100,size.x-52,size.y-250).has_point(spot)
		if not stamp.visible:
			continue
		var placed := false
		for nudge in [Vector2.ZERO,Vector2(0,-30),Vector2(-36,0),Vector2(36,0)]:
			var candidate := Rect2(spot-stamp.size*.5+nudge,stamp.size)
			if candidate.position.y < 10 or occupied.any(func(rect): return rect.intersects(candidate)):
				continue
			stamp.position = candidate.position
			occupied.append(candidate)
			placed = true
			break
		stamp.visible = placed
	for pin in pins.values():
		if pin.lit():
			pin.place_caption(occupied)

func _pan_limits(magnification: float) -> Vector2:
	var room := smoothstep(_min_zoom(),_normal_zoom(),magnification)
	return (size*0.5/magnification - Vector2(85,98)*room).min(extent*0.5)

func _process(delta: float) -> void:
	if notice_time > 0.0:
		notice_time -= delta
		if notice_time <= 0:
			_reset_notice()
	if on_road:
		held_time += delta
		if moved or held_time >= .18:
			guiding = true
			if trail.follow_pointer((pointer-world.position)/zoom,departure or can_go):
				_follow_branch()
			elif game.reduce_chess_movement:
				diorama._update_courier(0)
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

func _follow_branch() -> void:
	if choosing and trail.walking and trail.goal_path in [0,1] and trail.focus_branch != trail.goal_path:
		_preview(trail.goal_path,false)

func _end_gesture() -> void:
	if guiding:
		trail.stop_walking()
		if game.reduce_chess_movement:
			diorama._update_courier(0)
	on_road = false
	guiding = false
	held_time = 0.
	dragging = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and (on_road or dragging):
		_end_gesture()

func _gui_input(event: InputEvent) -> void:
	if following or game.stage_transition:
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
		if event.pressed:
			_end_gesture()
			down = event.position
			pointer = down
			moved = false
			var where := (down-world.position)/zoom
			on_road = not scenic and event.button_index == MOUSE_BUTTON_LEFT and trail.can_explore(where,departure or can_go)
			dragging = not on_road
		else:
			var tap: bool = (dragging or on_road) and not moved and not guiding and event.button_index == MOUSE_BUTTON_LEFT
			_end_gesture()
			if tap:
				_tap(event.position)
	elif event is InputEventMouseMotion:
		pointer = event.position
		if on_road or dragging:
			moved = moved or pointer.distance_to(down) > 5.
			if dragging and moved:
				target_center -= event.relative / zoom
				center = target_center
				_transform_chart()
		else:
			var walkable := not scenic and trail.can_explore((pointer-world.position)/zoom,departure or can_go)
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if walkable or diorama.toy_at(pointer) else CURSOR_DRAG
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position,event.factor)
	elif event is InputEventPanGesture:
		target_center += event.delta*24.0 / zoom

func _tap(at: Vector2) -> void:
	var point := (at-world.position)/zoom
	var painted := point/trail.units
	var toy := diorama.toy_at(at)
	if toy:
		diorama.nudge(toy)
		return
	if not scenic and trail.explore(point,departure or can_go):
		_follow_branch()
		return
	for i in stamps.size():
		var offset: Vector2 = point - diorama.landmarks()[i].point
		if offset.length() <= maxf(26 / zoom,48 * trail.units):
			_activate(i)
			return
	weather.tap(painted)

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
	_end_gesture()
	_reset_notice()
	controls_bg.hide()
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
	if next_chapter:
		door.cross(game,_arrive,destination,chapter)
	else:
		door.play(game,_arrive,destination)

func _arrive() -> void:
	if departure:
		game._depart(game.departure_draft)
		return
	game._advance_journey(step,selected if choosing else "")
	if next_chapter and int(game.run.data.journey.step) == step+1:
		game._route_map()

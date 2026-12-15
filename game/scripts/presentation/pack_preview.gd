extends Control
## Reusable interaction layer for a row of printed 3D cards. Hidden slots only
## receive public hints. The owner alone can reveal a card or commit a purchase.
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const Table = preload("res://scripts/presentation/card_table.gd")
const Sparks = preload("res://scripts/presentation/pack_sparks.gd")
const River = preload("res://scripts/presentation/river_ui.gd")
const QUALITY_COLORS := [Color("ddd8c8"),Color("86cbab"),Color("83c8ed"),Color("c5a7ef"),Color("efbd70")]
const NONE := -2
const MOUSE := -1
const HOLD_MS := 320
const DRAG_LIMIT := 12.0
const FLIP_TIME := .39

var table: Table
var prompt := ""
var compact := false
var quiet := false
var slots: Array[Control] = []
var hints: Array[Dictionary] = []
var active := -1
var lift := PackedFloat32Array()
var turning := {}
var pointer := NONE
var origin := Vector2.ZERO
var initial := -1
var when := 0
var moved := false
var pointer_tilt := Vector2.ZERO
var dust: Sparks

static func hint(id: String, data: Dictionary) -> Dictionary:
	var def := Cards.owned_definition(id,data)
	var kind: String = Cards.KINDS[def.kind]
	var gear: Dictionary = data.get("gear_instances",{}).get(id.trim_prefix("gear:"),{}) if id.begins_with("gear:") else {}
	var quality := Gear.QUALITIES.find(gear.get("quality",""))
	if quality >= 0:
		return {"caption": Gear.QUALITY_NAMES[quality] + " · " + kind, "color": QUALITY_COLORS[quality], "quality": quality}
	# Spells and partners have a mana cost but no intrinsic rarity.
	var amount := int(def.cost)
	var color := Color("9fced3") if amount < 3 else Color("a9d4af") if amount < 5 else Color("d8afe7")
	return {"caption": "%s · %d费" % [kind,amount], "color": color}

func setup(items: Array, info: Array, reduced: bool, printed: Table = null) -> void:
	name = "PackPreview"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	slots.assign(items)
	hints.assign(info)
	quiet = reduced
	compact = printed != null
	lift.resize(slots.size())
	table = printed
	if not compact:
		table = Table.new()
		add_child(table)
		table.setup()
	for i in slots.size():
		var target := slots[i] as Button
		if target == null:
			continue
		if not compact:
			table.add_leaf(i,{},"spread")
		# Keep keyboard activation on the native button. Pointer releases pass
		# through the gesture classifier below, including emulated mouse input.
		target.button_mask = 0
		target.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			target.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		target.focus_entered.connect(_select.bind(i))
		target.focus_exited.connect(_blur.bind(i))
		target.item_rect_changed.connect(queue_redraw)
	resized.connect(queue_redraw)
	visibility_changed.connect(_reset)
	set_process(false)
	queue_redraw()

func _reset() -> void:
	_clear_dust()
	pointer = NONE
	active = -1
	pointer_tilt = Vector2.ZERO
	lift.fill(0.)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_reset()

func _blur(index: int) -> void:
	if pointer == NONE and active == index:
		_select(-1)
	queue_redraw()

func _select(index: int) -> void:
	if index == active or not is_visible_in_tree():
		return
	_clear_dust()
	active = index
	if index >= 0 and not quiet and not turning.has(index) and slots[index].tooltip_text.is_empty():
		dust = Sparks.new()
		dust.light(self,_box(index),hints[index],false)
	set_process(not quiet or not turning.is_empty())
	queue_redraw()

func _clear_dust() -> void:
	if is_instance_valid(dust):
		dust.settle()
		dust = null

func _box(index: int) -> Rect2:
	var zone := slots[index].get_global_rect()
	zone.position -= global_position
	return zone if compact else base_rect(zone)

func _pick(point: Vector2) -> int:
	for i in slots.size():
		var target := slots[i] as Button
		if target == null or not target.is_visible_in_tree() or target.disabled:
			continue
		var zone := target.get_global_rect()
		if not compact:
			zone = base_rect(zone).grow_individual(7,40 if active == i else 9,7,43)
		if zone.has_point(point):
			return i
	return -1

func _track(point: Vector2) -> void:
	var index := _pick(point)
	if pointer != NONE and (point.distance_to(origin) > DRAG_LIMIT or index != initial):
		moved = true
	_select(index)
	if active >= 0 and not quiet:
		var rect := slots[active].get_global_rect()
		pointer_tilt = (point-rect.get_center()) / rect.size
		queue_redraw()

func _press(index: int, point: Vector2, pressed: bool, cancelled: bool) -> void:
	if pressed:
		if pointer != NONE:
			moved = true
			return
		initial = _pick(point)
		if initial < 0:
			return
		pointer = index
		origin = point
		moved = false
		when = Time.get_ticks_msec()
		_track(point)
	elif pointer != index:
		return
	get_viewport().set_input_as_handled()
	if pressed:
		return
	_track(point)
	var tapped := not cancelled and not moved and active == initial and Time.get_ticks_msec()-when < HOLD_MS
	pointer = NONE
	if index != MOUSE or cancelled:
		_select(-1)
	if tapped:
		slots[initial].pressed.emit()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_press(event.index,event.position,event.pressed,event.canceled)
	elif event is InputEventScreenDrag and event.index == pointer:
		_track(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_press(MOUSE,event.position,event.pressed,event.canceled)
	elif event is InputEventMouseMotion and pointer < 0:
		_track(event.position)

func flip(index: int, face: Dictionary) -> void:
	# The starter parcel can turn a single printed card without rebuilding its
	# neighbors. No hidden texture was created for this side before this tap.
	_clear_dust()
	table.discard(index)
	table.add_leaf(index,face,"unseal")
	if not quiet:
		turning[index] = 0.
		set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	var moving := false
	for i in lift.size():
		var end := 1.0 if active==i else 0.0
		lift[i] = move_toward(lift[i],end,delta * (6.1 if active == i else 8.0))
		if lift[i] != end:
			moving = true
	for i in turning.keys():
		var previous: float = turning[i]
		turning[i] += delta/FLIP_TIME
		if previous < .42 and turning[i] >= .42:
			Sparks.new().light(self,_box(i),hints[i],true)
		if turning[i]>=1.0:
			turning.erase(i)
	queue_redraw()
	set_process(moving or not turning.is_empty())

static func base_rect(bounds: Rect2) -> Rect2:
	var width := minf(bounds.size.x*.902, (bounds.size.y-63)*.686)
	var extent := Vector2(width,width*1.4)
	return Rect2(bounds.get_center()-extent*.5-Vector2(0,11),extent)

func _draw() -> void:
	if table == null:
		return
	if compact and active < 0 and not prompt.is_empty():
		draw_string(get_theme_font("font","Label"),Vector2(0,size.y-7),prompt,HORIZONTAL_ALIGNMENT_CENTER,size.x,15,River.MUTED)
	for i in slots.size():
		if not table.leaves.has(i) or not slots[i].is_visible_in_tree():
			continue
		var local := slots[i].get_global_rect()
		local.position -= global_position
		var base := local if compact else base_rect(local)
		if base.size.x < 1.0:
			continue
		var strength := smoothstep(0.,1.,lift[i])
		var focused := active == i
		var flash := sin(float(turning[i])*PI) if turning.has(i) else 0.
		var rise := maxf(strength*8.,flash*6.) if compact else strength*28.
		var amount := strength*(.04 if compact else .09)
		var center := base.get_center() - Vector2(0,rise)
		if focused and dust != null:
			dust.position = center
		var extent := base.size*(1.+amount)
		var color: Color = hints[i].color
		var intensity := maxf(1. if quiet and focused else strength,flash)
		if not compact or intensity>.0:
			var shadow := River.box(Color("0a111a"),8,0,0)
			shadow.shadow_size = 6+roundi((11 if compact else 19)*intensity)
			shadow.shadow_offset = Vector2(0,5.)
			var glow := .31 if color == QUALITY_COLORS[0] else .54
			shadow.shadow_color = Color(color,glow*intensity) if intensity > 0 else Color(Color.BLACK,.55)
			shadow.border_color = Color(color,intensity)
			shadow.set_border_width_all(2)
			draw_style_box(shadow,Rect2(center-extent*.5,extent).grow(2))
		table.pose(i,center,extent.x,0.,turning.get(i,1.))
		var leaf = table.leaves[i]
		leaf.root.rotation.x = (.11+pointer_tilt.y*.16)*strength
		leaf.root.rotation.y = pointer_tilt.x*.33*strength
		leaf.root.position.z += strength*.9
		if compact and not focused:
			continue
		var text: String = hints[i].caption if focused else "压轴" if i == 4 else "翻开"
		var revealed: bool = not compact and not slots[i].tooltip_text.is_empty()
		if revealed:
			text = hints[i].caption
		var font := get_theme_font("font","Label")
		var pt := 18 if compact else 20
		var y := size.y-7.0 if compact else base.end.y+33
		var ink := color if focused or revealed else River.GOLD if i == 4 else River.MUTED
		if focused:
			draw_string_outline(font,Vector2(local.position.x,y),text,HORIZONTAL_ALIGNMENT_CENTER,local.size.x,pt,4,Color("09151c"))
		draw_string(font,Vector2(local.position.x,y),text,HORIZONTAL_ALIGNMENT_CENTER,local.size.x,pt,ink)
		if not compact and not focused and active < 0 and slots[i].has_focus():
			draw_line(Vector2(center.x-23,y+5),Vector2(center.x+23,y+5),River.GOLD,1.4,true)
		if focused and not compact:
			for side: int in [-1,1]:
				var mid := Vector2(center.x+side*73.,y-7)
				draw_line(mid,mid+Vector2(side*19.,0),Color(color,.65),1.4,true)
				draw_set_transform(mid,PI*.25)
				draw_rect(Rect2(-3,-3,6,6),color)
				draw_set_transform(Vector2.ZERO)

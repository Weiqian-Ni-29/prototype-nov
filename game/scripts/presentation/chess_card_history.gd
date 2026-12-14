extends PanelContainer

const Battle = preload("res://scripts/domain/chess_battle.gd")
const Inventory = preload("res://scripts/presentation/inventory_page.gd")
const UI = preload("res://scripts/presentation/card_ui.gd")
const ATTACK_ICON = preload("res://assets/ui/chess-attack.png")
const EFFECT_ICON = preload("res://assets/ui/expedition-objective.svg")
const WIDTH := 44
const ENTRY_SIZE := 34
const SEPARATION := 5
const DEPARTURE_DELAY := 0.16

var rows: VBoxContainer
var scroll: ScrollContainer
var popover: PanelContainer
var shown_count := 0

var _view: Control
var _cells: Array[Button]
var _screen_copy: BackBufferCopy
var _shade: ColorRect
var _marks: Control
var _title: Label
var _release: Button
var _detail_scroll: ScrollContainer
var _detail_body: VBoxContainer
var _records: Array[Dictionary]
var _ready_count := 0
var _active_button: Button
var _record: Dictionary = {}
var _pinned := false
var _keyboard_preview := false
var _departed := 0.0
var _pointer := Vector2.INF

func setup(view: Control, cells: Array[Button]) -> void:
	_view = view
	_cells = cells
	name = "ChessBattleHistory"
	accessibility_name = "战斗记录"
	custom_minimum_size.x = WIDTH
	z_index = 67
	add_theme_stylebox_override("panel", UI.box(Color("1a1e24"), Color("625743"), 4, 6))
	scroll = UI.scroll(self)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", SEPARATION)
	scroll.add_child(rows)
	_build_overlay()
	_build_popover()
	_view.resized.connect(_place_popover)
	_cells[0].resized.connect(_marks.queue_redraw)
	_view.get_window().mouse_exited.connect(_pointer_left_window)
	set_process(false)

func _build_overlay() -> void:
	_screen_copy = BackBufferCopy.new()
	_screen_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_screen_copy.z_index = 64
	_view.add_child(_screen_copy)
	_screen_copy.hide()
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D battle_screen : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec3 scene = texture(battle_screen, SCREEN_UV).rgb;
	float gray = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(gray * 0.72), 1.0);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	_shade = ColorRect.new()
	_shade.name = "ChessHistoryShade"
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.material = material
	_shade.z_index = 65
	_view.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	_marks = Control.new()
	_marks.name = "ChessHistoryMarks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.z_index = 66
	_view.add_child(_marks)
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	_marks.hide()

func _build_popover() -> void:
	popover = PanelContainer.new()
	popover.name = "ChessHistoryDetail"
	popover.mouse_filter = Control.MOUSE_FILTER_STOP
	popover.z_index = 68
	var style := UI.box(Color("22262c"), UI.GOLD, 10, 6)
	style.shadow_size = 6
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	popover.add_theme_stylebox_override("panel", style)
	_view.add_child(popover)
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popover.add_child(body)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(heading)
	_title = UI.label(heading, "", 17, UI.GOLD, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_release = UI.button(heading, "取消固定", close_history)
	_release.custom_minimum_size.y = 28
	_release.add_theme_font_size_override("font_size", 13)
	_detail_scroll = UI.scroll(body)
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_detail_body = VBoxContainer.new()
	_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.add_child(_detail_body)
	_detail_body.minimum_size_changed.connect(func(): _place_popover.call_deferred())
	popover.hide()

func show_through(records: Array[Dictionary]) -> void:
	_records = records
	_ready_count = records.size()
	if not popover.visible:
		_flush_records()

func _flush_records() -> void:
	if shown_count >= _ready_count:
		return
	var previous_y := scroll.scroll_vertical
	for index in range(shown_count, _ready_count):
		_add_record(_records[index])
	var added_height := (_ready_count - shown_count) * (ENTRY_SIZE + SEPARATION)
	shown_count = _ready_count
	if previous_y > 0:
		_restore_scroll.call_deferred(previous_y + added_height)

func _restore_scroll(y: int) -> void:
	scroll.scroll_vertical = y

func landing_rect() -> Rect2:
	return Rect2(scroll.get_global_rect().position, Vector2(scroll.size.x, ENTRY_SIZE))

func _add_record(record: Dictionary) -> void:
	var button := Button.new()
	button.custom_minimum_size.y = ENTRY_SIZE
	button.accessibility_name = _record_title(record)
	var accent := UI.GREEN if record.side == Battle.PLAYER else UI.ORANGE
	var normal := UI.box(Color("2b2f37"), accent, 2, 4)
	var selected := UI.box(Color("65502f"), accent, 2, 4)
	normal.border_width_left = 3
	selected.border_width_left = 3
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", selected)
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("hover_pressed", selected)
	button.toggle_mode = true
	var icon: Control
	match record.kind:
		"card":
			var card: Dictionary = record.card
			button.accessibility_description = UI.Marks.description(card)
			icon = UI.art(button, card, Vector2.ZERO)
		"attack":
			icon = Inventory.item_image(ATTACK_ICON)
			button.add_child(icon)
		"move":
			var arrow := UI.label(button, "↗", 25, accent)
			arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			icon = arrow
		_:
			icon = Inventory.item_image(EFFECT_ICON)
			button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 5
	icon.offset_top = 4
	icon.offset_right = -4
	icon.offset_bottom = -4
	rows.add_child(button)
	rows.move_child(button, 0)
	button.mouse_entered.connect(_hover_record.bind(button, record))
	button.focus_entered.connect(_focus_record.bind(button, record))
	button.focus_exited.connect(_leave_focus.bind(button))
	button.pressed.connect(_toggle_record.bind(button, record))

func _hover_record(button: Button, record: Dictionary) -> void:
	if not _pinned:
		_show_record(button, record, false)

func _focus_record(button: Button, record: Dictionary) -> void:
	if not _pinned and not button.is_hovered():
		_show_record(button, record, true)

func _leave_focus(button: Button) -> void:
	if button == _active_button and _keyboard_preview and not _pinned:
		_keyboard_preview = false
		_departed = DEPARTURE_DELAY

func _toggle_record(button: Button, record: Dictionary) -> void:
	if _pinned and button == _active_button:
		close_history()
	else:
		_pinned = true
		_show_record(button, record, false)

func _show_record(button: Button, record: Dictionary, keyboard: bool) -> void:
	if is_instance_valid(_active_button):
		_active_button.set_pressed_no_signal(false)
	_active_button = button
	_active_button.set_pressed_no_signal(true)
	_keyboard_preview = keyboard
	_departed = 0.0
	_record = record
	_title.text = _record_title(record)
	_release.visible = _pinned
	UI.clear(_detail_body)
	if record.kind == "card":
		UI.label(_detail_body, UI.Marks.summary(record.card), 14, UI.GOLD, true)
	for line in _detail_lines(record):
		UI.label(_detail_body, line, 15, UI.INK, true)
	_detail_scroll.scroll_vertical = 0
	popover.show()
	_screen_copy.show()
	_shade.show()
	_marks.show()
	_marks.queue_redraw()
	_place_popover()
	_place_popover.call_deferred()
	set_process(true)

func close_history() -> void:
	if not popover.visible:
		return
	if _release.has_focus() and is_instance_valid(_active_button):
		_active_button.grab_focus()
	_active_button.set_pressed_no_signal(false)
	_active_button = null
	_record = {}
	_pinned = false
	_keyboard_preview = false
	popover.hide()
	_screen_copy.hide()
	_shade.hide()
	_marks.hide()
	set_process(false)
	_flush_records()

func _pointer_left_window() -> void:
	if popover.visible and not _pinned and not _keyboard_preview:
		close_history()

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = get_canvas_transform().affine_inverse() * event.position

func _process(delta: float) -> void:
	if _pinned or _keyboard_preview:
		return
	if get_global_rect().has_point(_pointer) or popover.get_global_rect().has_point(_pointer):
		_departed = 0.0
	else:
		_departed += delta
		if _departed >= DEPARTURE_DELAY:
			close_history()

func _place_popover() -> void:
	if not popover.visible:
		return
	var width := minf(268.0, _view.size.x - WIDTH - 24.0)
	var height := minf(_view.size.y * 0.56, _detail_body.get_combined_minimum_size().y)
	_detail_scroll.custom_minimum_size.y = height
	popover.size = Vector2(width, 0)
	var origin := _view.get_global_transform().affine_inverse() * _active_button.get_global_rect().position
	var rail_end := _view.get_global_transform().affine_inverse() * get_global_rect().end
	popover.position = Vector2(rail_end.x + 6.0,
		clampf(origin.y, 8.0, maxf(8.0, _view.size.y - popover.size.y - 8.0)))
	_marks.queue_redraw()

static func _record_title(record: Dictionary) -> String:
	match record.kind:
		"card":
			return record.card.name
		"attack":
			return "普通攻击"
		"move":
			return "普通移动"
	return record.title

static func _detail_lines(record: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var hit: Dictionary = record.get("attack", {})
	var movement: Dictionary = record.get("movement", {})
	if not hit.is_empty():
		lines.append("%s → %s" % [hit.attacker.name, hit.defender.name])
		lines.append("%s → %s" % [_position_name(hit.from), _position_name(hit.target)])
		lines.append("%s · %s" % [hit.defender.name, _hit_text(hit)])
		if not hit.retaliation.is_empty():
			lines.append("反击 · %s · %s" % [hit.attacker.name, _hit_text(hit.retaliation)])
		if hit.get("occupied", false):
			lines.append("%s占据%s" % [hit.attacker.name, _position_name(hit.target)])
	elif not movement.is_empty():
		var distance: int = movement.distance if movement.via < 0 else 2
		lines.append(movement.mover.name)
		lines.append("%s → %s" % [_position_name(movement.from), _position_name(movement.target)])
		lines.append("移动 %d 格" % distance)
	elif record.kind == "card":
		var source := "我方" if record.side == Battle.PLAYER else "敌方"
		lines.append("%s打出此牌" % source)
	elif record.has("text"):
		lines.append(record.text)
	for result: Dictionary in record.effects:
		lines.append("%s · %s" % [result.name, result.summary])
	for relic: Dictionary in record.get("relics", []):
		lines.append("遗器 · %s\n%s" % [relic.title, relic.text])
	return lines

static func _hit_text(hit: Dictionary) -> String:
	var parts: Array[String] = ["%d 点伤害" % hit.damage]
	if hit.hp_loss > 0:
		parts.append("生命 −%d" % hit.hp_loss)
	if hit.armor_loss > 0:
		parts.append("护甲抵挡 %d 点" % hit.armor_loss)
	if hit.get("slowed", false):
		parts.append("减速")
	if hit.lethal:
		parts.append("倒下")
	return " · ".join(parts)

static func _position_name(square: int) -> String:
	return ("敌方" if square < Battle.COLS * 2 else "我方") + Battle.square_name(square)

func _draw_marks() -> void:
	var labels := {}
	for effect: Dictionary in _record.get("effects", []):
		labels[effect.square] = "效果"
	var hit: Dictionary = _record.get("attack", {})
	var movement: Dictionary = _record.get("movement", {})
	if not hit.is_empty():
		labels[hit.from] = "攻击" if not hit.has("spell") else "施法"
		labels[hit.target] = "受击"
		_draw_route([hit.from, hit.target], false)
	elif not movement.is_empty():
		labels[movement.from] = "起点"
		labels[movement.target] = "终点"
		var route: Array[int] = [movement.from, movement.target]
		if movement.via >= 0:
			route.insert(1, movement.via)
		_draw_route(route, true)
	for square: int in labels:
		var rect := _cell_rect(square).grow(-3.0)
		_marks.draw_rect(rect, UI.GOLD, false, 2.0, true)
		var label: String = labels[square]
		var font := get_theme_font("font")
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var badge := Rect2(rect.end.x - text_size.x - 15.0, rect.position.y + 5.0, text_size.x + 10.0, 22.0)
		_marks.draw_rect(badge, Color("3e3220"))
		_marks.draw_string(font, badge.position + Vector2(5.0, 16.0), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.GOLD)

func _cell_rect(square: int) -> Rect2:
	var transform := _marks.get_global_transform_with_canvas().affine_inverse() * _cells[square].get_global_transform_with_canvas()
	return transform * Rect2(Vector2.ZERO, _cells[square].size)

func _draw_route(route: Array[int], dashed: bool) -> void:
	var points := PackedVector2Array()
	var popover_edge := _marks.get_global_transform_with_canvas().affine_inverse() \
		* (popover.get_global_transform_with_canvas() * Vector2(popover.size.x, 0.0))
	for square in route:
		var cell := _cell_rect(square)
		var point := cell.get_center()
		if point.x < popover_edge.x:
			point.x = minf(cell.end.x - 14.0, popover_edge.x + 15.0)
		points.append(point)
	var last := points.size() - 1
	var direction := points[last - 1].direction_to(points[last])
	points[0] += points[0].direction_to(points[1]) * 24.0
	points[last] -= direction * 24.0
	for index in last:
		if dashed:
			_marks.draw_dashed_line(points[index], points[index + 1], UI.GOLD, 2.4, 8.0, true, true)
		else:
			_marks.draw_line(points[index], points[index + 1], UI.GOLD, 2.4, true)
	var base := points[last] - direction * 10.0
	var side := direction.orthogonal() * 5.0
	_marks.draw_colored_polygon(PackedVector2Array([points[last] + direction, base + side, base - side]), UI.GOLD)

static func summary(play: Dictionary, limit: int = 0) -> String:
	var lines: Array[String] = []
	for result in play.effects:
		if limit > 0 and lines.size() >= limit:
			lines.append("另有 %d 个目标" % (play.effects.size() - limit))
			break
		lines.append("%s · %s" % [result.name, result.summary])
	return "\n".join(lines)

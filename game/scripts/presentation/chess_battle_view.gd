extends Control

signal acted
signal attack_impact(cue: String)
signal card_dealt(cue: String)
signal retreat_requested
signal menu_requested

const Battle = preload("res://scripts/domain/chess_battle.gd")
const AttackEffect = preload("res://scripts/presentation/chess_attack_effect.gd")
const Impact = preload("res://scripts/presentation/chess_impact.gd")
const MovementEffect = preload("res://scripts/presentation/chess_movement_effect.gd")
const Diorama = preload("res://scripts/presentation/chess_diorama.gd")
const CardTable = preload("res://scripts/presentation/card_table.gd")
const Feeder = preload("res://scripts/presentation/deck_feeder.gd")
const EquipmentEffect = preload("res://scripts/presentation/chess_equipment_effect.gd")
const StatGainEffect = preload("res://scripts/presentation/chess_stat_gain_effect.gd")
const TargetArrow = preload("res://scripts/presentation/chess_target_arrow.gd")
const CardHistory = preload("res://scripts/presentation/chess_card_history.gd")
const RangeDiagram = preload("res://scripts/presentation/chess_range_diagram.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const UI = preload("res://scripts/presentation/card_ui.gd")
const CROWN = preload("res://assets/ui/crown-badge.svg")
const ATTACK_ICON = preload("res://assets/ui/chess-attack.png")
const HEALTH_ICON = preload("res://assets/ui/chess-health.png")
const ARMOR_ICON = preload("res://assets/ui/chess-armor.png")
const RETREAT_ICON = preload("res://assets/ui/chess-retreat.svg")
const MENU_ICON = preload("res://assets/ui/story-main-menu.svg")
const CARD_BACK = preload("res://assets/ui/lantern-card-back-slate.png")
const MANA_CRYSTAL = preload("res://assets/ui/mana-crystal.png")
const INK := Color("101e2b")
const PANEL := Color("101e2be8")
const HAIRLINE := Color("b9c9d026")
const JADE := Color("9bc7b8")
const BRASS := Color("d9bc85")
const CLAY := Color("e6a58b")
const MANA_LIT = Color("abcedb")
const MANA_SPENT = Color("63798d")
const STAT_SIZE = 38
const STAT_INSET = 6
const SLOT_LABELS = {"weapon": "武器", "armor": "防具", "accessory": "饰品"}
const SLOT_ICONS = {"weapon": "trail_blade", "armor": "padded_coat", "accessory": "lamp_charm"}
const HAND_CARD_WIDTH = 114.0
const HAND_CARD_HEIGHT = HAND_CARD_WIDTH * 7.0 / 5.0
const HAND_GUIDE = "点棋子移动或攻击，点手牌出牌"
const CARD_STAT_SIZE = 29
const DECK_CARD_SIZE = Vector2(72.0, 72.0 * 7.0 / 5.0)
const DECK_STACK_OFFSET = Vector2(1, 2)
const DRAW_LIFT = 0.095
const DRAW_LAND = 0.48
const DRAW_DURATION = 0.71
const DRAW_STAGGER = 0.14
const ENEMY_CARD_HOLD = 1.25
const ENEMY_CARD_FLIGHT = 0.32
const CARD_TINTS = {"partner": Color("2d3542"), "weapon": Color("494033"),
	"armor": Color("494033"), "accessory": Color("494033"), "spell": Color("3a4659")}
const AIM_TINTS = {"move": Color("ffd690"), "attack": Color("ff806b"), "damage": Color("ffad93"), "relocate": Color("d9bcff"),
	"heal": Color("a9e9bf")}

var battle: RefCounted
var cells: Array[Button] = []
var selected_square := -1
var selected_card := -1
var turn_banner: PanelContainer
var turn_banner_text: Label
var turn_banner_tween: Tween
var displayed_turn := -1
var retreat: Button
var menu: Button
var cancel_target: Button
var end_turn_button: Button
var enemy_deck_back: TextureRect
var enemy_cards: Label
var enemy_mana_ratio: Label
var mana_ratio: Label
var mana_row: VBoxContainer
var battlefield: HBoxContainer
var rail: VBoxContainer
var hand_dock: PanelContainer
var mana_crystals: Array[TextureRect] = []
var hand: Control
var pile: Label
var deck_layers: Array[TextureRect] = []
var empty_deck: Panel
var hand_label: Label
var hand_status: Label
var hand_buttons: Array[Button] = []
var hand_ids: Array = []
var hand_generation := 0
var pending_animation := 0
var draws_before_departure := 0
var lifting_from_deck := 0
var fan_expansion := 0.0
var hovered := -1
var animating: Array[int] = []
var hover_detail: PanelContainer
var hover_detail_body: VBoxContainer
var detail_serial := 0
var detail_kind := ""
var detail_index := -1
var detail_slot := ""
var attack_effect: AttackEffect
var falls := {}
var stage := Diorama.new()
var flight_table := CardTable.new()
var feeder := Feeder.new()
var movement_effect: MovementEffect
var equipment_effect: EquipmentEffect
var stat_gain_effect: StatGainEffect
var stat_gain_overlay: StatGainEffect
var armor_after_action: Array[Dictionary] = []
var reduce_movement := false
var aim_arrow: TargetArrow
var aim_kind := ""
var aim_targets := {}
var aim_pointer := Vector2.INF
var aim_keyboard := false
var card_history: CardHistory
var reveal_card: Panel
var pending_reveal := false
var revealed_card_count := 0

func setup(model: RefCounted, scene: Texture2D, reduced_motion: bool = false) -> void:
	name = "ChessBattle"
	battle = model
	reduce_movement = reduced_motion
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color("161c26")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if scene != null:
		var image := TextureRect.new()
		image.texture = scene
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.modulate.a = 0.28
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(image)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := MarginContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 15)
	var layout := Control.new()
	frame.add_child(layout)
	battlefield = HBoxContainer.new()
	battlefield.add_theme_constant_override("separation", 10)
	layout.add_child(battlefield)
	battlefield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_history = CardHistory.new()
	battlefield.add_child(card_history)
	var board_panel := UI.panel(battlefield)
	var board_frame := board_panel.get_parent() as Control
	board_frame.add_theme_stylebox_override("panel", UI.box(PANEL, HAIRLINE, 9, 14))
	board_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid_frame := PanelContainer.new()
	grid_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	grid_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_panel.add_child(grid_frame)
	grid_frame.add_child(stage)
	stage.setup(reduce_movement)
	var grid := GridContainer.new()
	grid.name = "ChessGrid"
	grid.columns = Battle.COLS
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	var playable := MarginContainer.new()
	playable.add_theme_constant_override("margin_left",Diorama.SIDE)
	playable.add_theme_constant_override("margin_right",Diorama.SIDE)
	playable.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_frame.add_child(playable)
	playable.add_child(grid)
	for square in Battle.ROWS * Battle.COLS:
		var tile := UI.button(grid, "", _select_tile.bind(square))
		tile.name = "ChessSquare%d" % square
		tile.custom_minimum_size = Vector2(102, 88)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.mouse_entered.connect(_hover_tile.bind(square))
		tile.mouse_exited.connect(_unhover_tile.bind(square))
		tile.gui_input.connect(_tile_mouse_input.bind(square))
		tile.focus_entered.connect(_refresh_aim_after_layout)
		cells.append(tile)
	grid.resized.connect(_refresh_aim_after_layout)
	_build_battle_controls(battlefield)
	card_history.setup(self, cells)
	card_history.add_theme_stylebox_override("panel", UI.box(PANEL, HAIRLINE, 4, 12))

	var footer := UI.panel(layout)
	hand_dock = footer.get_parent()
	hand_dock.name = "HandDock"
	hand_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hand_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hand_dock.add_theme_stylebox_override("panel", UI.box(PANEL, HAIRLINE, 10, 14))
	var hand_header := HBoxContainer.new()
	footer.add_child(hand_header)
	hand_label = UI.label(hand_header, "", 18, BRASS)
	hand_label.name = "ChessHandCount"
	hand_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_status = UI.label(hand_header, HAND_GUIDE, 17, UI.INK)
	hand_status.name = "ChessHandStatus"
	var hand_table := HBoxContainer.new()
	footer.add_child(hand_table)
	hand = Control.new()
	hand.name = "ChessHand"
	hand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand.resized.connect(_queue_fan)
	hand_table.add_child(hand)
	_build_deck(hand_table)
	add_child(flight_table)
	flight_table.setup()
	flight_table.z_index = 28
	flight_table.hide()
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_frame.add_child(center)
	turn_banner = PanelContainer.new()
	turn_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_banner.custom_minimum_size = Vector2(300, 68)
	center.add_child(turn_banner)
	turn_banner_text = UI.label(turn_banner, "", 30, UI.GOLD)
	turn_banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_banner_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_banner.hide()
	hover_detail = PanelContainer.new()
	hover_detail.name = "ChessHoverDetail"
	hover_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_detail.custom_minimum_size = Vector2(300, 0)
	hover_detail.z_index = 60
	hover_detail.hide()
	hover_detail.add_theme_stylebox_override("panel", UI.box(Color("101e2bfa"), Color(BRASS, 0.45), 12, 14))
	add_child(hover_detail)
	hover_detail_body = VBoxContainer.new()
	hover_detail_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_detail_body.add_theme_constant_override("separation", 4)
	hover_detail.add_child(hover_detail_body)
	aim_arrow = TargetArrow.new()
	add_child(aim_arrow)
	aim_pointer = get_viewport().get_mouse_position()
	get_window().mouse_exited.connect(_clear_aim_pointer)
	card_history.popover.visibility_changed.connect(_history_visibility_changed)
	resized.connect(_fit_battle_layout)
	hand_dock.minimum_size_changed.connect(_dock_hand)
	_fit_battle_layout()
	render()
	var opening_armor: Array[Dictionary] = battle.take_armor_gains()
	if not opening_armor.is_empty():
		_present_stat_gain({"armor_gains": opening_armor}, Vector2.INF)

func _fit_battle_layout() -> void:
	rail.custom_minimum_size.x = clampf(roundf(size.x * 0.08), 112, 152)
	hand.custom_minimum_size.y = clampf(roundf(size.y * 0.197), 177, 202)
	_dock_hand()
	if hover_detail.visible:
		_hide_detail()
	_refresh_aim_after_layout()

func _dock_hand() -> void:
	var depth := ceilf(hand_dock.get_combined_minimum_size().y)
	hand_dock.offset_top = -depth
	hand_dock.offset_bottom = 0
	battlefield.offset_bottom = -depth - 9

func _show_turn_banner() -> void:
	if not battle.outcome.is_empty():
		turn_banner.hide()
		return
	if displayed_turn == battle.turn:
		return
	displayed_turn = battle.turn
	if turn_banner_tween != null:
		turn_banner_tween.kill()
	var player_turn := displayed_turn == Battle.PLAYER
	var accent := JADE if player_turn else CLAY
	turn_banner.add_theme_stylebox_override("panel", UI.box(PANEL, Color(accent, 0.45), 18, 14))
	turn_banner_text.add_theme_color_override("font_color", accent)
	turn_banner_text.text = "我方回合" if player_turn else "敌方回合"
	turn_banner.modulate.a = 0.0
	turn_banner.show()
	turn_banner_tween = create_tween()
	turn_banner_tween.tween_property(turn_banner, "modulate:a", 1.0, 0.14)
	turn_banner_tween.tween_interval(0.55)
	turn_banner_tween.tween_property(turn_banner, "modulate:a", 0.0, 0.22)
	turn_banner_tween.tween_callback(turn_banner.hide)

func render(hold_square: int = -1, hold_board: bool = false) -> void:
	if _is_board_effect_playing():
		return
	var usable: bool = battle.can_act()
	menu.disabled = false
	retreat.disabled = not usable or not battle.can_retreat()
	end_turn_button.disabled = not usable
	end_turn_button.text = "敌方回合" if battle.turn == Battle.ENEMY else "结束回合"
	cancel_target.visible = usable and (selected_card >= 0 or selected_square >= 0)
	var legal := _legal()
	var picked := _selected_card_definition()
	aim_kind = _aim_kind(picked)
	aim_targets = legal
	if not hold_board:
		stage.sync(battle.board,selected_square,hold_square)
	for square in cells.size():
		if hold_board or square == hold_square:
			cells[square].disabled = true
			continue
		_render_tile(cells[square], square, legal.get(square, ""))
	hand_status.text = _default_hand_status()
	_render_hand()
	_update_enemy_resources()
	_update_draw_counts()
	_update_mana_display()
	if detail_kind == "unit" and hover_detail.visible:
		if selected_square >= 0 or battle.board[detail_index].is_empty():
			_hide_detail()
		else:
			_show_unit_detail(detail_index, detail_slot)
	if not pending_reveal:
		revealed_card_count = battle.played_cards.size()
		card_history.show_through(battle.battle_history)
	_show_turn_banner()
	_update_aim()

func is_attack_playing() -> bool:
	return attack_effect != null

func is_action_playing() -> bool:
	return _is_board_effect_playing() or pending_reveal

func _is_board_effect_playing() -> bool:
	return is_attack_playing() or movement_effect != null or stat_gain_effect != null or equipment_effect != null or not falls.is_empty()

func present_action() -> void:
	if is_action_playing():
		return
	var event: Dictionary = battle.take_attack()
	if event.is_empty():
		event = battle.take_movement()
	if event.is_empty():
		event = battle.take_healing()
	var armor: Array[Dictionary] = battle.take_armor_gains()
	var count: int = battle.played_cards.size()
	if not armor.is_empty():
		event["armor_gains"] = armor
	var play: Dictionary = battle.played_cards[-1] if count > revealed_card_count else {}
	if not play.get("slot", "").is_empty():
		event = {"equipment": play, "target": play.target, "gains": event}
	# An empty draw pile can remove several actors on one beat, including a
	# commander. There is no incoming attack in this case. Keep the previous
	# figures on stage until their farewell, then show any other changes.
	if not event.has("attacker") and play.is_empty() and _present_fatigue(event):
		return
	if not play.is_empty() and play.side == Battle.ENEMY:
		_present_enemy_card(play, event)
	else:
		_present_board_event(event)

func _present_board_event(event: Dictionary, healing_origin: Vector2 = Vector2.INF) -> void:
	if event.is_empty():
		render()
	elif event.has("equipment"):
		_present_equipment(event.equipment, event.gains)
	elif event.has("mover"):
		armor_after_action.assign(event.get("armor_gains", []))
		_present_movement(event)
	elif event.has("attacker"):
		armor_after_action.assign(event.get("armor_gains", []))
		_present_attack(event)
	else:
		_present_stat_gain(event, healing_origin)

func _lock_board_action() -> void:
	aim_kind = ""
	aim_arrow.clear_preview()
	cancel_target.hide()
	hand_status.text = "敌方行动中" if battle.turn == Battle.ENEMY else "行动中"
	_hide_detail()
	_hide_turn_banner()
	menu.disabled = true
	retreat.disabled = true
	end_turn_button.disabled = true
	end_turn_button.text = "敌方回合" if battle.turn == Battle.ENEMY else "结束回合"
	for tile in cells:
		tile.disabled = true
	for button in hand_buttons:
		button.disabled = true
	_update_enemy_resources()

func _present_attack(event: Dictionary) -> void:
	for gain in armor_after_action:
		var uid: int = battle.board[gain.square].uid
		if uid == event.defender.uid:
			gain.before = event.armor
		elif uid == event.attacker.uid and not event.retaliation.is_empty():
			gain.before = event.retaliation.armor
	_lock_board_action()
	for square in cells.size():
		_render_tile(cells[square], square, "", square == event.from or square == event.target, false,
			_face_before_gains(square, event))
		cells[square].disabled = true
	attack_effect = AttackEffect.new()
	if event.has("spell"):
		_render_hand()
		_update_draw_counts()
		_update_mana_display()
	add_child(attack_effect)
	attack_effect.pose_changed.connect(stage.attack_pose.bind(attack_effect))
	attack_effect.impact.connect(attack_impact.emit)
	attack_effect.finished.connect(_finish_attack)
	attack_effect.play(event, cells[event.from], cells[event.target], _build_piece_face, reduce_movement, battle.outcome)

func _present_fatigue(event: Dictionary) -> bool:
	var final: bool = battle.outcome in ["victory", "defeat"]
	if not final and (battle.battle_history.is_empty() or battle.battle_history.back().get("title") != "疲劳"):
		return false
	var length := 0.0
	var leader: Dictionary = battle.commanders[Battle.PLAYER if battle.outcome == "defeat" else Battle.ENEMY]
	for square in stage.actors:
		var uid: int = stage.actors[square].uid
		if battle.board.any(func(unit): return unit.get("uid") == uid):
			continue
		var fx := Impact.new()
		fx.z_index = 10
		add_child(fx)
		fx.setup("fatigue", battle.outcome if final and leader.uid == uid else "minor", reduce_movement, leader.name)
		length = maxf(length, fx.lifetime())
		falls[square] = fx
	if falls.is_empty():
		return false
	_lock_board_action()
	hand_status.text = "牌库已空，承受疲劳伤害"
	var tween := create_tween()
	tween.tween_method(_fade_fallen, 0.0, length, length)
	tween.tween_callback(func():
		for square in falls:
			cells[square].modulate.a = 1.0
			falls[square].queue_free()
		falls.clear()
		_present_board_event(event))
	return true

func _fade_fallen(seconds: float) -> void:
	for square in falls:
		var fx: Impact = falls[square]
		var cell := cells[square]
		var point := get_global_transform().affine_inverse() * cell.get_global_rect().get_center()
		fx.seek(seconds, point - Vector2(cell.size.x * 0.24, 0))
		var fade := smoothstep(0.04, 0.18 if reduce_movement else 0.42, seconds)
		cell.modulate.a = 1.0 - fade
		stage.fall(square, fade)

func _present_movement(event: Dictionary) -> void:
	_lock_board_action()
	for square in cells.size():
		_render_tile(cells[square], square, "", square == event.from or square == event.target, true)
		cells[square].disabled = true
	movement_effect = MovementEffect.new()
	if not event.spell.is_empty():
		_render_hand()
		_update_draw_counts()
		_update_mana_display()
	add_child(movement_effect)
	movement_effect.pose_changed.connect(stage.move_pose.bind(movement_effect,event.from))
	movement_effect.finished.connect(_finish_movement)
	var via: Control = cells[event.via] if event.via >= 0 else null
	movement_effect.play(event, cells[event.from], cells[event.target], via, _face_before_gains(event.target, event),
		_build_piece_face, reduce_movement)

func _present_equipment(play: Dictionary, gains: Dictionary) -> void:
	_lock_board_action()
	equipment_effect = EquipmentEffect.new()
	add_child(equipment_effect)
	equipment_effect.contact.connect(_land_equipment.bind(int(play.target), gains))
	equipment_effect.play(cells[play.target], play.slot, reduce_movement)

func _land_equipment(target: int, gains: Dictionary) -> void:
	equipment_effect = null
	render()
	if not gains.is_empty():
		_create_stat_gain_overlay().play(gains, Vector2.ZERO, cells, reduce_movement, true)
	await get_tree().process_frame
	if not aim_keyboard and aim_pointer.is_finite():
		var pointer := get_canvas_transform().affine_inverse() * aim_pointer
		if cells[target].get_global_rect().has_point(pointer):
			_inspect_tile_at(target, pointer)

func _face_before_gains(square: int, event: Dictionary) -> Dictionary:
	var unit: Dictionary = battle.board[square]
	for gain: Dictionary in event.get("armor_gains", []):
		if gain.square == square:
			unit = unit.duplicate()
			unit.armor = gain.before
			break
	for heal: Dictionary in event.get("restored", []):
		if heal.square == square:
			unit = unit.duplicate()
			unit.hp -= heal.amount
			break
	return unit

func _present_stat_gain(event: Dictionary, origin: Vector2) -> void:
	stage.sync(battle.board,selected_square)
	if event.has("restored") and origin == Vector2.INF:
		origin = _card_aim_point(hand_buttons[event.card_index]) if event.card_index < hand_buttons.size() \
			else get_global_transform().affine_inverse() * card_history.landing_rect().get_center()
	_lock_board_action()
	for square in cells.size():
		_render_tile(cells[square], square, "", false, false, _face_before_gains(square, event))
		cells[square].disabled = true
	stat_gain_effect = _create_stat_gain_overlay()
	_render_hand()
	_update_draw_counts()
	_update_mana_display()
	stat_gain_effect.contact.connect(_show_stat_gain_result)
	stat_gain_effect.released.connect(_finish_stat_gain)
	stat_gain_effect.play(event, origin, cells, reduce_movement)

func _create_stat_gain_overlay() -> StatGainEffect:
	if is_instance_valid(stat_gain_overlay):
		stat_gain_overlay.hide()
		stat_gain_overlay.queue_free()
	stat_gain_overlay = StatGainEffect.new()
	add_child(stat_gain_overlay)
	return stat_gain_overlay

func _show_stat_gain_result() -> void:
	for square in cells.size():
		_render_tile(cells[square], square, "")
		cells[square].disabled = true

func _finish_stat_gain() -> void:
	stat_gain_effect = null
	render()

func _hide_turn_banner() -> void:
	if turn_banner_tween != null:
		turn_banner_tween.kill()
	turn_banner.hide()

func _present_enemy_card(play: Dictionary, event: Dictionary) -> void:
	pending_reveal = true
	_hide_detail()
	render(event.get("target", -1), event.has("mover") or event.has("restored")
		or event.has("armor_gains") or event.has("equipment"))
	_hide_turn_banner()
	menu.disabled = true
	hand_status.text = "敌方出牌"
	reveal_card = Panel.new()
	reveal_card.name = "EnemyCardReveal"
	reveal_card.z_index = 50
	reveal_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(reveal_card)
	_build_readonly_card(reveal_card, play.card, UI.ORANGE, "敌方出牌")
	_position_reveal(0.0)
	var animation := create_tween()
	animation.tween_interval(ENEMY_CARD_HOLD)
	animation.tween_method(_position_reveal, 0.0, 1.0, ENEMY_CARD_FLIGHT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	animation.tween_callback(_finish_card_reveal.bind(event))

func _position_reveal(progress: float) -> void:
	var large_scale := clampf(size.y / 435.0, 1.3, 2.0)
	var start := (size - reveal_card.size * large_scale) * 0.5
	var slot := card_history.landing_rect()
	var small_scale := minf(slot.size.x / reveal_card.size.x, slot.size.y / reveal_card.size.y)
	var landing := get_global_transform().affine_inverse() * slot.get_center() - reveal_card.size * small_scale * 0.5
	reveal_card.position = start.lerp(landing, progress)
	reveal_card.scale = Vector2.ONE * lerpf(large_scale, small_scale, progress)

func _finish_card_reveal(event: Dictionary) -> void:
	var healing_origin := _card_aim_point(reveal_card) if event.has("restored") else Vector2.INF
	reveal_card.hide()
	reveal_card.queue_free()
	reveal_card = null
	pending_reveal = false
	_present_board_event(event, healing_origin)

func _finish_attack() -> void:
	attack_effect.hide()
	attack_effect.queue_free()
	attack_effect = null
	_present_armor_after_action()

func _finish_movement() -> void:
	movement_effect.hide()
	movement_effect.queue_free()
	movement_effect = null
	_present_armor_after_action()

func _present_armor_after_action() -> void:
	var gains := armor_after_action
	armor_after_action = []
	if gains.is_empty():
		render()
	else:
		_present_stat_gain({"armor_gains": gains}, Vector2.INF)

func _legal() -> Dictionary:
	if not battle.can_act():
		return {}
	var result := {}
	if selected_card >= 0:
		var card := _selected_card_definition()
		var source := selected_square if Cards.requires_spell_source(card) else -1
		var target_kind := "support"
		if card.kind == "partner":
			target_kind = "deploy"
		elif card.has("relocate"):
			target_kind = "move"
		elif card.has("damage"):
			target_kind = "spell_hit"
		elif not Cards.equipment_slot(card).is_empty():
			target_kind = "equip"
		for square in battle.card_targets(Battle.PLAYER, selected_card, source):
			result[square] = target_kind
	elif selected_square >= 0 and battle.can_move_piece():
		return battle.moves(selected_square)
	return result

func _selected_card_definition() -> Dictionary:
	var cards: Array = battle.hands[Battle.PLAYER]
	if selected_card < 0 or selected_card >= cards.size():
		return {}
	return battle.definition(cards[selected_card])

func _selected_equipment_slot() -> String:
	return Cards.equipment_slot(_selected_card_definition())

func _aim_kind(card: Dictionary) -> String:
	if not battle.can_act():
		return ""
	if selected_card >= 0:
		if Cards.is_healing_card(card):
			return "heal"
		if card.get("kind") == "spell":
			if card.has("damage"):
				return "damage"
			if card.has("relocate"):
				return "relocate"
		return ""
	return "move" if selected_square >= 0 and battle.can_move_piece() else ""

func _card_aim_point(card: Control) -> Vector2:
	return aim_arrow.point_in_layer(card, Vector2(card.size.x * 0.5, 2.0))

func _aim_origin() -> Rect2:
	if selected_square >= 0:
		var tile := cells[selected_square]
		var portrait := tile.get_node_or_null("PieceFace/Identity/Portrait") as Control
		return aim_arrow.rect_in_layer(portrait if portrait != null and portrait.size.y > 0.0 else tile)
	return Rect2(_card_aim_point(hand_buttons[selected_card]), Vector2.ZERO)

func _refresh_aim_after_layout() -> void:
	_update_aim.call_deferred()

func _clear_aim_pointer() -> void:
	aim_pointer = Vector2.INF
	aim_keyboard = false
	_update_aim()

func _square_at_aim_point(point: Vector2) -> int:
	for index in cells.size():
		if aim_arrow.rect_in_layer(cells[index]).has_point(point):
			return index
	return -1

func _aim_shape(cue: String) -> int:
	match cue:
		"attack":
			return TargetArrow.Shape.ATTACK
		"move", "relocate":
			return TargetArrow.Shape.MOVE
	return TargetArrow.Shape.STANDARD

func _update_aim() -> void:
	if aim_arrow == null:
		return
	if aim_kind.is_empty() or is_action_playing() or not is_visible_in_tree() or card_history.popover.visible:
		aim_arrow.clear_preview()
		return
	var point := Vector2.INF
	var square := -1
	if aim_keyboard:
		square = cells.find(get_viewport().gui_get_focus_owner())
	elif aim_pointer != Vector2.INF:
		point = aim_arrow.get_global_transform_with_canvas().affine_inverse() * aim_pointer
		square = _square_at_aim_point(point)
	if square < 0 or square == selected_square:
		aim_arrow.clear_preview()
		hand_status.text = _default_hand_status()
		return
	var destination := aim_arrow.rect_in_layer(cells[square])
	var valid := aim_targets.has(square)
	if hover_detail.visible:
		_hide_detail()
	if turn_banner.visible:
		_hide_turn_banner()
	var cue := "attack" if aim_targets.get(square) == "attack" else aim_kind
	aim_arrow.aim(_aim_origin(), destination, destination.get_center() if aim_keyboard else point,
		AIM_TINTS[cue], valid, reduce_movement or aim_keyboard, _aim_shape(cue))
	hand_status.text = _default_hand_status() if valid else _aim_problem(square)

func _default_hand_status() -> String:
	if battle.turn == Battle.ENEMY:
		return "等待敌方行动"
	if selected_card >= 0:
		if aim_targets.is_empty():
			return "当前没有合法目标。"
		var card := _selected_card_definition()
		var target := "空格" if card.kind == "partner" or card.has("relocate") else "棋子"
		return "%s   ·   点高亮%s" % [card.name, target]
	if selected_square >= 0:
		if aim_targets.is_empty():
			return "可选择法术牌，或取消选择"
		return "点高亮空格移动，或点高亮敌人攻击"
	return HAND_GUIDE if battle.can_move_piece() else "本回合已行动，仍可出牌"

func _aim_problem(square: int) -> String:
	var reason: String = battle.targeting_problem(selected_square, square, _selected_card_definition())
	return reason if not reason.is_empty() else "请选择高亮目标。"

func _cancel_aim() -> void:
	if selected_card < 0 and selected_square < 0:
		return
	selected_square = -1
	selected_card = -1
	_hide_detail()
	render()
	if not aim_keyboard and aim_pointer.is_finite():
		var square := _square_at_aim_point(aim_arrow.get_global_transform_with_canvas().affine_inverse() * aim_pointer)
		if square >= 0:
			_inspect_tile_at(square, get_canvas_transform().affine_inverse() * aim_pointer)

func _input(event: InputEvent) -> void:
	if aim_arrow == null:
		return
	if card_history.popover.visible and not event.is_echo() and event.is_action_pressed("ui_cancel"):
		card_history.close_history()
		get_viewport().set_input_as_handled()
		return
	var has_aim := selected_card >= 0 or selected_square >= 0
	if has_aim and not is_action_playing() and not event.is_echo() and event.is_action_pressed("ui_cancel"):
		_cancel_aim()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventScreenTouch:
		aim_keyboard = false
		aim_pointer = event.position
		if has_aim and not is_action_playing() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_aim()
			get_viewport().set_input_as_handled()
		else:
			_update_aim()
	elif event is InputEventKey and (event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev")
			or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")
			or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")):
		aim_keyboard = true
		_refresh_aim_after_layout()

func _select_tile(square: int) -> void:
	if is_action_playing() or not battle.can_act():
		return
	var legal := _legal()
	var picked := _selected_card_definition()
	var needs_source := Cards.requires_spell_source(picked)
	if legal.has(square):
		var source := selected_square if needs_source else -1
		var accepted: bool = battle.play(selected_card, square, Battle.PLAYER, source) \
			if selected_card >= 0 else battle.move(selected_square, square)
		if accepted:
			if not aim_kind.is_empty() and legal.get(square) != "attack":
				aim_arrow.confirm(_aim_origin(), aim_arrow.rect_in_layer(cells[square]), AIM_TINTS[aim_kind],
					reduce_movement, _aim_shape(aim_kind))
			_notify_action()
		return
	if square == selected_square:
		_cancel_aim()
		return
	var unit: Dictionary = battle.board[square]
	if unit.get("side", -1) == Battle.PLAYER and not Cards.weapon_fits(picked, unit):
		hand_status.text = "「%s」仅%s棋子可装备。" % [picked.name.get_slice(" · ", 0), Cards.attack_type(picked)]
		return
	if not aim_kind.is_empty() and (unit.get("side", -1) != Battle.PLAYER or selected_card >= 0 and not needs_source):
		hand_status.text = _aim_problem(square)
		return
	if not unit.is_empty():
		selected_card = -1
		selected_square = square if selected_square != square and unit.side == Battle.PLAYER else -1
		render()

func _select_card(index: int) -> void:
	if is_action_playing() or not battle.can_act() or _card_is_drawing(index):
		return
	var card: Dictionary = battle.definition(hand_ids[index])
	if card.cost > battle.mana[Battle.PLAYER]:
		hand_status.text = "法力不足 · 需要 %d 点，当前 %d 点。" % [card.cost, battle.mana[Battle.PLAYER]]
		return
	if Cards.requires_spell_source(card):
		if selected_square < 0:
			selected_card = -1
			render()
			hand_status.text = "先选一枚友方棋子，再选择「%s」。" % card.name
			return
	else:
		selected_square = -1
	selected_card = -1 if selected_card == index else index
	if selected_card >= 0 and detail_kind == "card":
		_hide_detail()
	render()

func _notify_action() -> void:
	selected_square = -1
	selected_card = -1
	hovered = -1
	present_action()
	acted.emit()

func _icon_button(actions: HBoxContainer, node_name: String, label: String, icon: Texture2D, callback: Callable) -> Button:
	var button := UI.button(actions, "", callback)
	button.name = node_name
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 24)
	button.custom_minimum_size = Vector2(48, 40)
	button.tooltip_text = label
	button.accessibility_name = label
	_action_style(button)
	return button

func _action_style(button: Button, primary := false) -> void:
	var fill := BRASS if primary else PANEL
	var label := INK if primary else UI.INK
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", UI.box(fill, HAIRLINE, 6, 12))
	button.add_theme_stylebox_override("hover", UI.box(fill.lightened(0.1), Color(JADE, 0.45), 6, 12))
	button.add_theme_stylebox_override("pressed", UI.box(fill.darkened(0.12), Color(JADE, 0.5), 6, 12))
	button.add_theme_stylebox_override("disabled", UI.box(Color("263340"), HAIRLINE, 6, 12))
	button.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, JADE, 0, 12))
	for role in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(role, label)
	button.add_theme_color_override("font_disabled_color", UI.MUTED)

func _render_tile(tile: Button, square: int, action: String, hide_face: bool = false, hold_face: bool = false,
		displayed_unit: Dictionary = {}) -> void:
	var unit: Dictionary = battle.board[square] if displayed_unit.is_empty() else displayed_unit
	var empty := unit.is_empty()
	var row := floori(float(square) / Battle.COLS)
	var col := square % Battle.COLS
	var square_label := ("敌方" if row < 2 else "己方") + Battle.square_name(square)
	var tint := Color(INK, 0.14 if (row + col) % 2 == 0 else 0.30)
	var border := Color("bbd2db57")
	var enemy_action: Dictionary = battle.last_enemy_action
	var showcased: bool = pending_reveal and battle.played_cards[-1].effects.any(func(result): return result.square == square)
	var enemy_target: bool = showcased or not hide_face and square == enemy_action.get("target", -1)
	var highlighted := square == selected_square or not action.is_empty() or enemy_target
	if square == selected_square:
		tint = Color(JADE, 0.14)
		border = JADE
	elif action in ["attack", "spell_hit"]:
		tint = Color("b84f3538")
		border = CLAY
	elif not action.is_empty():
		tint = Color("66bca52b")
		border = Color(JADE, 0.8)
	elif enemy_target:
		tint = Color(CLAY, 0.11)
		border = CLAY
	elif not hide_face and square == enemy_action.get("from", -1):
		tint = Color(CLAY, 0.06)
	var style := UI.box(tint, border, 0, 10 if highlighted else 0)
	if not highlighted:
		# One hairline per shared edge. No frame around each vacant square.
		style.border_width_top = 0
		style.border_width_left = 0
		style.border_width_right = int(col < Battle.COLS - 1)
		style.border_width_bottom = int(row < Battle.ROWS - 1)
	else:
		style.set_expand_margin_all(-2.0)
		if square == selected_square:
			style.set_border_width_all(2)
	for state in ["normal", "disabled"]:
		tile.add_theme_stylebox_override(state, style)
	var hover_style := style.duplicate() as StyleBoxFlat
	hover_style.bg_color = Color(tint.lightened(0.3), 0.25)
	tile.add_theme_stylebox_override("hover", hover_style)
	tile.add_theme_stylebox_override("pressed", hover_style)
	tile.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, Color(BRASS, 0.72), 0, 10))
	tile.disabled = not battle.can_act() or empty and action.is_empty() and aim_kind.is_empty()
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not tile.disabled and (not empty or not action.is_empty()) else Control.CURSOR_ARROW
	if hold_face and not empty and not hide_face:
		var preview := tile.get_node_or_null("PieceFace/Identity/AttackPreview") as Control
		if preview != null:
			preview.hide()
		return
	UI.clear(tile)
	if hide_face:
		tile.text = ""
		tile.accessibility_name = square_label
		return
	if empty:
		tile.text = "登场" if action == "deploy" else "移动" if action == "move" else ""
		tile.add_theme_color_override("font_color", Color("c0ebd9"))
		tile.add_theme_font_size_override("font_size", 21)
		tile.accessibility_name = square_label + "空格" + tile.text
		return
	tile.text = ""
	_build_piece_face(tile, unit, action)
	var stats := "攻 %d · 血 %d/%d · 甲 %d" % [battle.attack_power(unit), unit.hp, unit.hp_max, unit.armor]
	var accessible_parts: Array[String] = [square_label, unit.name, Cards.attack_type(unit)]
	if unit.leader:
		accessible_parts.append("主战者")
	for slot in Gear.SLOTS:
		var item: Dictionary = battle.equipment_at(unit, slot)
		accessible_parts.append("%s %s" % [SLOT_LABELS[slot], item.get("name", "空槽")])
	accessible_parts.append(stats)
	tile.accessibility_name = " ".join(accessible_parts)

func _build_piece_face(tile: Control, unit: Dictionary, action: String) -> void:
	var content := HBoxContainer.new()
	content.name = "PieceFace"
	UI.button_body(tile, content, STAT_INSET)
	content.offset_right = -STAT_INSET - STAT_SIZE - 2
	content.add_theme_constant_override("separation", 8)
	var identity := VBoxContainer.new()
	identity.name = "Identity"
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_theme_constant_override("separation", 2)
	content.add_child(identity)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("separation", 3)
	identity.add_child(heading)
	if unit.leader:
		var crown_space := Control.new()
		crown_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crown_space.custom_minimum_size.x = 23
		heading.add_child(crown_space)
	var active := selected_square >= 0 and tile == cells[selected_square]
	var title := UI.label(heading, unit.name, 20, JADE if active else UI.INK)
	title.theme_type_variation = &"BrushHeading"
	title.add_theme_color_override("font_outline_color",Color("14141f"))
	title.add_theme_constant_override("outline_size",4)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var portrait := UI.art(identity, unit, Vector2.ZERO)
	portrait.name = "Portrait"
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Keep the portrait rectangle as a stable reticle and tooltip target.
	portrait.self_modulate.a = 0.0
	if active:
		portrait.resized.connect(_refresh_aim_after_layout)
	if action == "attack":
		var damage := UI.label(identity, "攻击 %d" % battle.attack_power(battle.board[selected_square]), 16, CLAY)
		damage.name = "AttackPreview"
		damage.size_flags_horizontal = Control.SIZE_SHRINK_END
		damage.add_theme_stylebox_override("normal", UI.box(PANEL, Color(CLAY, 0.55), 4, 8))
	var rack := HBoxContainer.new()
	rack.name = "EquipmentSlots"
	rack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rack.add_theme_constant_override("separation", 5)
	content.add_child(rack)
	var targeted_slot := _selected_equipment_slot() if action == "equip" else ""
	if pending_reveal and tile == cells[battle.played_cards[-1].target]:
		targeted_slot = battle.played_cards[-1].slot
	for slot in Gear.SLOTS:
		_build_equipment_slot(rack, slot, battle.equipment_at(unit, slot), _slot_icon(unit, slot), targeted_slot == slot)
	var size_identity := func():
		identity.custom_minimum_size.x = clampf(tile.size.x * 0.45, 54.0, 162.0)
		rack.custom_minimum_size.y = clampf(tile.size.y * 0.72, 77.0, 104.0)
	content.resized.connect(size_identity)
	size_identity.call()
	if unit.leader:
		_mark_commander(tile)
	var attack: int = battle.attack_power(unit)
	_stat_badge(tile, "Attack", ATTACK_ICON, attack, Control.PRESET_BOTTOM_LEFT)
	_stat_badge(tile, "Health", HEALTH_ICON, unit.hp, Control.PRESET_BOTTOM_RIGHT, 4)
	_stat_badge(tile, "Armor", ARMOR_ICON, unit.armor, Control.PRESET_TOP_RIGHT)
	var tag := UI.attack_tag(tile, unit)
	tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, STAT_INSET + 2)
	var fit_tag := _fit_attack_tag.bind(tile)
	if not tile.resized.is_connected(fit_tag):
		tile.resized.connect(fit_tag)
	fit_tag.call()

func _fit_attack_tag(tile: Control) -> void:
	var tag := tile.get_node_or_null("AttackType") as Control
	if tag != null:
		# At the minimum tile height the two stat shields nearly meet.
		tag.visible = tile.size.y >= 2 * (STAT_SIZE + STAT_INSET) + tag.get_combined_minimum_size().y + 4

func _slot_icon(unit: Dictionary, slot: String) -> String:
	return "chess_bow" if slot == "weapon" and Cards.is_ranged(unit) else SLOT_ICONS[slot]

func _build_equipment_slot(rack: HBoxContainer, slot: String, item: Dictionary, empty_icon: String, targeted: bool) -> void:
	var equipped := not item.is_empty()
	var cell := VBoxContainer.new()
	cell.name = slot
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 2)
	rack.add_child(cell)
	var category := UI.label(cell, SLOT_LABELS[slot], 15, JADE if targeted else UI.INK if equipped else UI.MUTED)
	category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	category.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var frame := PanelContainer.new()
	frame.name = "Socket"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fill := Color(INK, 0.83 if equipped else 0.38)
	var border := JADE if targeted else Color(BRASS, 0.55) if equipped else HAIRLINE
	frame.add_theme_stylebox_override("panel", UI.box(fill, border, 3, 9))
	cell.add_child(frame)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 0)
	frame.add_child(content)
	var art := UI.art(content, item if equipped else {"icon": empty_icon, "art": ""}, Vector2.ZERO)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not equipped:
		art.self_modulate = Color(0.98, 0.94, 0.81, 0.52)
		return
	var label := UI.label(content, item.name.get_slice(" · ", 0), 12, UI.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cell.resized.connect(func(): label.visible = cell.size.x >= 57.0)

func _stat_badge(tile: Control, badge_name: String, icon: Texture2D, value: int, corner: int,
		text_y: int = 0, badge_size: int = STAT_SIZE) -> void:
	var badge := TextureRect.new()
	badge.name = badge_name
	badge.texture = icon
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size = Vector2(badge_size, badge_size)
	tile.add_child(badge)
	badge.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_KEEP_SIZE, STAT_INSET)
	var digits := str(value)
	var number := UI.label(badge, digits, clampi(22 - digits.length() * 3, 10, 19), Color("fff0cf"))
	number.theme_type_variation = &"CombatDigits"
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	number.offset_top = text_y
	number.offset_bottom = text_y
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_color_override("font_outline_color", Color("251912"))
	number.add_theme_constant_override("outline_size", 4)

func _mark_commander(tile: Control) -> void:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UI.box(UI.GOLD, Color("202630"), 1, 5))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(plate)
	var crown := TextureRect.new()
	crown.texture = CROWN
	crown.custom_minimum_size = Vector2(20, 17)
	crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(crown)
	plate.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, STAT_INSET)

func _build_battle_controls(parent: HBoxContainer) -> void:
	rail = VBoxContainer.new()
	rail.name = "ChessMana"
	rail.add_theme_constant_override("separation", 7)
	parent.add_child(rail)
	var navigation := HBoxContainer.new()
	navigation.alignment = BoxContainer.ALIGNMENT_END
	navigation.add_theme_constant_override("separation", 4)
	rail.add_child(navigation)
	retreat = _icon_button(navigation, "ChessRetreat", "撤退", RETREAT_ICON, func():
		if not is_action_playing():
			_cancel_aim()
			retreat_requested.emit())
	menu = _icon_button(navigation, "ChessMainMenu", "主菜单", MENU_ICON, func():
		if not is_action_playing():
			_cancel_aim()
			menu_requested.emit())
	var enemy := UI.panel(rail)
	enemy.get_parent().name = "ChessEnemyResources"
	enemy.get_parent().add_theme_stylebox_override("panel", UI.box(PANEL, HAIRLINE, 9, 14))
	enemy.add_theme_constant_override("separation", 5)
	var enemy_title := UI.label(enemy, "敌方", 17, CLAY)
	enemy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 6)
	enemy.add_child(cards)
	var back_slot := Control.new()
	back_slot.custom_minimum_size = Vector2(29, 40)
	cards.add_child(back_slot)
	enemy_deck_back = _card_back()
	back_slot.add_child(enemy_deck_back)
	enemy_deck_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	enemy_cards = UI.label(cards, "", 15, UI.INK)
	enemy_cards.name = "EnemyCardCounts"
	enemy_cards.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var enemy_mana := HBoxContainer.new()
	enemy_mana.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy.add_child(enemy_mana)
	var crystal := _crystal()
	crystal.custom_minimum_size = Vector2(16, 19)
	enemy_mana.add_child(crystal)
	enemy_mana_ratio = UI.label(enemy_mana, "", 17, MANA_LIT)
	enemy_mana_ratio.theme_type_variation = &"CombatDigits"
	enemy_mana_ratio.name = "EnemyManaRatio"
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(spacer)
	cancel_target = UI.button(rail, "取消选择", _cancel_aim)
	cancel_target.name = "ChessCancelTarget"
	cancel_target.custom_minimum_size.y = 46
	cancel_target.add_theme_font_size_override("font_size", 17)
	_action_style(cancel_target)
	var resources := UI.panel(rail)
	resources.get_parent().add_theme_stylebox_override("panel", UI.box(PANEL, HAIRLINE, 7, 14))
	var title := UI.label(resources, "我方法力", 17, JADE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mana_row = VBoxContainer.new()
	mana_row.name = "ManaCrystals"
	mana_row.add_theme_constant_override("separation", 2)
	resources.add_child(mana_row)
	mana_ratio = UI.label(resources, "", 21, MANA_LIT)
	mana_ratio.theme_type_variation = &"CombatDigits"
	mana_ratio.name = "ManaRatio"
	mana_ratio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_turn_button = UI.button(rail, "结束回合", func():
		if not is_action_playing() and battle.end_turn():
			_notify_action())
	end_turn_button.name = "ChessEndTurn"
	end_turn_button.custom_minimum_size.y = 52
	end_turn_button.theme_type_variation = &"BrushButton"
	end_turn_button.add_theme_font_size_override("font_size", 21)
	_action_style(end_turn_button, true)

func _update_enemy_resources() -> void:
	var held: int = battle.hands[Battle.ENEMY].size()
	var remaining: int = battle.piles[Battle.ENEMY].size()
	var current: int = battle.mana[Battle.ENEMY]
	var capacity: int = battle.mana_capacity[Battle.ENEMY]
	enemy_cards.text = "手牌 %d\n牌库 %d" % [held, remaining]
	enemy_deck_back.visible = remaining > 0
	enemy_mana_ratio.text = "%d/%d" % [current, capacity]
	enemy_mana_ratio.accessibility_name = "敌方法力 %d，本回合上限 %d" % [current, capacity]

func _update_mana_display() -> void:
	var capacity: int = battle.mana_capacity[Battle.PLAYER]
	var current: int = battle.mana[Battle.PLAYER]
	while mana_crystals.size() < capacity:
		var crystal := _crystal()
		crystal.custom_minimum_size.y = 20
		mana_row.add_child(crystal)
		mana_row.move_child(crystal, 0)
		mana_crystals.append(crystal)
	for index in mana_crystals.size():
		var crystal := mana_crystals[index]
		crystal.visible = index < capacity
		crystal.self_modulate = Color.WHITE if index < current else MANA_SPENT
	mana_ratio.text = "%d/%d" % [current, capacity]
	mana_ratio.accessibility_name = "可用法力 %d，本回合上限 %d" % [current, capacity]

func _crystal() -> TextureRect:
	var crystal := TextureRect.new()
	crystal.texture = MANA_CRYSTAL
	crystal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crystal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crystal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return crystal

func _build_deck(parent: HBoxContainer) -> void:
	var column := VBoxContainer.new()
	column.name = "ChessDeck"
	column.custom_minimum_size.x = 118
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(column)
	var stack := Control.new()
	stack.custom_minimum_size.y = 128
	column.add_child(stack)
	stack.add_child(feeder)
	feeder.setup()
	var origin := (Vector2(118,128)-DECK_CARD_SIZE)*0.5-Vector2(1,2)
	empty_deck = Panel.new()
	empty_deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_deck.position = origin
	empty_deck.size = DECK_CARD_SIZE
	empty_deck.add_theme_stylebox_override("panel", UI.box(Color("1c222c"), Color("586172"), 0, 7))
	stack.add_child(empty_deck)
	for depth in range(2, -1, -1):
		var layer := _card_back()
		layer.position = origin + DECK_STACK_OFFSET * depth
		layer.size = DECK_CARD_SIZE
		stack.add_child(layer)
		deck_layers.push_front(layer)
	pile = UI.label(column, "", 15, UI.INK)
	pile.name = "ChessPile"
	pile.add_theme_color_override("font_outline_color", Color("161c26"))
	pile.add_theme_constant_override("outline_size", 3)
	pile.custom_minimum_size.y = 40
	pile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _card_back() -> TextureRect:
	var back := TextureRect.new()
	back.texture = CARD_BACK
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return back

func _update_draw_counts() -> void:
	var remaining: int = battle.piles[Battle.PLAYER].size() + draws_before_departure
	pile.text = "牌库 %d 张" % remaining
	if remaining == 0:
		pile.text += "\n下次疲劳 %d" % (battle.fatigue[Battle.PLAYER] + 1)
	for depth in deck_layers.size():
		deck_layers[depth].visible = depth >= lifting_from_deck and depth < remaining
	empty_deck.visible = remaining == 0
	hand_label.text = "手牌  %d 张" % _resting_card_count()

func _render_hand() -> void:
	var current: Array = battle.hands[Battle.PLAYER]
	if current != hand_ids:
		flight_table.clear_cards()
		UI.clear(hand)
		hand_buttons.clear()
		animating.clear()
		lifting_from_deck = 0
		fan_expansion = 0.0
		hovered = -1
		if detail_kind == "card":
			_hide_detail()
		hand_ids = current.duplicate()
		for i in hand_ids.size():
			var entry: Dictionary = battle.definition(hand_ids[i])
			var button := UI.button(hand, "", _select_card.bind(i))
			button.name = "HandCard%d" % i
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.accessibility_name = "%s，%d 费" % [entry.name, entry.cost]
			button.accessibility_description = UI.Marks.description(entry)
			if entry.kind == "partner":
				button.accessibility_name += "，攻击 %d，生命 %d" % [entry.attack, entry.hp]
			button.mouse_entered.connect(_hover_card.bind(i))
			button.mouse_exited.connect(_unhover_card.bind(i))
			_build_card_face(button, entry)
			hand_buttons.append(button)
		pending_animation = 0 if reduce_movement else mini(int(battle.draw_count), hand_ids.size())
		draws_before_departure = pending_animation
		battle.draw_count = 0
		_queue_fan()
	for i in hand_buttons.size():
		var button := hand_buttons[i]
		var card: Dictionary = battle.definition(hand_ids[i])
		var tint: Color = CARD_TINTS[card.kind]
		var affordable: bool = card.cost <= battle.mana[Battle.PLAYER]
		var face := button.get_child(0) as Control
		var cost_badge := face.get_node("ManaCost") as TextureRect
		cost_badge.self_modulate = Color.WHITE if affordable else MANA_SPENT
		if not affordable:
			tint = tint.darkened(0.22)
		for state in ["normal", "disabled", "hover", "pressed"]:
			var highlighted: bool = i == selected_card or state in ["hover", "pressed"]
			var border := Color("68736e")
			if affordable:
				border = JADE if highlighted else MANA_LIT if battle.can_act() else Color("96957a")
			var frame := UI.box(tint, border, 6, 8)
			if selected_card == i:
				frame.set_expand_margin_all(3)
				frame.set_border_width_all(3)
			button.add_theme_stylebox_override(state, frame)
		button.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, Color(BRASS, 0.80), 0, 8))
		var in_flight := _card_is_drawing(i)
		button.disabled = in_flight or is_action_playing() or not battle.can_act()
		if i >= hand_buttons.size() - pending_animation:
			button.hide()
		elif not in_flight:
			_pose_card(i)

func _build_card_face(parent: Control, entry: Dictionary, header: String = "") -> void:
	var face := Control.new()
	UI.button_body(parent, face, 0)
	UI.frame(face)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8
	content.offset_right = -8
	content.offset_top = 8
	content.offset_bottom = -8
	if entry.kind == "partner":
		content.offset_bottom = -(CARD_STAT_SIZE + STAT_INSET)
		_stat_badge(face, "Attack", ATTACK_ICON, entry.attack, Control.PRESET_BOTTOM_LEFT, 0, CARD_STAT_SIZE)
		_stat_badge(face, "Health", HEALTH_ICON, entry.hp, Control.PRESET_BOTTOM_RIGHT, 3, CARD_STAT_SIZE)
		var kind := UI.label(face, "伙伴", 12, UI.MUTED)
		kind.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 10)
	content.add_theme_constant_override("separation", 2)
	if not header.is_empty():
		var heading := UI.label(content, header, 11, UI.ORANGE)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var painting := UI.card_art(content, entry)
	painting.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var short_name: String = entry.name.get_slice(" · ", 0)
	var title := UI.label(content, short_name, 18)
	title.theme_type_variation = &"BrushHeading"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.card_tag(painting, entry, 12, 3)
	UI.card_effect(content, entry, 13)
	var cost_badge := _crystal()
	cost_badge.name = "ManaCost"
	cost_badge.size = Vector2(25, 32)
	face.add_child(cost_badge)
	cost_badge.position = Vector2(4, 4)
	var cost := UI.label(cost_badge, str(entry.cost), 19, Color("fff8e8"))
	cost.theme_type_variation = &"CombatDigits"
	cost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost.add_theme_color_override("font_outline_color", Color("172433"))
	cost.add_theme_constant_override("outline_size", 4)

func _build_readonly_card(frame: Panel, entry: Dictionary, border: Color, header: String = "") -> void:
	frame.size = Vector2(HAND_CARD_WIDTH, HAND_CARD_HEIGHT)
	frame.add_theme_stylebox_override("panel", UI.box(CARD_TINTS[entry.kind], border, 0, 8))
	_build_card_face(frame, entry, header)
	if header.is_empty():
		frame.scale = Vector2.ONE * (frame.get_parent().size.x / HAND_CARD_WIDTH)

func _queue_fan() -> void:
	hand_generation += 1
	_layout_fan.call_deferred(hand_generation)

func _layout_fan(generation: int) -> void:
	if generation != hand_generation or not is_inside_tree():
		return
	var drawn := pending_animation
	pending_animation = 0
	for i in range(hand_buttons.size() - drawn, hand_buttons.size()):
		animating.append(i)
		_start_draw(i, (i - (hand_buttons.size() - drawn)) * DRAW_STAGGER)
	for i in hand_buttons.size():
		if i not in animating:
			_pose_card(i)

func _resting_card_count() -> int:
	return hand_buttons.size() - animating.size() - pending_animation

func _card_is_drawing(index: int) -> bool:
	return index in animating or index >= hand_buttons.size() - pending_animation

func _start_draw(index: int, delay: float) -> void:
	var button := hand_buttons[index]
	button.hide()
	button.size = Vector2(HAND_CARD_WIDTH, HAND_CARD_HEIGHT)
	button.pivot_offset = button.size*0.5
	flight_table.add_leaf(index,battle.definition(hand_ids[index]))
	var flight := button.create_tween()
	if delay > 0.0:
		flight.tween_interval(delay)
	flight.tween_callback(func():
		lifting_from_deck += 1
		feeder.eject()
		card_dealt.emit("deal_paper")
		_update_draw_counts())
	flight.tween_method(_animate_draw.bind(index), 0.0, DRAW_LIFT, DRAW_LIFT)
	flight.tween_callback(func():
		lifting_from_deck -= 1
		draws_before_departure -= 1
		_update_draw_counts())
	flight.tween_method(_animate_draw.bind(index), DRAW_LIFT, DRAW_DURATION, DRAW_DURATION - DRAW_LIFT)
	flight.tween_callback(func():
		animating.erase(index)
		flight_table.discard(index)
		card_dealt.emit("deal_land")
		button.show()
		fan_expansion = 0.0
		for i in _resting_card_count():
			_pose_card(i)
		button.disabled = is_action_playing() or not battle.can_act()
		_update_draw_counts())

func _animate_draw(time: float, index: int) -> void:
	var origin := deck_layers[0].get_global_rect().get_center()
	var travel := smoothstep(DRAW_LIFT, DRAW_LAND, time)
	var settle := smoothstep(DRAW_LAND, DRAW_DURATION, time)
	var arc := sin(PI * travel)
	var lift := smoothstep(0.0,DRAW_LIFT,time)*13.0 + travel*36.0
	var target := hand.global_position + _fan_position(index, index+1, false) + hand_buttons[index].pivot_offset
	var p := origin.lerp(target,travel) - flight_table.global_position
	p.y -= (lift + arc*minf(134.0,size.y*0.16))*(1.0-settle)
	p.x -= 12.0*arc
	var width := lerpf(DECK_CARD_SIZE.x,HAND_CARD_WIDTH,travel)+36.0*arc+18.0*travel*(1.0-settle)
	var tilt := deg_to_rad(_fan_curve(index,index+1)*8.0)*settle
	flight_table.pose(index,p,width,tilt,time/DRAW_DURATION)
	if index == animating[0] and time >= DRAW_LAND:
		fan_expansion = settle
		for i in _resting_card_count():
			_pose_card(i)

func _pose_card(index: int) -> void:
	if index >= hand_buttons.size():
		return
	var button := hand_buttons[index]
	var count := _resting_card_count() + fan_expansion
	var raised := index == hovered or index == selected_card
	button.size = Vector2(HAND_CARD_WIDTH, HAND_CARD_HEIGHT)
	button.pivot_offset = button.size * 0.5
	button.position = _fan_position(index, count, raised)
	button.rotation = 0.0 if raised else deg_to_rad(_fan_curve(index, count) * 8.0)
	button.z_index = 24 if raised else 0

func _fan_position(index: int, count: float, raised: bool) -> Vector2:
	# Allow room for the two outside corners when the cards tilt.
	var available := maxf(0.0, hand.size.x - HAND_CARD_WIDTH - 48.0)
	var span := minf(HAND_CARD_WIDTH * 1.06, available / maxf(1.0, count - 1.0))
	var offset := index - (count - 1.0) * 0.5
	var curve := _fan_curve(index, count)
	var resting_y := hand.size.y - HAND_CARD_HEIGHT - 13.0
	return Vector2((hand.size.x - HAND_CARD_WIDTH) * 0.5 + offset * span,
		resting_y - 16.0 if raised else resting_y + curve * curve * 4.0)

func _fan_curve(index: int, count: float) -> float:
	var center := (count - 1.0) * 0.5
	return (index - center) / maxf(1.0, center)

func _hover_card(index: int) -> void:
	if is_action_playing() or card_history.popover.visible or _card_is_drawing(index):
		return
	if battle.can_act():
		hovered = index
		_pose_card(index)
	_show_card_detail(index)

func _unhover_card(index: int) -> void:
	if hovered == index:
		hovered = -1
		_pose_card(index)
	if detail_kind == "card" and detail_index == index:
		_hide_detail()

func _hover_tile(square: int) -> void:
	_inspect_tile_at(square, get_global_mouse_position())

func _tile_mouse_input(event: InputEvent, square: int) -> void:
	if event is InputEventMouseMotion:
		_inspect_tile_at(square, cells[square].get_global_transform() * event.position)

func _inspect_tile_at(square: int, point: Vector2) -> void:
	if selected_square >= 0 or is_action_playing() or card_history.popover.visible \
			or aim_arrow.visible or battle.board[square].is_empty():
		return
	var slot := ""
	var rack := cells[square].get_node_or_null("PieceFace/EquipmentSlots")
	if rack != null:
		for cell in rack.get_children():
			if cell.get_global_rect().has_point(point):
				slot = str(cell.name)
				break
	if detail_kind != "unit" or detail_index != square or detail_slot != slot:
		_show_unit_detail(square, slot)

func _unhover_tile(square: int) -> void:
	if detail_kind == "unit" and detail_index == square:
		_hide_detail()

func _show_unit_detail(square: int, slot: String = "") -> void:
	detail_kind = "unit"
	detail_index = square
	detail_slot = slot
	var tile := cells[square]
	var unit: Dictionary = battle.board[square]
	if slot.is_empty():
		_show_detail(tile, func(): _fill_unit_detail(unit))
	else:
		var source := tile.get_node("PieceFace/EquipmentSlots/" + slot) as Control
		_show_detail(source, func(): _fill_equipment_detail(unit, square, slot))

func _show_card_detail(index: int) -> void:
	if index < 0 or index >= hand_ids.size() or index >= hand_buttons.size():
		return
	detail_kind = "card"
	detail_index = index
	_show_detail(hand_buttons[index], func(): _fill_card_detail(battle.definition(hand_ids[index])))

func _hide_detail() -> void:
	detail_serial += 1
	detail_kind = ""
	detail_index = -1
	detail_slot = ""
	hover_detail.hide()

func _history_visibility_changed() -> void:
	if card_history.popover.visible:
		_hide_detail()
	_update_aim()

func _show_detail(source: Control, filler: Callable) -> void:
	detail_serial += 1
	var serial := detail_serial
	UI.clear(hover_detail_body)
	filler.call()
	_ignore_mouse(hover_detail)
	hover_detail.size = Vector2(300, 0)
	hover_detail.position = Vector2(-4000, -4000)
	hover_detail.show()
	await get_tree().process_frame
	if serial != detail_serial:
		return
	if not is_instance_valid(source) or not source.is_visible_in_tree():
		_hide_detail()
		return
	hover_detail.size = Vector2(300, maxi(hover_detail.get_combined_minimum_size().y, 40.0))
	var bounds := get_global_rect()
	var rect := source.get_global_rect()
	var place := Vector2(rect.position.x, rect.position.y - hover_detail.size.y - 10)
	if place.y < bounds.position.y:
		place.y = mini(rect.position.y + rect.size.y + 10, bounds.position.y + bounds.size.y - hover_detail.size.y)
	place.x = clampf(place.x, bounds.position.x, bounds.position.x + bounds.size.x - hover_detail.size.x)
	hover_detail.position = place

func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

func _section(title: String) -> void:
	UI.label(hover_detail_body, title, 13, UI.GOLD)

func _detail_header(entry: Dictionary, kind: String, accent: Color) -> void:
	var head := HBoxContainer.new()
	hover_detail_body.add_child(head)
	UI.art(head, entry, Vector2(44, 46))
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	UI.label(title, kind, 13, accent)
	UI.label(title, entry.name, 19, UI.GOLD, true)

func _fill_unit_detail(unit: Dictionary) -> void:
	_detail_header(unit, ("敌方" if unit.side == Battle.ENEMY else "己方") + ("主战者" if unit.leader else "棋子"),
		UI.ORANGE if unit.side == Battle.ENEMY else UI.GREEN)
	UI.label(hover_detail_body, "攻 %d · 血 %d/%d · 甲 %d" % [
		battle.attack_power(unit), unit.hp, unit.hp_max, unit.armor], 14, UI.MUTED, true)
	_fill_unit_ranges(unit)
	var traits: Array[String] = []
	var entry_trait: String = unit.get("board_trait", "")
	if not entry_trait.is_empty():
		traits.append(entry_trait)
	var healing := int(unit.get("heal", 0))
	if healing > 0:
		traits.append("落位时治疗相邻、缺血最多的一名友方 %d 点生命。" % healing)
	if not traits.is_empty():
		_section("特性")
		UI.label(hover_detail_body, "\n".join(traits), 13, UI.INK, true)
	var equipment: Array[String] = []
	for slot in Gear.SLOTS:
		var item: Dictionary = battle.equipment_at(unit, slot)
		if not item.is_empty():
			equipment.append("%s · %s" % [SLOT_LABELS[slot], item.name])
	if not equipment.is_empty():
		_section("当前装备")
		UI.label(hover_detail_body, "\n".join(equipment), 13, UI.GREEN, true)
	if unit.leader and unit.side == Battle.ENEMY and not battle.revealed_enemy.is_empty():
		_section("已知敌方手牌")
		var names: Array[String] = []
		for id in battle.revealed_enemy:
			var known: Dictionary = battle.definition(id)
			names.append("%s · %s" % [known.name, UI.Marks.summary(known)])
		UI.label(hover_detail_body, "\n".join(names), 13, UI.INK, true)

func _fill_unit_ranges(unit: Dictionary) -> void:
	_section("移动与攻击")
	var pattern: Dictionary = battle.reach_pattern(unit)
	var radius := maxi(1, maxi(pattern.move, pattern.attack))
	var diagrams := HBoxContainer.new()
	diagrams.add_theme_constant_override("separation", 12)
	hover_detail_body.add_child(diagrams)

	var movement := _range_column(diagrams, "移动", "减速中" if pattern.slowed else "", RangeDiagram.MOVE_INK)
	var move_diagram := RangeDiagram.new()
	move_diagram.name = "MoveRange"
	var bend: bool = pattern.bend and not pattern.move_diagonal
	move_diagram.setup(unit, radius, pattern.move, pattern.move_diagonal, false, bend)
	movement.add_child(move_diagram)
	if bend:
		UI.label(movement, "↪  绕行 · 限己方半场", 11, RangeDiagram.MOVE_INK)

	var attack := _range_column(diagrams, "攻击", Cards.attack_type(unit), RangeDiagram.ATTACK_INK)
	var attack_diagram := RangeDiagram.new()
	attack_diagram.name = "AttackRange"
	attack_diagram.setup(unit, radius, pattern.attack, pattern.attack_diagonal, true)
	attack.add_child(attack_diagram)
	var ranged := Cards.is_ranged(unit)
	UI.label(attack, "✓  免反伤" if ranged else "↶  会受反伤", 12,
		RangeDiagram.MOVE_INK if ranged else RangeDiagram.ATTACK_INK)

func _range_column(parent: HBoxContainer, title: String, note: String, accent: Color) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	UI.label(heading, title, 13, accent).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.label(heading, note, 12, UI.MUTED)
	return column

func _fill_equipment_detail(unit: Dictionary, square: int, slot: String) -> void:
	var item: Dictionary = battle.equipment_at(unit, slot)
	var category: String = SLOT_LABELS[slot]
	if item.is_empty():
		_detail_header({"name": "空槽", "icon": _slot_icon(unit, slot)}, category, UI.MUTED)
		if unit.side == Battle.PLAYER:
			var weapon_type := Cards.attack_type(unit) if slot == "weapon" else ""
			UI.label(hover_detail_body, "可打出一张%s%s牌来装备。" % [weapon_type, category], 13, UI.INK, true)
		return
	var status := category + " · 已装备"
	if slot == "weapon":
		status = "%s%s · 已装备" % [Cards.attack_type(item), category]
	_detail_header(item, status, UI.GREEN)
	_section("装备效果")
	UI.label(hover_detail_body, item.trait, 13, UI.INK, true)
	if not battle.can_act():
		return
	if _selected_equipment_slot() == slot and square in battle.card_targets(Battle.PLAYER, selected_card):
		UI.label(hover_detail_body, "点击替换，原装备牌回到手牌。", 13, UI.GREEN, true)

func _fill_card_detail(card: Dictionary) -> void:
	var kind := UI.Marks.heading(card)
	if card.kind in ["partner", "spell"]:
		kind = Cards.KINDS[card.kind] + "牌 · " + kind
	_detail_header(card, kind, UI.MUTED)
	var cost_text := "费用 %d" % card.cost
	var affordable: bool = card.cost <= battle.mana[Battle.PLAYER]
	UI.label(hover_detail_body, cost_text if affordable else cost_text + " · 法力不足", 14, MANA_LIT if affordable else UI.ORANGE)
	var summary := Cards.stats(card) if card.kind == "partner" else UI.Marks.effect(card)
	if card.kind == "weapon":
		summary = "攻击 + %d" % card.attack
		if card.get("range", 0) > 0:
			summary += " · 直线射程 %d 格起" % card.range
	UI.label(hover_detail_body, summary, 14, UI.GOLD, true)
	var extra := UI.Marks.condition(card)
	if not extra.is_empty():
		UI.label(hover_detail_body, extra, 14, UI.ORANGE, true)
	if card.kind == "partner":
		_section("移动与攻击")
		UI.label(hover_detail_body, _partner_movement_text(card), 13, UI.INK, true)
	_section("技能说明")
	UI.label(hover_detail_body, card.trait, 13, UI.INK, true)

func _partner_movement_text(entry: Dictionary) -> String:
	var walking := maxi(int(entry.get("move", 1)), int(entry.get("ready_move", 0)))
	var diagonal: bool = entry.get("diagonal", false)
	var move_text := "移动 · 横竖走 1 格" if walking <= 1 else "移动 · 横竖最多走 %d 格，路径须畅通" % walking
	if diagonal or entry.get("ready_diagonal", false):
		move_text += "，可斜走 1 格"
	if entry.get("bend_move", false):
		move_text += "，可斜绕 1 格"
	var reach: int = entry.get("range", entry.get("move", 1))
	var ranged := Cards.is_ranged(entry)
	var attack_text := "攻击 · %s，横竖直线 %d 格" % [Cards.attack_type(entry), reach]
	if reach > 1:
		attack_text += "，路径须畅通"
	if diagonal:
		attack_text += "，可斜攻 1 格"
	attack_text += "。主动普攻免反伤" if ranged else "。主动普攻会受到反伤"
	var healing := int(entry.get("heal", 0))
	if healing > 0:
		attack_text += "；落位时治疗相邻缺血最多的友方 %d 点" % healing
	return move_text + "\n" + attack_text

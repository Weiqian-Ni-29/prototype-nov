extends SceneTree
## Rendered card editor, chess turns and settlement, then NPC injury/rescue.
const Main = preload("res://scenes/main.tscn")
const Chess = preload("res://scripts/domain/chess_battle.gd")
const ChessView = preload("res://scripts/presentation/chess_battle_view.gd")
const Run = preload("res://scripts/domain/expedition.gd")
const Items = preload("res://scripts/domain/expedition_items.gd")
var game: Node
var checks = 0
var failures = 0
func _initialize() -> void: call_deferred("execute")
func expect(value: bool,text: String) -> void:
	checks += 1
	if not value: failures+=1; printerr("FAIL: ",text)

func point_at(tile: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = tile.get_global_transform_with_canvas() * (tile.size * Vector2(0.59, 0.44))
	root.push_input(motion, true)
	await create_timer(0.10).timeout

func capture_healing() -> void:
	var run := Run.new()
	run.new_run(41, "wayfarer")
	var site: String = run.actor("hero").position
	run.data.tiles[site].enemies = ["boar"]
	var battle := Chess.new()
	expect(battle.begin(run, {"position": site, "origin": site, "npc": "", "ambush": false}, run.card_deck()).ok,
		"Native healing fixture starts a battle")
	battle.board[10].hp -= 1
	battle.hands[Chess.PLAYER] = ["mend_spell", "ember_spell", "brace"]
	battle.draw_count = 0
	game._close_modal()
	game._clear(game.ui)
	var chess := ChessView.new()
	game.ui.add_child(chess)
	chess.setup(battle, null)
	await process_frame
	await process_frame
	await capture_unit_ranges(chess, battle)
	chess.hand_buttons[0].pressed.emit()
	await point_at(chess.cells[10])
	expect(chess.aim_arrow.visible and chess.aim_arrow.valid and chess.aim_arrow.origin.position.is_equal_approx(chess._card_aim_point(chess.hand_buttons[0])),
		"The native healing arrow starts on the selected hand card")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://chess-heal-targeting.png")
	chess.cells[10].pressed.emit()
	var healing := chess.stat_gain_effect
	expect(healing != null, "The selected healing target starts the native animation")
	if healing != null:
		if not healing.landed:
			await healing.contact
		await RenderingServer.frame_post_draw
		expect(healing.numbers[0].get_child(0).text == "生命 +1" and battle.board[10].hp == battle.board[10].hp_max,
			"The native impact displays the actual point restored")
		root.get_texture().get_image().save_png("user://chess-heal-impact.png")
		await healing.released
	await capture_armor(chess, battle)

func capture_unit_ranges(chess: Control, battle: RefCounted) -> void:
	battle.board[6] = battle._piece(battle.definition("lorne"), Chess.PLAYER)
	chess.render()
	await process_frame
	for square in [10, 6]:
		var deadline := Time.get_ticks_msec() + 1500
		# A frame or transient hover exit can arrive while the opening board settles.
		while Time.get_ticks_msec() < deadline:
			await point_at(chess.cells[square].get_node("PieceFace/Identity"))
			await RenderingServer.frame_post_draw
			if chess.hover_detail.visible and chess.detail_index == square:
				break
		var movement := chess.hover_detail_body.find_child("MoveRange", true, false) as Control
		var attack := chess.hover_detail_body.find_child("AttackRange", true, false) as Control
		expect(chess.hover_detail.visible and chess.detail_index == square and movement != null and attack != null
			and movement.get_global_rect().end.x < attack.get_global_rect().position.x
			and root.get_visible_rect().encloses(chess.hover_detail.get_global_rect()),
			"Native hover shows both diagrams side by side inside the viewport")
		root.get_texture().get_image().save_png("user://chess-unit-ranges-%d.png" % square)
	battle.board[6] = {}
	chess.render()
	await process_frame
	var opponent: Dictionary = battle.board[1]
	battle.board[1] = {}
	battle.board[7] = opponent
	chess.render()
	await process_frame
	chess.cells[10].pressed.emit()
	await point_at(chess.cells[7].get_node("PieceFace/Identity/Portrait"))
	await RenderingServer.frame_post_draw
	expect(chess.aim_arrow.visible and chess.aim_arrow.valid and chess.aim_arrow.color == ChessView.AIM_TINTS.attack
		and chess.aim_arrow.shape == ChessView.TargetArrow.Shape.ATTACK and not chess.hover_detail.visible,
		"Native hover over a legal attack target shows only the filled attack preview")
	root.get_texture().get_image().save_png("user://chess-attack-hover-preview.png")
	chess._cancel_aim()
	battle.board[7] = {}
	battle.board[1] = opponent
	chess.render()
	await process_frame

func capture_armor(chess: Control, battle: RefCounted) -> void:
	battle.board[10].hp -= 2
	battle.board[7] = battle._piece(battle.definition("lorne"), Chess.PLAYER)
	battle.hands[Chess.PLAYER] = ["broth_card", "ward"]
	battle.mana[Chess.PLAYER] = 4
	battle.mana_capacity[Chess.PLAYER] = 4
	chess.render()
	chess.hand_buttons[0].pressed.emit()
	chess.cells[10].pressed.emit()
	var effect = chess.stat_gain_effect
	expect(effect != null, "The mixed card starts its native armor and healing effect")
	if effect != null:
		await effect.contact
		await RenderingServer.frame_post_draw
		expect(effect.has_node("ArmorAmount10") and effect.has_node("HealAmount10"),
			"The native view places both kinds of floating value on the healed unit")
		root.get_texture().get_image().save_png("user://chess-armor-healing-impact.png")
		await effect.released
	chess.hand_buttons[0].pressed.emit()
	chess.cells[10].pressed.emit()
	effect = chess.stat_gain_effect
	if effect != null:
		await effect.contact
		await RenderingServer.frame_post_draw
		expect(effect.has_node("ArmorAmount7") and effect.has_node("ArmorAmount10"), "The native column effect shows both gains")
		root.get_texture().get_image().save_png("user://chess-armor-column-impact.png")
		await effect.released
	battle.board[7] = {}
	battle.relic_ids = ["uphill_kneepad"]
	chess.render()
	chess.cells[10].pressed.emit()
	chess.cells[7].pressed.emit()
	if chess.movement_effect != null:
		await chess.movement_effect.finished
	effect = chess.stat_gain_effect
	expect(effect != null, "The native move leads into the relic's shield effect")
	if effect != null:
		await effect.contact
		await RenderingServer.frame_post_draw
		expect(effect.has_node("ArmorAmount7") and not effect.has_node("ArmorAmount10"), "The native shield follows the moved piece")
		root.get_texture().get_image().save_png("user://chess-armor-after-movement.png")

func capture_equipping() -> void:
	var run := Run.new()
	run.new_run(41, "wayfarer")
	var site: String = run.actor("hero").position
	run.data.tiles[site].enemies = ["boar"]
	var battle := Chess.new()
	expect(battle.begin(run, {"position": site, "origin": site, "npc": "", "ambush": false}, run.card_deck()).ok,
		"Native equipment fixture starts a battle")
	var armor := "gear:" + Items.add_gear(run.data, "frontier_guard_armor", "common", "actor", "hero")
	var charm := "gear:" + Items.add_gear(run.data, "frontier_guard_accessory", "common", "actor", "hero")
	battle.hands[Chess.PLAYER] = ["blade", armor, charm]
	battle.mana[Chess.PLAYER] = 8
	battle.mana_capacity[Chess.PLAYER] = 8
	battle.draw_count = 0
	game._close_modal()
	game._clear(game.ui)
	var chess := ChessView.new()
	game.ui.add_child(chess)
	chess.setup(battle, null)
	await process_frame
	await process_frame
	await point_at(chess.cells[9])
	for slot in ["weapon", "armor", "accessory"]:
		chess.hand_buttons[0].pressed.emit()
		chess.cells[10].pressed.emit()
		var effect := chess.equipment_effect
		expect(effect != null and effect.slot == slot, "Native equipment plays the effect for " + slot)
		if effect == null:
			break
		await effect.contact
		await create_timer(0.03).timeout
		await RenderingServer.frame_post_draw
		expect(effect.landed and effect._slot_rect.has_area() and not chess.is_action_playing(),
			"The equipment effect is visible on the settled slot and input is restored")
		root.get_texture().get_image().save_png("user://chess-equip-%s.png" % slot)
		await effect.tree_exited

func check_deck_layout(editor: Control) -> void:
	var original_size := root.content_scale_size
	var original_aspect := root.content_scale_aspect
	var draft: Array = editor.deck.duplicate()
	var selected: String = editor.selected
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for dimensions in [Vector2i(1440, 900), Vector2i(1280, 800), Vector2i(1120, 760)]:
		root.content_scale_size = dimensions
		await process_frame
		await process_frame
		var viewport := root.get_visible_rect()
		var collection: Rect2 = editor.collection_scroll.get_global_rect()
		var listing: Rect2 = editor.deck_scroll.get_global_rect()
		var footer: Rect2 = editor.done.get_global_rect()
		var cost_filter: Rect2 = editor.cost_buttons.back().get_global_rect()
		var clear_filters: Rect2 = editor.find_child("ClearCardFilters", true, false).get_global_rect()
		var last_bar: Rect2 = editor.cost_bars.back().get_global_rect()
		var horizontal: HScrollBar = editor.collection_scroll.get_h_scroll_bar()
		var columns := 3 if dimensions.x == 1120 else 4
		expect(editor.grid.columns == columns and viewport.encloses(editor.get_global_rect())
			and viewport.encloses(footer) and viewport.encloses(clear_filters)
			and cost_filter.end.x <= clear_filters.position.x and last_bar.end.x <= footer.end.x
			and not collection.intersects(listing) and not collection.intersects(cost_filter)
			and not listing.intersects(footer) and horizontal.max_value <= horizontal.page,
			"The deck layout keeps %d columns, filters, list, and actions on screen at %s" % [columns, dimensions])
		expect(editor.deck == draft and editor.selected == selected,
			"Resizing keeps the active draft and selection at %s" % dimensions)
		if columns == 3:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://chess-deck-editor-compact.png")
	root.content_scale_size = original_size
	root.content_scale_aspect = original_aspect
	await process_frame

func click_deck_point(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)

func check_deck_motion(editor: Control) -> void:
	editor.search.text = "龙族渔人"
	editor.search.text_changed.emit(editor.search.text)
	await process_frame
	var tile := editor.find_child("Collection_grit", true, false) as Button
	expect(tile != null, "The encounter collection includes the recruited partner")
	if tile == null:
		return
	var start := tile.get_global_rect().get_center()
	var deck: Array = editor.deck.duplicate()
	click_deck_point(start)
	expect(editor.detail == null and not editor.click_timer.is_stopped(),
		"A click waits for a possible second click before opening the detail")
	if editor.click_timer.is_stopped():
		return
	await editor.click_timer.timeout
	var detail = editor.detail
	expect(detail != null and detail.frame.scale.x < 1 and detail.heading.text == "龙族渔人",
		"Detail begins at the card at a reduced scale")
	if detail == null:
		return
	await detail.motion.finished
	await RenderingServer.frame_post_draw
	expect(detail.frame.scale.is_equal_approx(Vector2.ONE)
		and root.get_visible_rect().encloses(detail.frame.get_global_rect()) and editor.deck == deck,
		"The zoom reveals an on-screen card and leaves the draft unchanged")
	root.get_texture().get_image().save_png("user://chess-deck-card-detail.png")
	click_deck_point(Vector2(14, 14))
	expect(detail.closing and detail.motion.is_running(), "Clicking the backdrop starts the return zoom")
	if detail.closing:
		await detail.dismissed
	expect(editor.detail == null and tile.has_focus(), "The return zoom dismisses detail and restores the source focus")
	click_deck_point(start)
	click_deck_point(start)
	await process_frame
	await process_frame
	var flight := editor.find_child("DeckCardTransfer", true, false)
	expect(flight != null and flight.joining and not flight.from_drag and editor.deck.count("grit") == 1,
		"Double-click updates the count while an illustrated card flies into the list")
	if flight != null:
		await create_timer(0.13).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://chess-deck-card-flight.png")
	var deck_row := editor._deck_card("grit") as Button
	if deck_row != null:
		editor.deck_scroll.ensure_control_visible(deck_row)
		await process_frame
		var row_point := deck_row.get_global_rect().get_center()
		click_deck_point(row_point)
		click_deck_point(row_point)
		expect(editor.deck == deck, "Double-clicking the deck row restores the original draft")
	editor.search.clear()
	editor.search.text_changed.emit("")

func execute() -> void:
	game = Main.instantiate()
	root.add_child(game)
	await process_frame
	game.reduce_chess_movement = false
	game.run.save_path = "user://native-session.json"
	game._start_new(false)
	var r = game.run
	r.data.card_copies.lantern_vigil = 1
	var p = r.actor("hero").position
	for id in ["cen","eve","grit"]:
		r.actor(id).position = p
		r.join_companion(id)
	r.data.tiles[p].enemies = ["boar", "archer", "boar"]
	game._open_current_encounter(false)
	game._deck_dialog(true)
	var editor = game.modal_layer.find_child("CardDeckEditor", true, false)
	expect(editor != null, "Encounter opens the native illustrated deck editor")
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://chess-deck-editor.png")
	await check_deck_layout(editor)
	await check_deck_motion(editor)
	editor.cost_buttons[8].pressed.emit()
	await process_frame
	await RenderingServer.frame_post_draw
	expect(editor.grid.get_child_count() == 2 and editor.cost_buttons[8].button_pressed,
		"The native eight-cost filter shows both finishers")
	root.get_texture().get_image().save_png("user://chess-deck-editor-8mana.png")
	editor.find_child("ConfirmCardDeck", true, false).pressed.emit()
	expect(game.stage_transition, "Deck confirmation closes the battle gate")
	var deadline := Time.get_ticks_msec() + 3800
	while game.combat == null and game.stage_transition and Time.get_ticks_msec() < deadline:
		await process_frame
	var b = game.combat
	var chess = game.chess_view
	expect(b != null and chess != null, "Native session starts through the deck editor")
	if chess == null or b == null:
		quit(1)
		return
	await process_frame
	await process_frame
	expect(chess.animating.size() == 3, "Opening hand uses the native draw tween")
	while game.stage_transition and Time.get_ticks_msec() < deadline:
		await process_frame
	expect(not game.stage_transition, "Opening the gate returns control to the player")
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://chess-opening.png")
	chess.cells[10].pressed.emit()
	await point_at(chess.cells[7])
	var portrait := chess.cells[10].get_node("PieceFace/Identity/Portrait") as Control
	expect(chess.aim_arrow.visible and chess.aim_arrow.valid and chess.aim_arrow.origin == chess.aim_arrow.rect_in_layer(portrait),
		"The movement arrow runs from the selected portrait to the chosen cell before confirmation")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://chess-move-targeting.png")
	chess.cells[7].pressed.emit()
	expect(b.turn == Chess.PLAYER and not b.can_move_piece(), "Moving leaves the player in control with their board action spent")
	var step = chess.movement_effect
	expect(step != null and not chess.cells[7].has_node("PieceFace") and chess.cells[6].text.is_empty(),
		"The overlay clears old targets and draws just one solid moving chess piece")
	if step != null:
		chess.end_turn_button.pressed.emit()
		expect(b.turn == Chess.PLAYER, "Ending the turn waits for the movement animation")
		while is_instance_valid(step) and step.elapsed < 0.16:
			await process_frame
		if is_instance_valid(step) and not step.landed:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://chess-movement-travel.png")
		while is_instance_valid(step) and not step.landed:
			await process_frame
		if is_instance_valid(step):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://chess-movement-landing.png")
		if is_instance_valid(step) and chess.is_action_playing():
			await step.finished
	expect(chess.cells[7].has_node("PieceFace") and not chess.end_turn_button.disabled,
		"The destination paints the final piece and restores player input after landing")
	var history = chess.card_history
	var move_entry := history.rows.get_child(0) as Button
	await point_at(move_entry)
	expect(history.popover.visible and history._title.text == "普通移动", "The newest move opens from the left rail")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://chess-history-movement.png")
	move_entry.pressed.emit()
	b.hands[Chess.ENEMY] = ["brace", "brace"]
	b.mana[Chess.ENEMY] = 2
	b.mana_capacity[Chess.ENEMY] = 2
	b.commanders[Chess.ENEMY].move = 0
	b.commanders[Chess.ENEMY].diagonal = false
	b.commanders[Chess.ENEMY].range = 0
	b.mana_capacity[Chess.PLAYER] = 10
	b.mana[Chess.PLAYER] = 10
	chess.end_turn_button.pressed.emit()
	var reveal_deadline := Time.get_ticks_msec() + 2000
	while chess.reveal_card == null and Time.get_ticks_msec() < reveal_deadline:
		await process_frame
	var first_reveal = chess.reveal_card
	expect(first_reveal != null and b.turn == Chess.ENEMY and chess.cells[7].disabled
		and b.played_cards.size() == 1 and history.shown_count == 1 and history.popover.visible,
		"The enemy can reveal a card while the previous move remains fixed in the history")
	history.close_history()
	expect(history.shown_count == 1, "Closing history mid-reveal does not expose the pending card entry")
	if first_reveal != null:
		var center: Vector2 = first_reveal.position
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://chess-enemy-card-reveal.png")
		await create_timer(1.12).timeout
		game.battle_timer = 0.0
		game._process(0.0)
		expect(chess.reveal_card == first_reveal and first_reveal.position.is_equal_approx(center)
			and b.played_cards.size() == 1, "The next enemy play waits while the first card holds in the center")
		reveal_deadline = Time.get_ticks_msec() + 950
		while history.shown_count < 2 and Time.get_ticks_msec() < reveal_deadline:
			await process_frame
		expect(history.shown_count == 2 and history.rows.get_child(0).accessibility_name == "护身"
			and b.battle_history.back().effects[0].summary == "护甲 +3", "The first card flies to its recorded result")
	reveal_deadline = Time.get_ticks_msec() + 4000
	while b.turn != Chess.PLAYER and Time.get_ticks_msec() < reveal_deadline:
		await process_frame
	expect(b.round_number == 2 and b.turn == Chess.PLAYER and b.hands[Chess.PLAYER].size() == 4
		and history.shown_count == 3 and chess.reveal_card == null,
		"Both identical enemy plays make it into the record before the next turn")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://chess-enemy-turn.png")
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://chess-round-two.png")

	# Make the enemy's only legal action a ranged attack and verify the native turn timer.
	var enemy_square: int = b.board.find(b.commanders[Chess.ENEMY])
	b.board[enemy_square] = {}
	b.board[0] = b.commanders[Chess.ENEMY]
	b.board[0].move = 0
	b.board[0].range = 0
	b.board[0].diagonal = false
	b.board[1] = b._piece(b.definition("foe:archer"), Chess.ENEMY)
	b.board[1].move = 0
	b.board[4] = {}
	b.board[7].hp = 8
	b.board[7].armor = 1
	b.hands[Chess.ENEMY] = []
	b.piles[Chess.ENEMY] = ["mend_spell"]
	b.end_turn()
	game.battle_timer = 0.0
	await process_frame
	await process_frame
	var shot = chess.attack_effect
	expect(shot != null and shot.ranged and shot.attack.distance == 2 and b.board_action_used[Chess.ENEMY],
		"The normal turn loop presents the real enemy archer's two-square attack")
	if shot != null:
		while not shot.contacted and shot.elapsed < 0.19:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://chess-enemy-projectile.png")
		if not shot.contacted:
			await shot.impact
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://chess-enemy-impact.png")
		game.battle_timer = 0.0
		game._process(0.0)
		expect(b.turn == Chess.ENEMY and b.round_number == 2 and shot.losses.get_child_count() > 0,
			"The enemy hit and loss numbers play before the next round")
		await shot.finished
	await create_timer(0.35).timeout
	expect(b.turn == Chess.PLAYER and b.round_number == 3, "The next round resumes when the enemy attack completes")

	# The enemy has a clear two-square line for Ice Needle, and no board action.
	b.board[1].range = 0
	b.hands[Chess.ENEMY] = []
	b.piles[Chess.ENEMY] = ["ice_spell"]
	b.commanders[Chess.PLAYER].armor = 1
	b.commanders[Chess.PLAYER].hp = 8
	chess.render()
	chess.end_turn_button.pressed.emit()
	game.battle_timer = 0.0
	await process_frame
	await process_frame
	expect(chess.reveal_card != null and chess.attack_effect == null and b.turn == Chess.ENEMY
		and b.played_cards[-1].card.name == "冰针" and chess.cells[7].get_node("Armor").get_child(0).text == "1",
		"The enemy reveals Ice Needle before launch, with the target still showing its pre-hit armor")
	var spell_deadline := Time.get_ticks_msec() + 2400
	while chess.attack_effect == null and Time.get_ticks_msec() < spell_deadline:
		await process_frame
	var spell = chess.attack_effect
	expect(spell != null and spell.spell and not spell.attack.has("element")
		and spell.attack.from == 1 and spell.attack.target == 7,
		"The enemy casts Ice Needle from the ally with an open line")
	if spell != null:
		if not spell.contacted:
			await spell.impact
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://chess-ice-needle-impact.png")
		game.battle_timer = 0.0
		game._process(0.0)
		expect(b.turn == Chess.ENEMY and spell.attack.slowed and spell.attack.armor_loss == 1,
			"The enemy turn waits through the Ice Needle impact and slow")
		await spell.finished
	spell_deadline = Time.get_ticks_msec() + 3200
	while b.turn != Chess.PLAYER and Time.get_ticks_msec() < spell_deadline:
		await process_frame
	expect(b.turn == Chess.PLAYER and b.round_number == 4 and chess.reveal_card == null,
		"The next player turn follows the enemy spell and its card history update")
	await point_at(history.rows.get_child(0))
	expect(history.popover.visible and history._title.text == "冰针" and history._shade.visible,
		"The enemy spell opens as a battle history entry with a grayscale overlay")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://chess-history-spell.png")
	await point_at(chess.cells[8])
	await create_timer(0.20).timeout
	expect(not history.popover.visible and not history._shade.visible, "Leaving the history restores the board")

	# Stage the last attack after exercising the normal opening and turn loop.
	enemy_square = b.board.find(b.commanders[Chess.ENEMY])
	b.board[enemy_square] = {}
	b.board[1] = b.commanders[Chess.ENEMY]
	b.board[4] = b.board[7]
	b.board[7] = {}
	b.commanders[Chess.ENEMY].hp = 1
	b.commanders[Chess.ENEMY].armor = 0
	chess.render()
	chess.cells[4].pressed.emit()
	chess.cells[1].pressed.emit()
	var strike = chess.attack_effect
	expect(strike != null and not strike.ranged and b.outcome == "victory",
		"The lethal player move starts a melee attack as the combat resolves")
	if strike != null:
		await strike.impact
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://chess-player-impact.png")
		game.battle_timer = 0.0
		game._process(0.0)
		var destination: Vector2 = strike._tile_rect(chess.cells[1]).get_center()
		expect(game.combat == b and game.modal_layer.get_child_count() == 0
			and strike.defender.modulate.a > 0.0
			and not (strike.attacker.position + strike.attacker.size / 2.0).is_equal_approx(destination),
			"The victory screen waits for the melee hit and the occupation animation")
		await strike.finished
		expect(strike.defender.modulate.a == 0.0
			and (strike.attacker.position + strike.attacker.size / 2.0).is_equal_approx(destination),
			"The defender fades before the attacker settles into the captured square")
	await create_timer(0.3).timeout
	expect(game.combat == null and b.outcome == "victory" and game.modal_layer.find_child("ShopView", true, false) != null,
		"The last chess attack opens the post-battle shop")
	expect(r.data.tiles[p].enemies.is_empty() and not r.data.rewards.is_empty(),"Victory settles once with actual rewards")
	var checkpoint = JSON.parse_string(FileAccess.get_file_as_string(r.save_path))
	expect(checkpoint is Dictionary and checkpoint.get("pending_battle", {"missing": true}).is_empty()
		and checkpoint.get("tiles", {}).get(p, {}).get("enemies") == [] and checkpoint.get("rewards") == r.data.rewards
		and checkpoint.get("pending_victory", {}).get("coins", 0) > 0,
		"Battle settlement auto-saves the cleared encounter and the reward")
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://battle-victory-result.png")
	game._continue_run(false)
	var victory_screen = game.modal_layer.find_child("ShopView", true, false)
	expect(victory_screen != null, "Continuing after victory restores the post-battle shop")
	if victory_screen != null:
		for button in victory_screen.find_children("*", "Button", true, false):
			if button.text == "返回远征":
				button.pressed.emit()
				break
	expect(game.combat == null and not r.data.has("pending_victory") and r.data.rewards == checkpoint.get("rewards"),
		"Acknowledging the settlement returns to exploration without re-awarding loot")
	# Recruitment gifts and a victory drop can each have multiple story pages.
	var page_budget: int = maxi(2, r.data.relic_intros.size() * 8)
	for page in page_budget:
		if r.relic_intro().is_empty() or not game.modal_layer.has_node("StoryScreen"):
			break
		for pressed in [true, false]:
			var event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.position = root.get_visible_rect().size * Vector2(0.76, 0.30)
			root.push_input(event, true)
		await process_frame
	expect(r.relic_intro().is_empty(), "Any victory relic introduction can be completed after the results")
	game.set_process(false)
	# A normal NPC conflict uses the same injury state, not a cosmetic non-lethal shortcut.
	r.actor("ember").position = p
	r.data.tiles[p].npc = "ember"
	r.data.story.ember.met = true
	r.actor("ember").hp = 0
	expect(r.save_game().ok and r.load_game().ok and r.actor("ember").hp == 0,
		"Continuing preserves an injured NPC")
	r.actor("ember").hp = r.actor("ember").hp_max
	r.data.lamp_coins = 52
	var cell: String = r.actor("hero").position
	r.data.tiles[cell].enemies.clear()
	r.data.tiles[cell].npc = "ember"
	r.data.pending_victory = {"enemies": 1, "members": ["hero"], "revived": [], "relic": ""}
	r.open_battle_shop()
	r.data.battles = 2
	game._shop_dialog("", {"category": "companion", "id": "ember"})
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://companion-recruitment.png")
	var recruit = game.modal_layer.find_child("ConfirmTrade", true, false)
	expect(recruit != null and not recruit.disabled, "The merchant offers the recovered companion")
	recruit.pressed.emit()
	expect(r.actor("ember").joined and r.data.lamp_coins == 44 and game.modal_layer.has_node("StoryRewards"),
		"Recruitment charges the wallet and opens the gift receipt")
	for button in game.modal_layer.find_children("*", "Button", true, false):
		if button.text.begins_with("返回商店"):
			button.pressed.emit()
			break
	game._leave_battle_shop()
	game._show_character_codex()
	var codex = game.modal_layer.get_node("CharacterCodex")
	codex._select_character("ember")
	codex._set_tab(2)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://companion-piece.png")
	expect(codex.find_child("ConfirmCompanionBreakthrough", true, false) == null and r.data.lamp_coins == 44,
		"The native piece tab offers no post-recruitment advancement action")
	game._inventory_dialog("hero", 1, r.actor("hero").equipment.weapon)
	await process_frame
	await RenderingServer.frame_post_draw
	var inventory := game.modal_layer.find_child("InventoryTabs", true, false) as TabContainer
	var gear_details: VBoxContainer = inventory.get_child(1).details
	var gear_buttons := gear_details.find_children("*", "Button", true, false)
	expect(gear_buttons.any(func(button): return button.text == "阅读装备故事")
		and not gear_buttons.any(func(button): return "强化" in button.text),
		"Native equipment detail has no enhancement action")
	root.get_texture().get_image().save_png("user://equipment-detail.png")
	await capture_healing()
	await capture_equipping()
	print("NATIVE SESSION: %d checks, %d failures" % [checks,failures])
	game.queue_free()
	await create_timer(1.0).timeout
	quit(0 if failures==0 else 1)

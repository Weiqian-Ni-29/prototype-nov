extends SceneTree
## Presentation fixtures, deliberately separate from no-cheat end-to-end journeys.
const Main = preload("res://scenes/main.tscn")
const Catalog = preload("res://scripts/domain/catalog.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Chess = preload("res://scripts/domain/chess_battle.gd")
const Items = preload("res://scripts/domain/expedition_items.gd")
const Lettering = preload("res://scripts/presentation/lettering.gd")
var game: Node
var destination = ProjectSettings.globalize_path("res://../test-results/harvest-visuals").simplify_path()
var checks = 0
var failed = false

func _initialize() -> void:
	call_deferred("execute")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failed = true
		printerr("FAIL VISUAL: ", label)

func capture(name: String) -> void:
	await process_frame
	# Native windows may be occluded during automation; render explicitly.
	RenderingServer.force_draw()
	if game.modal_layer.has_node("StoryScreen"):
		inspect_story_layout()
	var image = root.get_texture().get_image()
	expect(image != null and image.get_width() > 800, "Rendered image " + name)
	if image:
		var error = image.save_png(destination.path_join(name + ".png"))
		expect(error == OK, "Saved image " + name)

func story_text() -> Label:
	var stage = game.modal_layer.get_node_or_null("StoryScreen")
	return stage.find_child("StoryText", true, false) as Label if stage != null else null

func story_page() -> Vector2i:
	var stage = game.modal_layer.get_node_or_null("StoryScreen")
	var counter = stage.find_child("PageCounter", true, false) as Label if stage != null else null
	expect(counter != null and counter.is_visible_in_tree(), "Rendered page counter exists")
	if counter == null:
		return Vector2i.ZERO
	var pattern = RegEx.new()
	pattern.compile("^第 ([0-9]+) / ([0-9]+) 页$")
	var matched = pattern.search(counter.text)
	expect(matched != null, "Rendered counter uses 第 n / m 页")
	if matched == null:
		return Vector2i.ZERO
	var page = Vector2i(int(matched.get_string(1)), int(matched.get_string(2)))
	expect(page.x >= 1 and page.x <= page.y, "Rendered page index is valid")
	return page

func inspect_story_layout() -> void:
	var stage = game.modal_layer.get_node_or_null("StoryScreen")
	var label = story_text()
	if stage == null or label == null:
		expect(false, "Story screen and named body Label are visible")
		return
	var background = stage.get_child(0) as TextureRect
	expect(background != null and background.texture != null
		and background.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
		and background.get_global_rect().is_equal_approx(root.get_visible_rect()),
		"Story art covers the viewport at its original aspect ratio")
	var dialogue = stage.get_node("Dialogue") as Control
	expect(not dialogue is Container, "Dialogue is fixed rather than sized by its text")
	expect(dialogue.find_children("*", "ScrollContainer", true, false).is_empty(), "Rendered body never needs scrolling")
	var frame = dialogue.get_global_rect()
	expect(frame.position.y > stage.size.y * 0.65 and root.get_visible_rect().encloses(frame), "Dialogue stays inside the bottom of the screen")
	expect(frame.encloses(label.get_global_rect()), "Rendered body rectangle stays inside Dialogue")
	var line_count = label.get_line_count()
	var height = 0.0
	for line in line_count:
		height += label.get_line_height(line)
	height += maxi(0, line_count - 1) * label.get_theme_constant("line_spacing")
	expect(height <= label.size.y, "Every rendered body line fits, including the last line")
	expect(label.lines_skipped == 0 and label.visible_characters == -1
		and (label.max_lines_visible == -1 or label.max_lines_visible >= line_count), "Rendered text does not hide overflowing lines or characters")
	var measured = label.get_theme_font("font").get_multiline_string_size(label.text,
		HORIZONTAL_ALIGNMENT_LEFT, label.size.x, label.get_theme_font_size("font_size"), -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	expect(measured.x <= label.size.x, "Rendered glyphs fit the real body width")
	var page = story_page()
	var counter = stage.find_child("PageCounter", true, false) as Label
	expect(counter != null and not dialogue.is_ancestor_of(counter)
		and counter.get_global_rect().end.y < frame.position.y, "Page counter is in the header")
	for actor in stage.find_children("StoryActor*", "TextureRect", true, false):
		var portrait_rect: Rect2 = actor.get_global_rect()
		expect(portrait_rect.position.y < stage.size.y * 0.31 and portrait_rect.end.y > frame.position.y,
			"Portrait reaches into the scene above and the shaded dialogue area below")
	expect((story_button("上一页") != null) == (page.x > 1), "Previous page is shown only after page one")
	var forward := story_button("继续")
	expect(story_button("下一页") == null and (forward == null or forward.text != "继续"), "Story has no redundant forward buttons")
	var column = stage.get_node_or_null("StoryChoices") as Control
	if page.x < page.y:
		expect(column == null, "Intermediate screenshots expose no decisions")
	if column != null:
		var choices = column.get_global_rect()
		expect(choices.position.x > stage.size.x * 0.5 and root.get_visible_rect().encloses(choices), "Choices stay in the right column")
		expect(not frame.intersects(choices), "Story text and choices do not overlap")
	var leaves: Array[Control] = []
	for control in stage.find_children("*", "Control", true, false):
		if (control is Label or control is Button) and control.is_visible_in_tree():
			expect(root.get_visible_rect().encloses(control.get_global_rect()), "Rendered story control stays on screen: " + control.name)
			for other in leaves:
				if not control.is_ancestor_of(other) and not other.is_ancestor_of(control):
					expect(not control.get_global_rect().intersects(other.get_global_rect()), "Rendered controls do not overlap: %s / %s" % [control.name, other.name])
			leaves.append(control)

func advance_story() -> void:
	await process_frame
	var stage = game.modal_layer.get_node_or_null("StoryScreen")
	expect(stage != null and not stage.has_node("StoryChoices"), "Mouse reading does not skip a choice")
	if stage == null or stage.has_node("StoryChoices"):
		return
	inspect_story_layout()
	await click_at(root.get_visible_rect().size * Vector2(0.76, 0.30))

func advance_until_text(fragment: String) -> void:
	for index in range(128):
		if story_contains(fragment):
			return
		if not game.modal_layer.has_node("StoryScreen"):
			break
		await advance_story()
	expect(false, "Bounded story reading reaches: " + fragment)

func finish_linear_story() -> void:
	for index in range(128):
		if not game.modal_layer.has_node("StoryScreen"):
			return
		await advance_story()
	expect(false, "Bounded linear story reaches its destination")

func capture_story_body(prefix: String, expected: String) -> PackedStringArray:
	await process_frame
	var first = story_page()
	expect(first.x == 1 and first.y <= 128, "Capture starts at page one with a bounded page count")
	var pages = PackedStringArray()
	for index in range(mini(first.y, 128)):
		inspect_story_layout()
		expect(story_page() == Vector2i(index + 1, first.y), "Actual mouse click advances exactly one rendered page")
		var label = story_text()
		if label == null:
			return pages
		pages.append(label.text)
		if index == 0:
			await capture(prefix + "-first")
		if index == 1:
			await capture(prefix + "-next")
			await click_story_button("上一页")
			expect(story_page() == Vector2i(1, first.y) and story_text().text == pages[0], "Mouse previous restores the complete first page")
			await capture(prefix + "-previous")
			await click_at(root.get_visible_rect().size * Vector2(0.76, 0.30))
			expect(story_page() == Vector2i(2, first.y) and story_text().text == pages[1], "Returning to next page preserves the text")
		if index == first.y - 1:
			await capture(prefix + "-last")
		else:
			await click_at(root.get_visible_rect().size * Vector2(0.76, 0.30))
	expect("".join(pages).replace("\n", "") == expected.replace("\n", ""), "Captured pages preserve every word, including the final paragraph: " + prefix)
	return pages

func story_button(prefix: String) -> Button:
	for button in game.modal_layer.find_children("*", "Button", true, false):
		if button.text.begins_with(prefix):
			return button
	return null

func click_story_button(prefix: String) -> bool:
	var button = story_button(prefix)
	expect(not prefix.is_empty() and button != null and not button.disabled, "Rendered story button: " + prefix)
	if prefix.is_empty() or button == null or button.disabled:
		return false
	var parent = button.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			parent.ensure_control_visible(button)
		parent = parent.get_parent()
	await process_frame
	await click_at(button.get_global_rect().get_center())
	return true

func click_at(point: Vector2) -> void:
	for pressed in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event, true)
	await process_frame

func await_story_choices() -> bool:
	for index in range(128):
		var stage = game.modal_layer.get_node_or_null("StoryScreen")
		if stage == null:
			expect(false, "Story stays open while advancing to choices")
			return false
		if stage.has_node("StoryChoices"):
			await process_frame
			inspect_story_layout()
			return true
		await advance_story()
	expect(false, "Rendered story reaches choices without unbounded clicks")
	return false

func quest_option_label(result: Dictionary, id: String) -> String:
	for option in result.get("options", []):
		if option.id == id:
			return str(option.text)
	expect(false, "Quest option has a visible label: " + id)
	return ""

func story_contains(text: String) -> bool:
	var label = story_text()
	return label != null and label.text.contains(text)

func open_recruitment_shop(id: String) -> bool:
	var run = game.run
	var cell: String = run.actor(id).position
	run.retreat_party(cell)
	run.data.tiles[cell].enemies.clear()
	run.data.tiles[cell].npc = id
	run.data.pending_victory = {"enemies": 1, "members": ["hero"], "revived": [], "relic": ""}
	run.open_battle_shop()
	game.selected_id = "hero"
	game._refresh()
	game._shop_dialog("", {"category": "companion", "id": id})
	return true

func inspect_portrait_silhouette(portrait: Texture2D, key: String) -> void:
	if portrait == null:
		return
	var pixels = portrait.get_image()
	var size = pixels.get_size()
	var has_head = false
	var has_hem = false
	for y in range(0, size.y, 4):
		var height = float(y) / size.y
		if height >= 0.18 and height <= 0.91:
			continue
		var opaque = 0
		for x in range(0, size.x, 4):
			if pixels.get_pixel(x, y).a > 0.65:
				opaque += 1
		if opaque >= 4:
			has_head = has_head or height < 0.18
			has_hem = has_hem or height > 0.91
	expect(has_head and has_hem, "The visible silhouette reaches both framing bands: " + key)

func inspect_character_poses() -> void:
	var ids = Catalog.COMPANIONS.keys() + ["hero"]
	for id in ids:
		var portrait = game._story_portrait(id)
		expect(portrait is Texture2D, "Normal portrait is available " + id)
		inspect_portrait_silhouette(portrait, id)
		var regions: Array[Rect2] = []
		for pose in ["serious", "friendly", "grief", "anger", "surprise", "battle"]:
			var posed = game._story_portrait(id, pose)
			expect(posed is AtlasTexture, "Pose loads from a distinct cell " + id + "/" + pose)
			if posed is AtlasTexture:
				expect(not regions.has(posed.region), "Pose is a separate illustration " + id + "/" + pose)
				regions.append(posed.region)
				inspect_portrait_silhouette(posed, id + "/" + pose)

func capture_finale() -> void:
	game._close_modal()
	game._start_new(false)
	var run = game.run
	var hero = run.actor("hero")
	hero.position = run.data.boss
	run.data.tiles[hero.position].enemies = ["war_god"]
	var battle := Chess.new()
	var encounter = {"position": hero.position, "origin": hero.position, "npc": "", "ambush": false}
	expect(battle.begin(run, encounter, run.card_deck()).ok, "Finale starts the actual boss battle")
	game.combat = battle
	game._refresh()
	await capture("battle-stamper")
	expect(battle.commanders[Chess.ENEMY].name == "盖章人", "The finale fights the stamp keeper")
	battle.commanders[Chess.ENEMY].hp = 0
	expect(battle._check_outcome() and battle.outcome == "victory", "Breaking the winch resolves combat directly")
	game.combat = null
	game._ending_story()
	await capture("story-surface")
	await capture_story_body("ending-quiet", game.narrative.main_ending().text)
	game._close_modal()

func capture_journey_reveal() -> void:
	var option := game.ui.find_child("JourneyChoice2", true, false) as Button
	expect(option != null and option.text.ends_with("高赌注") and root.get_visible_rect().encloses(option.get_global_rect()),
		"The journey displays an on-screen action with its stake.")
	if option != null:
		await click_at(option.get_global_rect().get_center())
		expect(game.ui.find_child("JourneyChoice2", true, false) == null, "Revealing the result closes all choices.")
		await capture("journey-revealed")

func hover_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)

func capture_choices() -> void:
	var original: bool = game.reduce_chess_movement
	game.reduce_chess_movement = false
	game._start_new(true, {"coat": 0})
	var route: Dictionary = game.run.data.journey
	route.route[1] = "woods"
	route.step = 1
	route.history.append({"settled": true})
	game._refresh()
	await process_frame
	var screen = game.ui.get_node("JourneyScreen")
	var scene = screen.vignette
	var first := screen.find_child("JourneyChoice0", true, false) as Button
	var door := screen.find_child("JourneyChoice1", true, false) as Button
	var wall := screen.find_child("JourneyChoice2", true, false) as Button
	var before: Dictionary = game.run.data.duplicate(true)
	hover_at(root.get_visible_rect().get_center())
	if "--motion-sample" in OS.get_cmdline_user_args():
		await sample_choices([first, door, wall])
		game.reduce_chess_movement = original
		game._show_opening(game.Screen.MENU)
		await create_timer(0.5).timeout
		return
	await create_timer(0.9).timeout
	expect(scene.actor == "courier" and scene.avatar.texture == game._story_portrait("courier")
		and scene.house != null and scene.time > 0, "Unvoiced encounter stages the courier and the house")
	var threshold: Vector2 = scene.house.to_global(Vector2(607, 696))
	expect(threshold.x > scene.avatar.get_global_rect().end.x and threshold.y < first.get_global_rect().position.y,
		"The lit door is visible between the courier and the action panel")
	await capture("choice-woods")
	first.grab_focus()
	await create_timer(0.28).timeout
	expect(scene.house.bread > 0.8, "Keyboard focus previews the sesame cake")
	hover_at(door.get_global_rect().get_center())
	await create_timer(0.32).timeout
	expect(scene.house.door > 0.8 and scene.ribbons[1].heat > 0.8, "Hovering lights the correct doorway and choice")
	await capture("choice-door")
	hover_at(root.get_visible_rect().get_center())
	await process_frame
	expect(scene.selected == 0, "Leaving a hovered button restores the keyboard selection")
	screen.set_reduced(true)
	expect(not scene.city.dust.visible and not scene.city.dust.currents[0].emitting,
		"Quiet mode stops the active city's particle streams")
	hover_at(wall.get_global_rect().get_center())
	await process_frame
	expect(not scene.is_processing() and not screen.weather.is_processing() and scene.house.wall == 1.0
		and scene.look == Vector2.ZERO, "Reduced motion stops both layers and retains instant feedback")
	expect(before == game.run.data, "Motion, focus and previews do not reveal or roll a result")
	screen.set_reduced(false)
	expect(scene.city.dust.visible and scene.city.dust.currents[0].emitting,
		"Weather resumes in the same city after quiet mode")
	await click_at(first.get_global_rect().get_center())
	await create_timer(0.42).timeout
	var stamp := game.ui.find_child("ChoiceStamp", true, false) as Label
	expect(game.ui.get_node("JourneyScreen").vignette == scene and scene.house.bread == 1.0,
		"The same animated scene holds the selected prop while the result is read")
	expect(route.history.size() == 2 and route.history[1].choice == 0 and stamp != null and stamp.modulate.a == 1.0,
		"The selection settles once and leaves a visible seal")
	await capture("choice-receipt")
	for step in [15, 17, 24, 29]:
		route.step = step
		game.run.data.traveler.coat = step % 3 if step != 24 else 1
		game._refresh()
		await create_timer(0.9).timeout
		screen = game.ui.get_node("JourneyScreen")
		var passage := Journey.encounter(game.run.data)
		var portrait: String = passage.portrait if not passage.portrait.is_empty() else "courier"
		expect(screen.vignette.avatar.texture == game._story_portrait(portrait), "Portrait matches encounter " + portrait)
		if portrait == "courier":
			expect(screen.vignette.lighting.get_shader_parameter("coat") == game.run.data.traveler.coat, "Traveler coat is preserved")
		for index in passage.choices.size():
			var button := screen.find_child("JourneyChoice%d" % index, true, false) as Button
			expect(button.disabled == passage.choices[index].disabled and button.tooltip_text == passage.choices[index].reason
				and root.get_visible_rect().encloses(button.get_global_rect()), "Choice and restriction fit the viewport")
			if button.disabled:
				hover_at(button.get_global_rect().get_center())
				await process_frame
				expect(screen.vignette.selected != index, "A locked choice cannot light the scene")
		await capture("choice-" + Journey.node_id(game.run.data))
	game.reduce_chess_movement = original
	game.run.new_run(41, "wayfarer", true)
	game._show_opening(game.Screen.MENU)
	# Let the audio mixer finish releasing the clock district before a
	# stand-alone capture quits, even on a fast GPU.
	await create_timer(0.25).timeout

func sample_choices(buttons: Array) -> void:
	# Optional frame sequence for reviewing motion with --fixed-fps 24.
	var directory: String = destination.get_base_dir().path_join("choice-frames")
	DirAccess.make_dir_recursive_absolute(directory)
	var cues := {30: 0, 66: 1, 108: 2, 142: 0}
	for frame in 216:
		if cues.has(frame):
			hover_at(buttons[cues[frame]].get_global_rect().get_center())
		if frame == 168:
			await click_at(buttons[0].get_global_rect().get_center())
		await process_frame
		RenderingServer.force_draw()
		var pixels := root.get_texture().get_image()
		expect(pixels.save_jpg(directory.path_join("scene-%03d.jpg" % frame), 0.95) == OK, "Rendered decision frame")

func execute() -> void:
	DirAccess.make_dir_recursive_absolute(destination)
	game = Main.instantiate()
	root.add_child(game)
	await process_frame
	var test_save = "user://visual-test-run-%d.json" % OS.get_process_id()
	game.run.save_path = test_save
	game.chosen_seed = "20261104"
	if "--choices-only" in OS.get_cmdline_user_args():
		await capture_choices()
		finish(test_save)
		return
	if "--cards-only" in OS.get_cmdline_user_args():
		game.reduce_chess_movement = true
		game._prepare()
		await create_timer(0.35).timeout
		await capture("card-preparation")
		await click_story_button("调整卡组")
		await capture("story-starter-deck-editor")
		await click_story_button("试抽")
		await create_timer(0.3).timeout
		await capture("opening-trial")
		await click_story_button("返回卡组")
		await click_story_button("返回整装")
		await capture_board_layout()
		finish(test_save)
		return
	if "--board-only" in OS.get_cmdline_user_args():
		await capture_board_layout()
		finish(test_save)
		return
	if "--maps-only" in OS.get_cmdline_user_args():
		await capture_maps()
		finish(test_save)
		return
	if "--harvest-only" in OS.get_cmdline_user_args():
		await capture_harvest()
		finish(test_save)
		return
	if "--journey-only" in OS.get_cmdline_user_args():
		game._prepare()
		await capture("story-opening")
		await click_story_button("出发")
		await capture("journey-choice")
		await capture_journey_reveal()
		await capture_finale()
		game.run.data.status = "won"
		game._ending_story()
		await capture("story-ending")
		await capture_story_body("journey-ending", game.narrative.main_ending().text)
		finish(test_save)
		return
	var menu_state = game.screen_state
	game._refresh()
	await create_timer(1.0).timeout
	await capture("01-menu")
	await capture_maps()
	await capture_choices()
	game._prepare()
	await capture("story-opening")
	await click_story_button("调整卡组")
	await capture("story-starter-deck-editor")
	await click_story_button("试抽")
	await create_timer(1.45).timeout
	await capture("opening-trial")
	await click_story_button("返回卡组")
	await click_story_button("返回整装")
	await click_story_button("出发")
	expect(game.ui.has_node("JourneyScreen") and game.modal_layer.get_child_count() == 0, "Step straight into the first stop")
	await capture("journey-choice")
	game._close_modal()
	game._show_opening(menu_state)
	await capture("01-menu-with-save")
	var resume: Button
	for button in game.ui.find_children("*", "Button", true, false):
		if button.text == "继续上次远征":
			resume = button
			break
	expect(resume != null and not resume.disabled, "A saved expedition has an enabled resume button")
	if resume != null:
		await click_at(resume.get_global_rect().get_center())
	await create_timer(0.5).timeout
	await capture("journey-resumed")
	await capture_journey_reveal()
	# Inspect every biome through the exact same battle view used in the playable game.
	game.set_process(false)
	for biome in ["plains", "forest", "mountain", "ruins", "desert", "swamp"]:
		game._start_new(false)
		var run = game.run
		var position = run.actor("hero").position
		run.data.tiles[position].terrain = biome
		run.data.tiles[position].site = ""
		for id in ["lorne", "cen", "eve", "grit", "ember", "tide"]:
			run.actor(id).position = position
			run.join_companion(id)
		run.data.tiles[position].enemies = ["spider", "furnace", "swarm", "canal"]
		var battle := Chess.new()
		var pending = {"position": position, "origin": position, "npc": "", "ambush": false}
		expect(battle.begin(run, pending, run.card_deck()).ok, "Chess battle fixture begins " + biome)
		game.combat = battle
		game._refresh()
		await process_frame
		expect(game.chess_view != null and game.chess_view.is_visible_in_tree(),
			"The playable chess board is shown over this biome")
		await capture("chess-battle-" + biome)
		expect(battle.retreat(), "Retreat from chess battle " + biome)
		game._finish_battle()
	# Seven-person inventory and portrait dialogue layout use explicit presentation fixtures.
	game.run.data.status = "exploring"
	game.run.data.pending_battle = {}
	game._inventory_dialog("hero", 0, "trail_food")
	await capture("inventory-seven-members")
	game._inventory_dialog("hero", 1, str(game.run.actor("hero").equipment.weapon))
	await capture("inventory-gear")
	game._transfer_dialog("hero", "trail_food")
	await capture("transfer-seven-members")
	game._close_modal()
	game._show_character_codex()
	var codex = game.modal_layer.get_node("CharacterCodex")
	codex._set_tab(1)
	await capture("codex-list")
	var grid_view = codex.find_child("CodexGridView", true, false) as Button
	await click_at(grid_view.get_global_rect().get_center())
	expect(game.character_codex_state.grid, "The joined grid segment opens the card layout")
	await capture("codex-grid")
	game._close_character_codex()
	# Stage the courier before recruitment at his original encounter site.
	for position in game.run.data.tiles:
		if game.run.data.tiles[position].npc == "lorne":
			game.run.actor("hero").position = position
			game.run.actor("lorne").position = position
			break
	game.run.actor("lorne").joined = false
	game.run.data.story.lorne.met = false
	game.run.data.story.lorne.relation = "unmet"
	game.run.data.tiles[game.run.actor("lorne").position].enemies.clear()
	game.run.data.lamp_coins = 8
	if not open_recruitment_shop("lorne"):
		quit(1)
		return
	await capture("courier-recruitment")
	game.modal_layer.find_child("ConfirmTrade", true, false).pressed.emit()
	if game.modal_layer.has_node("StoryRewards"):
		await click_story_button("返回商店")
	await click_story_button("返回远征")
	game._show_character_codex()
	var companion_codex = game.modal_layer.get_node("CharacterCodex")
	companion_codex._select_character("lorne")
	companion_codex._set_tab(3)
	await capture("companion-profile")
	game._close_character_codex()
	# Recruit Eve for the first time, without the earlier battle fixtures' relic rewards.
	game._start_new(false)
	game.run.actor("hero").position = game.run.actor("eve").position
	game.run.data.tiles[game.run.actor("eve").position].enemies.clear()
	if not open_recruitment_shop("eve"):
		quit(1)
		return
	await capture("eve-recruitment")
	expect(game.modal_layer.find_child("ShopView", true, false) != null, "Companion recruitment appears inside the shop")
	game._close_modal()
	expect(game.modal_layer.get_child_count() == 0 and game.ui.visible, "Closing the shop returns to the expedition")
	open_recruitment_shop("eve")
	game.modal_layer.find_child("ConfirmTrade", true, false).pressed.emit()
	expect(game.modal_layer.has_node("StoryRewards"), "Recruitment opens the illustrated relic receipt")
	await capture("eve-recruitment-reward")
	game._close_modal()
	# Instantiate every remaining enemy art family and verify its skeleton in the tree.
	for id in Catalog.ENEMIES:
		var definition = Catalog.ENEMIES[id].duplicate(true)
		definition.id = "visual_" + id
		definition.type = id
		var doll = load("res://scripts/presentation/doll.gd").new()
		game.add_child(doll)
		doll.configure(definition)
		expect(doll.skeleton.get_bone_count() >= 6, "Enemy has rig " + id)
		doll.queue_free()
	inspect_character_poses()
	await capture_finale()
	await capture_harvest()
	finish(test_save)

func finish(test_save: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(test_save + suffix):
			DirAccess.remove_absolute(test_save + suffix)
	print("VISUAL FIXTURES: %d checks; failed=%s; captures=%s" % [checks, failed, ProjectSettings.globalize_path(destination)])
	quit(1 if failed else 0)

func capture_gate() -> void:
	game._close_modal()
	game.reduce_chess_movement = false
	game._start_new(false)
	var pos: String = game.run.actor("hero").position
	game.run.data.tiles[pos].enemies = ["boar"]
	game.run.data.pending_battle = {"position":pos,"origin":pos,"npc":"","ambush":false}
	game._deck_dialog(true)
	var editors: Array = game.modal_layer.find_children("*","Control",true,false).filter(func(c): return c.get_script() == game.DeckEditor)
	expect(editors.size() == 1, "Battle preparation exists")
	if editors.is_empty():
		return
	editors[0].completed.emit(game.run.card_deck())
	var door = game.ui.get_parent().get_node_or_null("StageShutter")
	expect(door != null and game.stage_transition and game.combat == null, "The clash covers the handoff before combat")
	if not door:
		return
	var deadline := Time.get_ticks_msec()+3500
	while is_instance_valid(door) and door.elapsed < .09 and Time.get_ticks_msec() < deadline:
		await process_frame
	expect(is_instance_valid(door) and door.closure > .99 and door.audio.size() >= 3, "Metal impact coincides with closed gate")
	await capture("battle-iron")
	while game.stage_transition and Time.get_ticks_msec() < deadline:
		await process_frame
	expect(not game.stage_transition and game.ui.has_node("ChessBattle"), "Opening the gate releases battle controls")
	game.combat = null

func capture_board_layout() -> void:
	var original_size := root.size
	var previous_motion: bool = game.reduce_chess_movement
	var was_processing: bool = game.is_processing()
	game.reduce_chess_movement = false
	game._start_new(false)
	game.set_process(false)
	var pos: String = game.run.actor("hero").position
	game.run.data.tiles[pos].enemies = ["boar"]
	var battle := Chess.new()
	var pending := {"position": pos, "origin": pos, "npc": "", "ambush": false}
	expect(battle.begin(game.run, pending, game.run.card_deck()).ok, "Window layout fixture starts combat")
	battle.board[7] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	game.combat = battle
	game._refresh()
	var view = game.chess_view
	await create_timer(0.45).timeout
	expect(not view.flight_table.leaves.is_empty(), "Opening cards travel on the 3D card table")
	await capture("atlas-deal")
	await create_timer(0.75).timeout
	var models := ["courier","jadeguard","watchman","marshal","apothecary","regent","scout","boar","crawler"]
	for group in Journey.PATROLS:
		models.append_array(group)
		for id in group:
			var unit := Chess.enemy_definition(game.run,id,true,2)
			unit.leader = true
			expect(view.stage._model(unit) == id and ResourceLoader.exists("res://assets/portraits/enemies/%s.png" % id),
				"Unit uses its own model and portrait " + id)
	for model in models:
		var rig: Node3D = view.stage.scene_for(model)
		var animator: AnimationPlayer = rig.get_node("AnimationPlayer")
		for clip in ["idle","walk","strike","hurt"]:
			expect(animator.has_animation(clip) and animator.get_animation(clip).get_track_count()>=4,
				"Articulated Sculta model %s has a %s action" % [model,clip])
		rig.free()
	var hero = view.stage.actors[10]
	var opponent = view.stage.actors[7]
	expect(hero.name == "courier" and opponent.name == "boar" and hero.player.is_playing()
		and opponent.player.is_playing(), "Both sides use animated Sculta pieces")
	var shoulder: Node3D = hero.body.find_child("RightArm",true,false)
	var before := shoulder.rotation
	await create_timer(0.15).timeout
	expect(not shoulder.rotation.is_equal_approx(before), "Idle clip moves the courier's shoulder joint")
	var digits := view.cells[10].get_node("Health").get_child(0) as Label
	expect(digits.get_theme_font("font").base_font == Lettering.NUMBERS, "Combat badges use tabular-scale digits")
	var sizes := {"wide": Vector2i(1280,720), "tall": Vector2i(960,800)}
	for key in sizes:
		root.size = sizes[key]
		for pass_index in 5:
			await process_frame
		var area := root.get_visible_rect()
		var dock: Rect2 = view.hand_dock.get_global_rect()
		var grid: Rect2 = view.cells[0].get_parent().get_global_rect()
		expect(area.encloses(grid) and grid.end.y < dock.position.y and is_equal_approx(dock.end.y,area.end.y-15),
			"Hand follows the window bottom and stays clear of the board " + key)
		expect(is_equal_approx(view.rail.get_global_rect().end.x,area.end.x-15) and view.end_turn_button.get_global_rect().end.y < dock.position.y,
			"End Turn and navigation follow the right edge " + key)
		expect(grid.get_center().distance_to(view.turn_banner.get_parent().get_global_rect().get_center()) < 2.0,
			"Banner remains centered on the board " + key)
		for sq in view.cells.size():
			var projected: Vector2 = view.stage.camera.unproject_position(view.stage.tiles[sq].position)
			var button: Vector2 = view.cells[sq].get_global_rect().get_center()
			expect((projected + view.stage.global_position).distance_to(button)<2, "Projected tile aligns with button %s %d" % [key,sq])
		await capture("atlas-board-" + key)
		if key == "wide":
			await click_at(view.cells[10].get_global_rect().get_center())
			expect(hero.halo.visible and hero.player.speed_scale > 1, "A selected courier takes the ready pose")
	await click_at(view.cells[7].get_global_rect().get_center())
	var attack = view.attack_effect
	expect(attack != null, "A legal hit starts the action animation")
	if attack != null:
		await attack.impact
		await process_frame
		expect(hero.player.assigned_animation == "strike" and opponent.player.assigned_animation == "hurt",
			"Contact synchronizes the Sculta strike and recoil clips")
		await capture("atlas-impact")
		if view.attack_effect != null:
			await view.attack_effect.finished
	root.size = original_size
	await capture_card_hand(view, battle)
	game.combat = null
	for chapter in 4:
		game.run.new_run(41,"wayfarer",true)
		var route: Dictionary = game.run.data.journey
		route.step = route.route.find(Journey.OUTPOSTS[chapter][0])
		route.history.resize(route.step)
		expect(Journey.choose(game.run, route.step, 2).ok, "Challenge the patrol's elite")
		var patrol := Chess.new()
		expect(patrol.begin(game.run,game.run.data.pending_battle,game.run.card_deck()).ok, "Local patrol battle starts")
		for sq in [3,5]:
			var id: String = Journey.PATROLS[chapter][0 if sq == 3 else 1]
			patrol.board[sq] = patrol._piece(patrol.definition("foe:"+id),Chess.ENEMY)
		game.combat = patrol
		game._refresh()
		await create_timer(1.2).timeout
		for sq in [1,3,5]:
			expect(game.chess_view.stage.actors[sq].name == patrol.board[sq].enemy_art, "Deployed patrol uses its own mesh")
		await capture("patrol-" + Journey.DISTRICTS[chapter].art)
		game.combat = null
	game.reduce_chess_movement = previous_motion
	game.set_process(was_processing)
	game._show_opening(game.Screen.MENU)
	await process_frame

func capture_card_hand(view: Control, battle: RefCounted) -> void:
	# Only the visual fixture puts these specific cards together.
	battle.hands[Chess.PLAYER] = ["oathguard", "lorne", "pike", "thin_frost", "mend_spell",
		"deepwater_refuge", "temp:sidestep_spell", "coat"]
	battle.draw_count = 0
	view.render()
	for tick in 4:
		await process_frame
	for button in view.hand_buttons:
		var effect := button.find_child("CardEffect", true, false) as Label
		var tag := button.find_child("CardTag", true, false) as Control
		var cost := button.find_child("ManaCost", true, false) as Control
		expect(tag != null and effect != null and not effect.text.is_empty(), "Hand always shows a type and effect")
		if tag != null and effect != null:
			expect(not tag.get_global_rect().intersects(cost.get_global_rect()), "Card type clears its cost")
			expect(effect.size.x <= button.size.x - 10.0, "Effect fits the hand card")
	await capture("card-hand")
	view._hover_card(3)
	await process_frame
	await capture("card-hover")
	view._unhover_card(3)
	var coat := "gear:" + Items.add_gear(game.run.data, "ember_warden_armor", "common", "actor", "hero")
	var charm := "gear:" + Items.add_gear(game.run.data, "lamp_charm", "legendary", "actor", "hero")
	battle.hands[Chess.PLAYER] = ["eve", "highdrake", "temp:cup_card", "frost_tide", coat, charm]
	view.render()
	await process_frame
	await capture("card-conditions")
	for index in [2, 4, 5]:
		var button: Button = view.hand_buttons[index]
		var effect := button.find_child("CardEffect", true, false) as Label
		expect(effect.get_line_count() == 2 and effect.size.x <= button.size.x - 16,
			"Conditional effects fit on two lines " + button.accessibility_name)

func capture_maps() -> void:
	var original: bool = game.reduce_chess_movement
	game.reduce_chess_movement = false
	await capture("atlas-title")
	var title := game.ui.find_child("PaintedTitle",true,false) as TextureRect
	expect(title != null and title.texture == Lettering.TITLE and title.accessibility_name == "明日欠收",
		"The painted title retains its accessible name")
	game._prepare()
	await process_frame
	await capture("departure-prep")
	var prep = game.modal_layer.get_node("DeparturePrep")
	await click_at(prep.options.coat[1].get_global_rect().get_center())
	await click_at(prep.options.post[2].get_global_rect().get_center())
	await click_at(prep.options.gift[2].get_global_rect().get_center())
	await create_timer(1.83).timeout
	await capture("departure-red")
	expect(prep.pack.table.leaves.size() == 5 and prep.pack.table.leaves[0].showing_front, "The inline parcel presents five modeled faces")
	for control in prep.find_children("*", "Control", true, false):
		if control is Button or control is Label:
			expect(root.get_visible_rect().encloses(control.get_global_rect()), "Preparation fits " + control.name)
	await click_at(prep.find_child("PreviewMap",true,false).get_global_rect().get_center())
	await process_frame
	await capture("atlas-intro")
	var opening = game.modal_layer.get_node("RouteMap")
	var first_center: Vector2 = opening.center
	var origin := root.get_visible_rect().size * Vector2(.33,.37)
	expect(not opening.trail.can_explore(opening.world.to_local(origin),true), "The panning gesture starts away from the street")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = origin
	press.pressed = true
	root.push_input(press,true)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(-170,80)
	drag.position = origin + drag.relative
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag,true)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = drag.position
	root.push_input(release,true)
	expect(opening.center.x > first_center.x and opening.center.y < first_center.y, "Drag pans both map axes")
	var destination_point: Vector2 = Vector2(542,615) * opening.trail.units
	var pier: Vector2 = opening.trail.walker
	await click_at(opening.world.to_global(destination_point))
	await create_timer(0.21).timeout
	expect(opening.trail.walker == pier and not opening.trail.walking and opening.diorama.courier.current_animation == "idle",
		"An empty water click leaves the courier on the pier")
	var walk_to: Vector2 = opening.trail.paths[1].sample_baked(770)
	await click_at(opening.world.to_global(walk_to))
	await create_timer(0.46).timeout
	await click_at(opening.world.to_global(destination_point))
	expect(opening.diorama.courier.current_animation == "walk" and opening.trail.goal.distance_to(walk_to)<1,
		"An off-bridge click cannot interrupt a walk")
	await capture("atlas-footpath")
	var reroute: Vector2 = opening.trail.paths[0].sample_baked(780)
	await click_at(opening.world.to_global(reroute))
	var visited_pier := false
	var walk_deadline := Time.get_ticks_msec()+5500
	while opening.trail.walking and Time.get_ticks_msec() < walk_deadline:
		visited_pier = visited_pier or opening.trail.walker.distance_to(pier)<1
		await process_frame
	expect(visited_pier and opening.trail.walker.distance_to(reroute)<1 and not opening.following,
		"Changing the preview route walks back via the pier before taking the other bridge")
	await capture("atlas-fork-return")
	# A held walk follows the road. Releasing over the deck must not
	# also click a station, pan the map, or let the last target keep moving.
	var held_center: Vector2 = opening.center
	var hold_start: Vector2 = opening.trail.walker
	press.position = opening.world.to_global(hold_start)
	root.push_input(press,true)
	drag.position = opening.world.to_global(opening.trail.paths[0].sample_baked(430))
	drag.relative = drag.position-press.position
	root.push_input(drag,true)
	await create_timer(.31).timeout
	expect(opening.guiding and opening.trail.walking and opening.trail.walker.distance_to(hold_start)>10,
		"Hold and steer along the street")
	release.position = drag.position
	root.push_input(release,true)
	var held_end: Vector2 = opening.trail.walker
	await create_timer(.21).timeout
	expect(not opening.guiding and not opening.trail.walking and not opening.following and opening.trail.walker == held_end
		and opening.center.distance_to(held_center)<1, "Releasing the button stops on the street without panning or entering")
	game._close_modal()
	game.departure_draft = {}
	game._start_new()
	for chapter in 4:
		game.run.new_run(41, "wayfarer", true)
		var journey: Dictionary = game.run.data.journey
		journey.step = chapter * Journey.CHAPTER_LENGTH
		journey.history.resize(journey.step+1)
		journey.history[journey.step] = {"settled":true}
		game._route_map()
		var atlas = game.modal_layer.get_node("RouteMap")
		await process_frame
		expect(atlas.chapter == chapter, "Atlas matches journey chapter")
		expect(atlas.trail.stops.size() == (6 if chapter == 3 else 9), "Two more modeled landings in each district")
		expect(atlas.extent == Vector2(3344,1882), "The expanded world covers four times the old chart")
		var monument: String = ["whale_lock", "lung_garden", "city_weighbeam", "astral_calendar"][chapter]
		expect(atlas.diorama.space.has_node(monument) and atlas.diorama.painting.resource_path == Journey.scene_path(journey.step),
			"Landmark and painted scenery agree with the story at " + monument)
		var caption := atlas.find_child("PaintedTitle",true,false) as TextureRect
		expect(caption != null and caption.accessibility_name == atlas.district.name and caption.texture.region == Lettering.CHAPTER_ROWS[chapter],
			"Each chapter displays its own painted wordmark")
		var before: Vector2 = atlas.center
		var zoom: float = atlas.zoom
		atlas._overview()
		await create_timer(0.5).timeout
		expect(atlas.zoom < zoom and not atlas.center.is_equal_approx(before), "Overview pans away from the player and zooms out")
		await capture("atlas-" + atlas.district.art)
		expect(atlas.diorama.viewport_3d.msaa_3d == Viewport.MSAA_4X, "District uses 4x edge sampling")
		expect(atlas.stamps.size() == 3, "Each city has three physical landmarks")
		var air = atlas.diorama.dust
		expect(air.visible and air.currents.size() >= 2 and air.currents[0].emitting, "3D district weather is active")
		var route_before: Array = journey.route.duplicate()
		var state_before: int = game.run.rng.state
		var future: Button = atlas.pins[atlas.trail.stops.size()-1]
		expect(atlas.diorama.space.has_node("HighStreet") and atlas.diorama.wayposts.size()==atlas.pins.size(),
			"Live 3D streets and mail flags cover every stop")
		expect(future.is_visible_in_tree(), "The last stop has an interactive flag")
		hover_at(future.get_global_rect().get_center())
		await process_frame
		await process_frame
		expect(future.lit(), "A hovered waypost reveals its station name")
		var flag_label: Rect2 = future.frame
		flag_label.position += future.position
		expect(flag_label.has_area() and atlas.stamps.all(func(stamp): return not stamp.visible or not stamp.get_rect().intersects(flag_label)),
			"Mail flag captions stay clear of interactive landmarks")
		await capture("flag-" + atlas.district.art)
		await click_at(future.get_global_rect().get_center())
		expect(atlas.inspecting == atlas.trail.stops.size()-1 and not atlas.following, "Far station previews never start a walk")
		atlas._overview()
		await create_timer(.55).timeout
		for marker in atlas.stamps:
			expect(marker.is_visible_in_tree(), "Each map mark is visible in overview")
			var aim: Vector2 = marker.get_global_rect().get_center()
			await click_at(aim)
			var saved: int = game.run.data.transaction
			await click_at(aim)
			expect(marker.found and game.run.data.transaction == saved, "Tap to collect once, repeat to play again")
			expect(air.burst.visible and air.burst.position != Vector3.ZERO and air.get_child_count() == air.currents.size()+1,
				"Repeat taps reuse one particle burst at the landmark")
		expect(journey.route == route_before and game.run.rng.state == state_before and not atlas.following,
			"Exploring changes neither the journey nor its next roll")
		await capture("seals-" + atlas.district.art)
		var outposts: Array = [["slipway", "salt_stall"], ["echo_portal","mill_wheel"], ["bellows_tower","pour_station"], ["wind_gallery","meridian_ring"]][chapter]
		for id in outposts:
			expect(atlas.diorama.space.has_node(id), "Additional 3D landmark " + id)
		var signs: Array[Rect2] = []
		for pin in atlas.pins.values():
			if not pin.visible:
				continue
			var rect: Rect2 = pin.get_global_rect()
			expect(not signs.any(func(other): return rect.intersects(other)), "Overview pin has breathing room " + pin.text)
			signs.append(rect)
		for mark in atlas.trail.stops:
			var projected: Vector2 = atlas.diorama.camera.unproject_position(atlas.diorama.deck(mark))
			expect(projected.distance_to(atlas.world.to_global(mark)-atlas.global_position)<2,
				"Projected landing aligns with route marker")
		expect(atlas.diorama.courier.current_animation == "idle", "Courier idles on the landing")
		var spot: Vector2 = atlas.trail.walker
		await click_at(atlas.scenic_button.get_global_rect().get_center())
		await create_timer(0.54).timeout
		expect(atlas.scenic and not atlas.trail.visible and not atlas.confirm.is_visible_in_tree()
			and atlas.pins.values().all(func(pin): return not pin.visible), "The scenic view clears routes, labels and footer")
		await capture("landscape-" + atlas.district.art)
		await click_at(atlas.scenic_button.get_global_rect().get_center())
		await create_timer(0.47).timeout
		expect(not atlas.scenic and atlas.trail.walker == spot and atlas.confirm.is_visible_in_tree(), "Back from scenery without moving")
		if chapter == 0:
			var weather = atlas.weather
			await click_at(weather.to_global(weather.VENTS[chapter]))
			expect(weather.steam > 0.0 and weather.voices.steam.playing, "The visible valve releases steam and plays the local cue")
			await click_at(weather.to_global(weather.BELLS[chapter]))
			expect(weather.ringing > 0.0 and weather.voices.bell.playing, "Clicking the beacon rings the bell")
		atlas._locate()
		await create_timer(0.3).timeout
		if chapter < 3:
			for branch in 2:
				var road: String = atlas.options[branch]
				await click_at(atlas.controls[branch].get_global_rect().get_center())
				expect(atlas.selected == road, "Select road " + road)
			await capture("atlas-fork-" + atlas.district.art)
		if chapter == 0:
			var initial: Vector2 = atlas.trail.walker
			await click_at(atlas.world.to_global(atlas.trail.paths[0].sample_baked(730)))
			await create_timer(0.43).timeout
			expect(atlas.trail.travel_path == 0 and atlas.trail.walker.distance_to(initial)>25, "Walk partway down the other branch")
			await click_at(atlas.world.to_global(atlas.trail.stops[2]))
			expect(not atlas.following and not game.stage_transition and journey.step == 0,
				"Clicking the street at a fork landing does not confirm the branch")
			await click_at(atlas.pins[2].get_global_rect().get_center())
			var deadline_fork := Time.get_ticks_msec()+3000
			while atlas.trail.travel_path == 0 and Time.get_ticks_msec() < deadline_fork:
				await process_frame
			expect(atlas.following and atlas.trail.walker.distance_to(initial)<1 and journey.step == 0,
				"Confirming the other branch revisits the physical junction before advancing")
			await create_timer(0.55).timeout
			expect(atlas.trail.travel_path == 1 and atlas.trail.walker.distance_to(initial)>20.0, "Courier follows the selected path")
			expect(atlas.diorama.courier.current_animation == "walk", "Travel switches to the walking clip")
			await capture("atlas-walk")
			var timeout := Time.get_ticks_msec()+7500
			while game.stage_transition and Time.get_ticks_msec() < timeout:
				var door = game.modal_layer.get_parent().get_node_or_null("StageShutter")
				if door and door.closure > 0.99:
					await capture("atlas-shutter")
					break
				await process_frame
			await create_timer(1.12).timeout
			expect(not game.stage_transition and game.run.data.journey.step == 1, "Gate opens on the chosen stage once")
			await capture("atlas-arrival")
			var heading := game.ui.find_child("JourneyStoryTitle",true,false) as Label
			var passage := game.ui.find_child("JourneyStoryBody",true,false) as Label
			expect(heading.get_theme_font("font").base_font == Lettering.BRUSH and passage.get_theme_font("font").base_font == Lettering.WRITING,
				"Story headings and live dialogue use their respective brush and writing fonts")
		game._close_modal()
	var route: Dictionary = game.run.data.journey
	route.step = 3 * Journey.CHAPTER_LENGTH - 1
	route.history.resize(route.step + 1)
	route.history[route.step] = {"settled":true}
	game._route_map()
	var exit_map = game.modal_layer.get_node("RouteMap")
	await process_frame
	await click_at(exit_map.confirm.get_global_rect().get_center())
	var deadline := Time.get_ticks_msec()+5200
	while game.stage_transition and Time.get_ticks_msec() < deadline:
		await process_frame
	var arrival = game.modal_layer.get_node_or_null("RouteMap")
	expect(arrival != null and arrival.chapter == 3 and route.step == 3 * Journey.CHAPTER_LENGTH and not game.stage_transition,
		"The shutters reopen on the next district and release the input lock")
	if arrival != null:
		await capture("atlas-next-chapter")
		await click_at(arrival.confirm.get_global_rect().get_center())
		await capture("atlas-clock-approach")
	await capture_gate()
	await capture_board_layout()
	game.run.new_run(41, "wayfarer", true)
	game.reduce_chess_movement = original
	game._show_opening(game.Screen.MENU)

func capture_harvest() -> void:
	game._close_modal()
	game._prepare()
	await create_timer(1.84).timeout
	await capture("harvest-prologue")
	game._close_modal()
	game._show_opening(game.Screen.MENU)
	game._start_new()
	game.set_process(false)
	var run = game.run
	for id in run.data.journey.route:
		run.data.journey.step = run.data.journey.route.find(id)
		game._refresh()
		await capture("harvest-" + id)
		expect(game.modal_layer.get_child_count() == 0, "Harvest encounter is unobstructed: " + id)
		var view = game.ui.get_node("JourneyScreen")
		var passage := Journey.encounter(run.data)
		if not passage.portrait.is_empty():
			var avatar = view.find_child("JourneyPortrait", true, false)
			expect(avatar != null and avatar.texture != null and avatar.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
				"Pixel portrait is loaded without smoothing: " + id)
		for control in view.find_children("*", "Control", true, false):
			if control is Label or control is Button:
				expect(root.get_visible_rect().encloses(control.get_global_rect()), "Harvest dialogue and choices fit: " + id + "/" + control.name)
	for ending in ["renew", "silence", "dawn", "undelivered"]:
		run.data.status = "failed" if ending == "undelivered" else "won"
		run.actor("hero").hp = 0 if ending == "undelivered" else run.actor("hero").hp_max
		run.data.battles = 1 if ending == "undelivered" else 4
		run.data.journey.ending = "" if ending == "undelivered" else ending
		run.data.flags.failure_reason = "己方主战者倒下，远征在这里中断了。"
		game._refresh()
		var epilogue: Dictionary = game.narrative.main_ending()
		var view = game.ui.get_node("JourneyScreen")
		expect(view.find_child("JourneyStoryTitle", true, false).text == epilogue.title
			and view.find_child("JourneyStoryBody", true, false).text == epilogue.summary,
			"The finished record shows the outcome instead of the last encounter: " + ending)
		await capture("harvest-record-" + ending)
		for control in view.find_children("*", "Control", true, false):
			if control is Label or control is Button:
				expect(root.get_visible_rect().encloses(control.get_global_rect()), "Ending record fits: " + ending + "/" + control.name)
		game._ending_story()
		var backdrop = game.modal_layer.get_node("StoryScreen").get_child(0) as TextureRect
		expect(backdrop.texture.resource_path == "res://assets/story/%s.png" % epilogue.scene,
			"The ending reader loads the chosen artwork: " + ending)
		await capture_story_body("harvest-ending-" + ending, epilogue.text)
		game._close_modal()
	# A rendered contact sheet for reviewing the eight project assets together.
	game._clear(game.ui)
	var backdrop := ColorRect.new()
	backdrop.color = Color("151d2b")
	game.ui.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	backdrop.add_child(column)
	game._story_region(column, 0.04, 0.03, 0.96, 0.97)
	game._text(column, "明日欠收 · 砂港人物", 32, game.gold)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	for id in ["gate", "hospital", "council", Journey.FINAL, "valley", "ridge", "camp", "girl_lamp"]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
		var avatar := TextureRect.new()
		avatar.texture = game._story_portrait(Journey.SPEAKERS[id][1])
		avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		avatar.custom_minimum_size = Vector2(250, 260)
		avatar.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.add_child(avatar)
		var label = game._text(cell, Journey.SPEAKERS[id][0], 23, game.gold)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	await capture("harvest-cast")

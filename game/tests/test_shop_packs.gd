extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Run = preload("res://scripts/domain/expedition.gd")
const Packs = preload("res://scripts/domain/shop_packs.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Items = preload("res://scripts/domain/expedition_items.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Effect = preload("res://scripts/presentation/shop_pack_effect.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const Preview = preload("res://scripts/presentation/pack_preview.gd")
const Prep = preload("res://scripts/presentation/departure_prep.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("execute")

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func shop(run: RefCounted, journey: bool = false) -> void:
	run.save_path = "user://test-shop-packs-%d.json" % OS.get_process_id()
	var seed_value := 73
	if journey:
		while Journey._draw(0, Journey._roller(str(seed_value), "result:0:0")) != "shop":
			seed_value += 1
	run.new_run(seed_value, "wayfarer", journey)
	if journey:
		expect(Journey.choose(run, 0, 0).ok, "A normal journey action reveals the shop.")
		run.data.lamp_coins = 42
		return
	run.data.pending_victory = {"enemies": 1, "members": ["hero"], "revived": [], "relic": ""}
	run.open_battle_shop()
	run.data.lamp_coins = 42

func check_transactions() -> void:
	var run := Run.new()
	shop(run)
	var cell: String = run.actor("hero").position
	var appearances := 0
	for round_number in 240:
		var stock := Packs.stock(run.data, cell, round_number)
		appearances += int(stock.relic_pack)
		expect(stock.card_pack and stock.relic_stock.size() == 2, "A stock round has a card pack and two relics.")
	expect(appearances > 40 and appearances < 80, "Independent stock rolls approximate the 25% offer chance.")
	var baseline := run.card_deck()
	var copy: Dictionary = run.data.card_copies.duplicate()
	var failing_path: String = run.save_path
	run.save_path += "/missing"
	var unchanged := run.data.duplicate(true)
	expect(not run.buy_pack("hero", "card").ok and run.data == unchanged, "A failed checkpoint rolls back price, stock, and loot.")
	run.save_path = failing_path
	expect(run.buy_pack("hero", "card").ok and run.data.lamp_coins == 34 and run.card_deck() == baseline,
		"First pack costs 8 and never auto-adds to the deck.")
	var saved: Dictionary = run.data.pending_pack.duplicate(true)
	expect(saved.entries.size() == 5 and saved.entries[3].id.begins_with("gear:")
		and saved.entries.slice(0, 3).all(func(entry): return Cards.is_collectible_spell(entry.id)),
		"Pack is three spells, a piece of gear, and a finale.")
	expect(saved.entries.any(func(entry): return not copy.has(entry.id) and not entry.id.begins_with("gear:")),
		"This fixture receives an unowned spell.")
	var spell := Cards.owned_definition(saved.entries[0].id,run.data)
	var hint := Preview.hint(saved.entries[0].id,run.data)
	expect(hint.caption == "法术 · %d费" % spell.cost and not hint.caption.contains(spell.name),
		"A spell previews its real cost without rolling a rarity or naming the card.")
	var fixture := run.data.duplicate(true)
	var gear: Dictionary = fixture.gear_instances[saved.entries[3].id.trim_prefix("gear:")]
	for quality in Gear.QUALITIES.size():
		gear.quality = Gear.QUALITIES[quality]
		hint = Preview.hint(saved.entries[3].id,fixture)
		expect(hint.caption.begins_with(Gear.QUALITY_NAMES[quality] + " · ") and hint.color == Preview.QUALITY_COLORS[quality],
			"Gear backs use the actual bound quality and color for " + gear.quality)
	expect(not run.buy_pack("hero", "card").ok and not run.refresh_shop("hero").ok and run.data.lamp_coins == 34,
		"Another purchase and refresh are blocked while a pack is pending.")
	expect(run.open_pack(int(saved.id)).ok and run.reveal_pack_cards(int(saved.id), [4, 0]).ok,
		"Players can reveal the finale first.")
	var second := Run.new()
	second.save_path = run.save_path
	expect(second.load_game().ok and second.data.pending_pack.entries == saved.entries
		and second.data.pending_pack.revealed == [4, 0] and second.data.lamp_coins == 34,
		"Loading restores the same cards, order, and wallet.")
	expect(second.reveal_pack_cards(int(saved.id), [0, 1, 2, 3, 4]).ok and second.data.pending_pack.revealed.size() == 5
		and second.add_pack_card(int(saved.id), 3).ok and second.add_pack_card(int(saved.id), 3).ok
		and second.card_deck() == baseline + [saved.entries[3].id] and second.finish_pack(int(saved.id)).ok,
		"All-reveal and repeated add settle the same bound item only once.")
	expect(second.refresh_shop("hero").ok and Packs.card_price(second.data) == 12, "Later packs cost 12.")
	for id in Cards.collectible_spells():
		second.data.card_copies[id] = 2
	var before := int(second.data.lamp_coins)
	expect(second.buy_pack("hero", "card").ok, "A pack can be purchased with a full spell collection.")
	var overflow: Dictionary = second.data.pending_pack
	var refunds: int = overflow.entries.filter(func(entry): return entry.refund).size()
	expect(second.data.lamp_coins == before - 12 and second.open_pack(int(overflow.id)).ok
		and second.reveal_pack_cards(int(overflow.id), [0, 1, 2, 3, 4]).ok
		and second.reveal_pack_cards(int(overflow.id), [0, 1, 2, 3, 4]).ok
		and refunds >= 3 and before - 12 + refunds == int(second.data.lamp_coins),
		"Each overflow spell gives exactly one lamp coin.")

func check_relic_and_migration() -> void:
	var run := Run.new()
	shop(run)
	run.data.battle_shop.relic_pack = true
	run.grant_relic("lamp_badge", "hero", run.actor("hero").position)
	expect(run.buy_pack("hero", "relic").ok and run.data.lamp_coins == 24, "The relic pack costs 18.")
	var receipt: Dictionary = run.data.pending_pack
	var pick: String = receipt.entries[1]
	expect(receipt.entries.size() == 3 and not receipt.entries.has("lamp_badge")
		and receipt.entries.all(func(id): return receipt.entries.count(id) == 1),
		"The pack presents three distinct candidates and excludes a held passive relic.")
	expect(run.open_pack(int(receipt.id)).ok and not run.finish_pack(int(receipt.id)).ok
		and run.select_pack_relic(int(receipt.id), pick).ok and run.load_game().ok
		and run.data.pending_pack.selected == pick, "Relic selection remains pending across a reload.")
	expect(run.finish_pack(int(receipt.id)).ok and int(run.data.relic_inventory.get(pick, 0)) == 1
		and not run.finish_pack(int(receipt.id)).ok and run.data.relic_inventory.size() == 2,
		"Confirming claims exactly one relic and cannot be repeated.")
	shop(run)
	var cell: String = run.actor("hero").position
	var spare := Items.add_gear(run.data, "trail_blade", "rare", "actor", "hero")
	var legacy_stock := Items.add_gear(run.data, "trail_blade", "fine", "shop", cell)
	var deck := run.card_deck() + ["mend_spell", "ward", "gear:" + spare]
	run.data.card_deck = deck
	run.data.version = 16
	run.data.relic_effect_flags.chess_spell_discount = true
	run.data.battle_shop = {"cell": cell, "stock": {"trail_food": 2}, "relic_stock": {}, "refresh_count": 3}
	expect(run.save_game().ok and run.load_game().ok and run.card_deck() == deck
		and run.data.card_copies.mend_spell == 2 and run.data.card_copies.ward == 1
		and run.data.gear_instances.has(spare) and not run.data.gear_instances.has(legacy_stock)
		and run.data.relic_effect_flags.get("chess_pack_discount") and run.shop_refresh_cost(cell) == 4,
		"Version 16 preserves the equipped deck, owned instance IDs, discount, and refresh counter.")

func _press(game: Node, name: String) -> bool:
	var button := (game.ui if name == "JourneyEnter" else game.modal_layer).find_child(name, true, false) as Button
	expect(button != null and not button.disabled, "Reachable button: " + name)
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true

func _frame(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://shop-pack-" + file + ".png")

func _touch(point: Vector2, down: bool, cancelled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = 2
	event.pressed = down
	event.canceled = cancelled
	root.push_input(event, true)

func _slide(point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = point
	event.index = 2
	root.push_input(event, true)

func check_starter() -> void:
	var sample := Run.new()
	shop(sample)
	var prep := Prep.new()
	root.add_child(prep)
	prep.setup({},true,sample,prep)
	await process_frame
	expect(prep.pack.age == Effect.OPEN_TIME and not prep.backs, "Reduced motion starts with readable starter cards.")
	prep.mode_button.pressed.emit()
	await process_frame
	var deck := sample.card_deck()
	var point := prep.peek.slots[1].get_global_rect().get_center()
	_touch(point,true)
	expect(prep.peek.active == 1 and prep.peek.lift[1] == 0 and prep.peek.slots[1].tooltip_text.is_empty(),
		"A reduced-motion preview has a caption without lifting the card or exposing its tooltip.")
	expect(prep.peek.dust == null, "Reduced motion does not instantiate card dust.")
	_touch(point,false,true)
	expect(prep.turned.is_empty(), "A cancelled gesture does not turn a card.")
	_touch(point,true)
	_touch(point,false)
	expect(prep.turned.keys() == [1] and prep.peek.turning.is_empty(), "A tap turns one starter card immediately.")
	prep._turn(1)
	await process_frame
	expect(prep.peek.slots[1].tooltip_text.is_empty(), "The next page has independent hidden slots.")
	prep._turn(-1)
	await process_frame
	expect(not prep.peek.slots[1].tooltip_text.is_empty() and prep.peek.slots[0].tooltip_text.is_empty(),
		"Returning to a page restores its individual reveals.")
	prep.mode_button.pressed.emit()
	expect(not prep.backs and prep.turned.is_empty() and sample.card_deck() == deck,
		"Showing every card resets the preview without modifying the deck.")
	prep.queue_free()
	await process_frame

func _check_impact(view: Control, kind: String, impact: float, file: String) -> void:
	var maximum := 0.0
	var deadline := Time.get_ticks_msec() + 3000
	var captured := false
	while view.cinematic == kind and view.elapsed < impact + 0.20 and Time.get_ticks_msec() < deadline:
		await process_frame
		maximum = maxf(maximum, view.camera.position.length())
		if not captured and view.elapsed >= impact + 0.065:
			await _frame(file)
			captured = true
	expect(maximum > 1.0 and captured, "The " + kind + " impact shakes the whole opening camera.")

func check_visual() -> void:
	var game := Main.instantiate()
	game.run.save_path = "user://test-shop-packs-%d.json" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	shop(game.run, true)
	game.reduce_chess_movement = false
	game.run.data.battle_shop.relic_pack = true
	expect(game.run.save_game().ok, "Save the real journey shop with a relic pack for visual coverage.")
	game._continue_run()
	if not _press(game, "JourneyEnter"):
		return
	await _frame("shelf")
	if not _press(game, "BuyCardPack"):
		return
	var view := game.modal_layer.find_child("ShopPackView", true, false) as Control
	await process_frame
	var start: Vector2 = view.stage.get_global_transform_with_canvas() * view.effect.parcel_bounds().get_center()
	var drop: Vector2 = view.stage.get_global_transform_with_canvas() * view.effect.drop_point()
	var pick_up := InputEventMouseButton.new()
	pick_up.position = start
	pick_up.button_index = MOUSE_BUTTON_LEFT
	pick_up.pressed = true
	root.push_input(pick_up, true)
	var travel := InputEventMouseMotion.new()
	travel.position = drop
	travel.relative = drop - start
	travel.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(travel, true)
	var release := InputEventMouseButton.new()
	release.position = drop
	release.button_index = MOUSE_BUTTON_LEFT
	root.push_input(release, true)
	expect(game.run.data.pending_pack.opened, "Dragging the parcel onto the lit sigil opens it through native input.")
	await _check_impact(view, "open", Effect.IMPACT, "rupture")
	await create_timer(0.34).timeout
	await _frame("flight")
	_press(game, "SkipPackMotion")
	await _frame("spread")
	var purchase: Dictionary = game.run.data.pending_pack.duplicate(true)
	_press(game, "ReplayPack")
	expect(view.cinematic == "open", "Replaying reuses the same native opening sequence.")
	_press(game, "SkipPackMotion")
	expect(game.run.data.pending_pack == purchase and game.run.data.lamp_coins == 34,
		"Replay preserves the purchase and does not award it again.")
	await process_frame
	await process_frame
	var first: Vector2 = view.cards[0].get_global_rect().get_center()
	var fourth: Vector2 = view.cards[3].get_global_rect().get_center()
	var hover := InputEventMouseMotion.new()
	hover.position = fourth
	root.push_input(hover,true)
	await create_timer(.20).timeout
	expect(view.preview.active == 3 and view.preview.lift[3] > .8 and not view.preview.table.leaves[3].showing_front,
		"Hover lifts the gear card while the printed face remains hidden.")
	expect(view.preview.dust is CPUParticles2D and view.preview.dust.emitting and view.preview.dust.color == view.preview.hints[3].color,
		"Preview particles match the bound item's real quality.")
	await _frame("hover")
	_touch(first,true)
	_slide(fourth)
	expect(view.preview.active == 3, "Sliding follows the finger across the card backs.")
	_touch(fourth,false)
	_touch(first,true)
	# Long presses use the input clock, independent of frame pacing and game speed.
	var deadline := Time.get_ticks_msec() + Preview.HOLD_MS + 20
	while Time.get_ticks_msec() < deadline:
		await process_frame
	_touch(first,false)
	expect(game.run.data.pending_pack == purchase and game.run.data.lamp_coins == 34,
		"Neither swiping nor long pressing reveals cards or changes a purchase.")
	view.cards[1].grab_focus()
	expect(view.preview.active == 1, "Keyboard focus previews the selected card.")
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = down
		root.push_input(key,true)
	expect(game.run.data.pending_pack.revealed == [1], "Keyboard acceptance reveals exactly the focused card.")
	await create_timer(.45).timeout
	_touch(fourth,true)
	_touch(fourth,false)
	expect(game.run.data.pending_pack.revealed == [1,3], "One short tap reveals only the tapped gear.")
	await create_timer(.25).timeout
	expect(view.stage.get_node_or_null("FoilBurst") is CPUParticles2D, "A flip emits a short-lived burst at the card edges.")
	await create_timer(.48).timeout
	expect(view.stage.find_children("*","CPUParticles2D",true,false).is_empty(), "The reveal leaves no particle emitters running.")
	if not _press(game, "FlipPackCard4"):
		return
	await _check_impact(view, "finale", Effect.FINALE_IMPACT, "finale")
	_press(game, "SkipPackMotion")
	_press(game, "FlipAllPackCards")
	await create_timer(0.60).timeout
	await _frame("results")
	_press(game, "FinishPack")
	game.reduce_chess_movement = true
	if _press(game, "BuyRelicPack") and _press(game, "OpenPack"):
		view = game.modal_layer.find_child("ShopPackView", true, false)
		expect(view.cinematic.is_empty() and view.camera.position == Vector2.ZERO, "Reduced motion prevents every shake.")
		var id: String = game.run.data.pending_pack.entries[0]
		_press(game, "PackRelic_" + id)
		await _frame("relics")
		_press(game, "FinishPack")
		expect(game.run.has_relic(id) or int(game.run.data.relic_inventory.get(id, 0)) == 1, "A relic can be selected and claimed from the native view.")
	game.queue_free()
	await create_timer(.32).timeout

func execute() -> void:
	check_transactions()
	check_relic_and_migration()
	await check_starter()
	if DisplayServer.get_name() != "headless":
		await check_visual()
	print("SHOP PACKS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

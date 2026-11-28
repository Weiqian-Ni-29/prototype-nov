extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Run = preload("res://scripts/domain/expedition.gd")
const Packs = preload("res://scripts/domain/shop_packs.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Items = preload("res://scripts/domain/expedition_items.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Effect = preload("res://scripts/presentation/shop_pack_effect.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")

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
	expect(run.buy_pack("hero", "relic").ok and run.data.lamp_coins == 26, "The relic pack costs 16.")
	var receipt: Dictionary = run.data.pending_pack
	var pick: String = receipt.entries[1]
	expect(receipt.entries.size() == 3 and not receipt.entries.has("lamp_badge")
		and receipt.entries.all(func(id): return receipt.entries.count(id) == 1)
		and receipt.entries.filter(func(id): return Relics.DATA[id].type == "P").size() == 2,
		"The pack presents two passive relics, a preparation and no held passive.")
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
		and run.data.relic_effect_flags.get("chess_pack_discount") and run.shop_refresh_cost(cell) == 5,
		"Version 16 preserves the equipped deck, owned instance IDs, discount, and refresh counter.")

func check_price_ladder() -> void:
	var run := Run.new()
	shop(run, true)
	var cell: String = run.actor("hero").position
	expect(Journey.current(run.data).coins_before == 10, "A new single-route expedition starts with ten coins.")
	var prep_prices := {}
	var passive_prices := {}
	for id in Packs.relic_pool(run.data):
		var price := Packs.relic_price(id)
		if Relics.DATA[id].type == "C":
			prep_prices[price] = true
		else:
			passive_prices[price] = true
	expect(prep_prices == {5: true, 6: true, 7: true} and passive_prices == {8: true, 11: true, 14: true}
		and Packs.RELIC_PRICE == 16, "Known single relic prices are below the price of a choice pack.")
	run.grant_relic("bargaining_counter", "hero", cell)
	run.data.relic_effect_flags.chess_pack_discount = true
	expect(Packs.card_price(run.data) == 5, "Stacked discounts still cost more than the maximum four-spell refund.")
	var uid := Items.add_gear(run.data, "frontier_guard_accessory", "legendary", "actor", "hero")
	var quoted: Dictionary = run.shop_quote(Gear.price(run.data.gear_instances[uid]), false, 1, uid)
	var before: int = run.data.lamp_coins
	expect(quoted.price == 7 and run.gear_trade("hero", uid, false).ok and run.data.lamp_coins == before + 7,
		"The legendary gear resale cap is the amount shown and the amount paid.")
	expect(run.shop_quote(Packs.relic_price("trail_boots"), false).price == 4
		and run.shop_quote(Packs.relic_price("lamp_badge"), false).price == 5,
		"Legacy relic resale is capped and active relic resale is below its purchase price.")
	expect("caution_compass" not in Packs.relic_pool(run.data)
		and run.relic_offer("price-fixture", ["caution_compass"], 1.0) == "",
		"Shops and fresh rewards cannot roll the ambush-only relic during a single-route expedition.")
	# A saved purchase from the previous economy keeps its candidates and paid amount.
	run.data.lamp_coins = 24
	run.data.battle_shop.relic_pack = false
	run.data.pack_serial = 1
	run.data.pending_pack = {"id": 1, "type": "relic", "entries": ["caution_compass", "lamp_badge", "mint_distillate"],
		"opened": true, "selected": "caution_compass", "revealed": []}
	expect(run.save_game().ok and run.load_game().ok and run.finish_pack(1).ok
		and run.has_relic("caution_compass") and run.data.lamp_coins == 24,
		"An already purchased relic pack survives repricing and pool updates without another charge.")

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
	if not _press(game, "FlipPackCard4"):
		return
	await _check_impact(view, "finale", Effect.FINALE_IMPACT, "finale")
	_press(game, "SkipPackMotion")
	_press(game, "FlipAllPackCards")
	await create_timer(0.38).timeout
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
	await process_frame

func execute() -> void:
	check_transactions()
	check_relic_and_migration()
	check_price_ladder()
	if DisplayServer.get_name() != "headless":
		await check_visual()
	print("SHOP PACKS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

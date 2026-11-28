extends SceneTree

const Run = preload("res://scripts/domain/expedition.gd")
const Items = preload("res://scripts/domain/expedition_items.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
const Chess = preload("res://scripts/domain/chess_battle.gd")
const Main = preload("res://scenes/main.tscn")

var checks = 0
var failures = 0

func _initialize() -> void:
	call_deferred("execute")

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func fixture() -> RefCounted:
	var run = Run.new()
	run.save_path = "user://test-equipment-system.json"
	run.new_run(41, "wayfarer")
	return run

func open_shop(run: RefCounted) -> String:
	run.data.pending_victory = {"enemies": 1, "members": ["hero"], "revived": [], "relic": ""}
	run.open_battle_shop()
	return run.actor("hero").position

func add_gear(run, actor: String, id: String, quality: String = "common") -> String:
	return Items.add_gear(run.data, id, quality, "actor", actor)

func equip_set(run, actor: String, set_id: String, pieces: int = 3) -> void:
	for slot in Gear.SLOTS.slice(0, pieces):
		var uid = add_gear(run, actor, set_id + "_" + slot)
		expect(run.equip(actor, uid).ok, "Equip fixture piece " + set_id + "_" + slot)

func check_catalogs() -> void:
	expect(Gear.DATA.size() == 39 and Gear.SETS.size() == 12 and Relics.DATA.size() == 80, "Complete catalog sizes")
	var counts = {"P": 0, "C": 0}
	for id in Relics.DATA:
		var definition = Relics.DATA[id]
		counts[definition.type] += 1
		expect(not definition.effect.is_empty() and not definition.story.is_empty() and (definition.params.has("limit") or not Relics.is_active(id)),
			"Relic has effect parameters and player text: " + id)
	expect(counts == {"P": 62, "C": 18}, "Relic categories")
	for id in Gear.SETS:
		for slot in Gear.SLOTS:
			var item = Gear.DATA[id + "_" + slot]
			expect(item.slot == slot and item.set_id == id and not item.story.is_empty(), "Complete suite entry " + id)
	for i in Gear.QUALITIES.size():
		var instance = {"definition_id": "trail_blade", "quality": Gear.QUALITIES[i]}
		expect(Gear.price(instance) == [12, 24, 36, 60, 96][i], "Gear price reflects quality " + instance.quality)

func check_equipment() -> void:
	var run = fixture()
	var duplicate = fixture()
	expect(run.data.gear_instances == duplicate.data.gear_instances, "Stock quality and instances are seed-stable")
	var shop = open_shop(run)
	var hero: Dictionary = run.actor("hero")
	hero.position = shop
	run.actor("lorne").position = shop
	run.join_companion("lorne")
	var stocked: Array = run.gear_owned("shop", shop)
	expect(stocked.size() == 2 and Gear.DATA[run.data.gear_instances[stocked[0]].definition_id].slot != Gear.DATA[run.data.gear_instances[stocked[1]].definition_id].slot,
		"Every shop starts with distinct equipment slots")
	expect(run.shop_at(shop).relic_stock.size() == 2, "Relic stock is independently generated")
	var spare = add_gear(run, "hero", "trail_blade", "rare")
	var primary: String = hero.equipment.weapon
	run.data.lamp_coins = 1000
	var revision = int(run.data.item_revision)
	var transfer = run.gear_transfer.bind("hero", "lorne", spare)
	var result: Dictionary = run.commit_item_operation("test-transfer", revision, transfer)
	expect(result.ok and run.commit_item_operation("test-transfer", revision, transfer) == result
		and not run.commit_item_operation("stale", revision, transfer).ok, "Repeated or stale transfer confirmations are harmless")
	expect(spare in run.gear_owned("actor", "lorne") and not run.gear_transfer("hero", "lorne", primary).ok,
		"An unmounted copy can be transferred while the worn copy remains equipped")
	var sale: Dictionary = run.gear_trade("lorne", spare, false)
	expect(sale.ok and spare in run.gear_owned("shop", shop), "Sale moves the original instance into stock")
	var deck_before_purchase: Array = run.card_deck()
	var purchased_card: String = "gear:" + spare
	expect(run.gear_trade("hero", spare, true).ok and spare in run.gear_owned("actor", "hero")
		and run.data.gear_instances[spare].quality == "rare" and run.card_deck() == deck_before_purchase + [purchased_card],
		"Buying back appends the exact instance without duplicating it in the default deck")
	expect(run.equip("hero", spare).ok and run.stat("hero", "attack") == hero.attack + 5, "Weapon quality is reflected in stats")
	equip_set(run, "hero", "frontier_guard", 2)
	expect(run.set_count("hero", "frontier_guard") == 2 and run.set_count("lorne", "frontier_guard") == 0,
		"Only slots actually worn by one character are counted")
	expect(run.save_game().ok and duplicate.load_game(run.save_path).ok, "Gear save loads successfully")
	var saved_copy: Dictionary = duplicate.data.gear_instances.get(spare, {})
	expect(saved_copy.get("quality") == "rare" and saved_copy.get("definition_id") == "trail_blade"
		and duplicate.card_deck() == deck_before_purchase + [purchased_card]
		and saved_copy.get("owner") == {"kind": "actor", "id": "hero"} and duplicate.data.gear_instances.size() == run.data.gear_instances.size(),
		"Saving and loading preserves gear identity")

func check_shop_refresh() -> void:
	var run = fixture()
	var first := open_shop(run)
	var purchased: String = run.gear_owned("shop", first)[0]
	run.data.lamp_coins = 1000
	expect(run.gear_trade("hero", purchased, true).ok, "Buy gear before refreshing")
	var wallet: int = run.data.lamp_coins
	var old_gear: Array = run.gear_owned("shop", first)
	var old_relics: Dictionary = run.shop_at(first).relic_stock.duplicate()
	run.shop_at(first).stock.trail_food = 0
	var revision: int = run.data.item_revision
	var refresh: Callable = run.refresh_shop.bind("hero")
	expect(run.shop_refresh_cost(first) == 1 and run.commit_item_operation("first-refresh", revision, refresh).ok,
		"The first refresh costs one lamp coin")
	expect(run.commit_item_operation("first-refresh", revision, refresh).ok and run.data.lamp_coins == wallet - 1
		and run.shop_refresh_cost(first) == 2, "A duplicate confirmation cannot refresh or charge twice")
	expect(run.shop_at(first).stock.trail_food > 0 and run.gear_owned("shop", first).size() == 2
		and old_gear.all(func(uid): return not run.data.gear_instances.has(uid))
		and old_relics.keys().all(func(id): return not run.shop_at(first).relic_stock.has(id)),
		"Refresh replenishes supplies and replaces shop-owned equipment and relics")
	expect(purchased in run.gear_owned("actor", "hero"), "Refresh preserves purchases")
	expect(run.refresh_shop("hero").ok and run.data.lamp_coins == wallet - 3 and run.shop_refresh_cost(first) == 3,
		"The second refresh costs two lamp coins")
	run.data.lamp_coins = 2
	var before: Dictionary = run.data.duplicate(true)
	expect(not run.refresh_shop("hero").ok and run.data == before, "A failed refresh leaves currency, goods and cost intact")
	var saved: bool = run.save_game().ok and run.load_game().ok
	var stock: Dictionary = run.shop_at(first).relic_stock
	var previous_stock: Dictionary = before.battle_shop.relic_stock
	expect(saved and run.shop_refresh_cost(first) == 3 and ("gear:" + purchased) in run.card_deck()
		and stock.size() == previous_stock.size()
		and stock.keys().all(func(id): return int(stock[id]) == int(previous_stock.get(id, 0))),
		"Save and load preserve the refreshed stock and price")
	expect(run.gear_trade("hero", purchased, false).ok and ("gear:" + purchased) not in run.card_deck(),
		"Selling purchased equipment removes its card")

func check_bulk_trade() -> void:
	var run = fixture()
	var cell := open_shop(run)
	run.actor("hero").position = cell
	run.grant_relic("survey_bonus_stamp", "hero", cell)
	run.grant_relic("modest_trade_coupon", "hero", cell)
	for visited in run.data.tiles.keys().slice(0, 61):
		run.data.visited[visited] = true
	run.shop_at(cell).relic_stock.lamp_badge = 2
	run.data.lamp_coins = 199
	var quote: Dictionary = run.shop_quote(100, true, 2)
	var before: Dictionary = run.data.duplicate(true)
	expect(quote.price == 200 and quote.unit_price == 100 and quote.additional_unit_price == 100,
		"Bulk quote charges both units at the shown price")
	expect(not run.trade("hero", "lamp_badge", true, "", 2).ok and run.data == before,
		"An unaffordable bulk order never partially changes the inventory")
	run.data.lamp_coins += 1
	expect(run.trade("hero", "lamp_badge", true, "", 2).ok and run.data.lamp_coins == 0
		and run.data.relic_inventory.lamp_badge == 2 and run.shop_at(cell).relic_stock.lamp_badge == 0
		and run.data.relic_inventory.modest_trade_coupon == 1, "Bulk purchase charges the quote and preserves battle preparations")
	expect(run.trade("hero", "lamp_badge", false, "", 2).ok and run.data.lamp_coins == 80
		and not run.has_relic("lamp_badge") and run.shop_at(cell).relic_stock.lamp_badge == 2,
		"Bulk sale restores stock and deactivates the effect after selling the last copy")

func check_relics() -> void:
	var run = fixture()
	var hero: Dictionary = run.actor("hero")
	var first: Array = ["uphill_kneepad", "ranged_sight", "herbal_case", "rime_thimble", "opening_flint", "tender_gauze"]
	for id in first:
		run.grant_relic(id, "hero", hero.position)
	var explored_without_telescope: Dictionary = run.data.explored.duplicate()
	run.grant_relic("lamp_badge", "hero", hero.position)
	run.grant_relic("telescope", "hero", hero.position)
	run.grant_relic("telescope", "hero", hero.position)
	var all_passives: Array = first + ["lamp_badge", "telescope"]
	all_passives.sort()
	expect(run.passive_relic_ids() == all_passives and run.data.relic_inventory.telescope == 2
		and run.data.explored.size() > explored_without_telescope.size(),
		"All owned passives activate once per relic ID, including map vision after the sixth relic")

	run.data.version = 11
	run.data.relic_attunement = first
	run.data.explored = explored_without_telescope
	run.data.relic_intros.clear()
	expect(run.save_game().ok and run.load_game().ok, "Load a save with all six legacy attunement slots filled")
	expect(run.passive_relic_ids() == all_passives and not run.data.has("relic_attunement")
		and run.data.explored.size() > explored_without_telescope.size(),
		"Older saves activate passives outside the legacy slots and reveal map vision immediately")
	expect(run.save_game().ok and run.load_game().ok and run.passive_relic_ids() == all_passives,
		"All passives remain active when saving and loading without legacy slots")

	hero = run.actor("hero")
	var position: String = hero.position
	run.data.tiles[position].enemies = ["hunter_elite"]
	var battle := Chess.new()
	var encounter = {"position": position, "origin": position, "ambush": false, "npc": "", "reward_tier": "elite"}
	expect(battle.begin(run, encounter, run.card_deck()).ok, "Start a battle with more than six passive relics")
	var commander: Dictionary = Chess.commander_definition(run)
	expect(battle.relic_ids == all_passives
		and battle.commanders[Chess.PLAYER].armor == int(commander.armor) + roundi(float(commander.hp) * 0.12),
		"The seventh relic applies opening armor alongside the other owned passives")
	battle.commanders[Chess.ENEMY].hp = 0
	battle._check_outcome()
	var shop = open_shop(run)
	hero.position = shop
	expect(run.trade("hero", "telescope", false).ok and run.has_relic("telescope") and run.trade("hero", "telescope", false).ok
		and not run.has_relic("telescope") and run.data.relic_seen.has("telescope"),
		"Selling the last copy stops the effect and preserves discovery")
	run.grant_relic("stillwater_stone", "hero", shop)
	hero.mp = 0
	expect("stillwater_stone" in run.preparation_options() and not run.has_relic("stillwater_stone")
		and run.data.relic_inventory.stillwater_stone == 1 and hero.mp == 0,
		"Consumable is available for the next battle without changing map resources")
	var successes = 0
	for seed in 10000:
		run.data.seed = seed
		successes += int(not run.relic_offer("battle:test:", ["life_seed", "telescope"], 0.30).is_empty())
	expect(successes >= 2700 and successes <= 3300, "Ten thousand seeds keep ordinary drop rate near 30%%")
	run.data.relic_seen.clear()
	run.data.relic_seen["life_seed"] = true
	expect(run.relic_offer("battle:test:", ["life_seed", "telescope"], 1.0) == "telescope", "Prefer a new relic")
	run.data.relic_seen["telescope"] = true
	expect(not run.relic_offer("battle:test:", ["life_seed", "telescope"], 1.0).is_empty(), "An exhausted pool yields a duplicate")

func check_migration() -> void:
	var run = fixture()
	var legacy: Dictionary = run.data.duplicate(true)
	legacy.version = 3
	legacy.relics = {"telescope": true, "life_seed": true, "rain_bell": true}
	legacy.relic_checks = {"battle:0,0:": ""}
	legacy.erase("gear_instances")
	legacy.erase("relic_seen")
	legacy.erase("relic_claims")
	legacy.erase("relic_inventory")
	legacy.erase("relic_attunement")
	legacy.erase("relic_effect_flags")
	var hero = legacy.actors.hero
	hero.hp = 21
	hero.hp_max = 114
	hero.inventory.merge({"trail_blade": 2, "padded_coat": 1, "lamp_charm": 1})
	hero.equipment = {"weapon": "trail_blade", "armor": "padded_coat", "accessory": "lamp_charm"}
	for node in legacy.nodes.values():
		node.erase("gear_uid")
		if node.kind == "cache":
			node.item = "ether"
	run.save_game()
	legacy.rng_state = run.data.rng_state
	var file = FileAccess.open(run.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	var loaded = Run.new()
	expect(loaded.load_game(run.save_path).ok, "Load version 3 with legacy inventory and relics")
	if loaded.data.is_empty():
		return
	var a = loaded.actor("hero")
	expect(loaded.data.version == Run.SAVE_VERSION and loaded.gear_owned("actor", "hero").size() == 5
		and loaded.equipped_definition("hero", "weapon") == "trail_blade" and not a.inventory.has("trail_blade"),
		"Migration does not create an extra copy for the worn weapon")
	expect(a.hp == 21 and a.hp_max == 114 and loaded.has_relic("life_seed")
		and loaded.has_relic("telescope") and not loaded.data.relic_inventory.has("rain_bell"),
		"Migration preserves resources, passive relic effects and consumed relic history")
	expect(loaded.data.relic_claims["battle:0,0:"].delivered and not loaded.data.relic_claims["battle:0,0:"].success,
		"Previously failed sources are not redrawn")

func check_removed_enhancements_migration() -> void:
	var run = fixture()
	run.save_path = "user://test-legacy-enhancements.json"
	var blade: String = run.actor("hero").equipment.weapon
	var deck: Array = run.card_deck() + ["gear:" + blade]
	run.actor("lorne").position = run.actor("hero").position
	expect(run.join_companion("lorne").ok and run.save_card_deck(deck).ok, "Set up a recruited companion and saved gear card")
	run.data.version = 15
	run.data.lamp_coins = 28
	run.actor("lorne").breakthrough = 3
	run.data.gear_instances[blade].enhance_level = 5
	run.data.gear_instances[blade].upgrade_paid = 220
	run.data.relic_seen.merge({"workshop_gauge": true, "life_seed": true})
	run.data.relic_inventory.workshop_gauge = 1
	run.data.relic_effect_flags.merge({"chess_workshop_credit": true, "life_seed_applied": true})
	run.data.battle_offers["legacy:battle"] = "workshop_gauge"
	run.data.relic_claims["legacy:loot"] = {"relic_id": "workshop_gauge", "success": true, "delivered": true}
	expect(run.save_game().ok, "Write the older record")
	var loaded := Run.new()
	loaded.save_path = run.save_path
	expect(loaded.load_game().ok, "Version 15 with enhancements can still load")
	if loaded.data.is_empty():
		return
	var gear: Dictionary = loaded.data.gear_instances[blade]
	expect(loaded.data.version == Run.SAVE_VERSION and loaded.actor("lorne").joined and loaded.card_deck() == deck
		and loaded.actor("hero").equipment.weapon == blade and loaded.data.lamp_coins == 28,
		"Migration preserves recruitment, equipment ownership, deck IDs, and coins")
	expect(not gear.has("enhance_level") and not gear.has("upgrade_paid") and not loaded.actor("lorne").has("breakthrough")
		and Gear.card(gear).attack == 2 and Gear.price(gear) == 12, "Obsolete levels and enhancements no longer affect cards or prices")
	expect(not loaded.data.relic_inventory.has("workshop_gauge") and loaded.data.battle_offers["legacy:battle"] == ""
		and not loaded.data.relic_claims["legacy:loot"].success and loaded.data.relic_effect_flags.is_empty()
		and loaded.has_relic("life_seed") and loaded.data.relic_inventory.life_seed == 1,
		"Retired relic references are cleared and a previously activated seed transfers to passive ownership")
	expect(loaded.save_game().ok and loaded.load_game().ok and loaded.data.relic_inventory.life_seed == 1,
		"Saving the migrated state keeps one passive seed")

func check_battle() -> void:
	var run = fixture()
	var position: String = run.actor("hero").position
	run.data.tiles[position].terrain = "forest"
	run.data.tiles[position].enemies = ["hunter_elite"]
	var battle := Chess.new()
	var encounter = {"position": position, "origin": position, "ambush": false, "npc": "", "reward_tier": "elite"}
	expect(battle.begin(run, encounter, run.card_deck()).ok, "Start an elite chess encounter")
	var offer: String = battle.pending.relic_offer
	expect(not offer.is_empty() and not run.data.relic_inventory.has(offer), "Elite reward is frozen before combat without being granted")
	battle.commanders[Chess.ENEMY].hp = 0
	battle._check_outcome()
	battle._check_outcome()
	expect(run.data.relic_inventory.get(offer) == 1 and run.data.relic_claims[battle.pending.battle_uid].delivered
		and run.data.tiles[position].terrain == "forest", "Victory commits one drop and never rewrites terrain")

func find_button(parent: Node, prefix: String) -> Button:
	for button in parent.find_children("*", "Button", true, false):
		if button.text.begins_with(prefix):
			return button
	return null

func check_ui() -> void:
	var game = Main.instantiate()
	root.add_child(game)
	await process_frame
	game.run.save_path = "user://test-equipment-ui.json"
	game._start_new(false)
	game.run.data.lamp_coins = 100
	game._inventory_dialog("hero", 1)
	await process_frame
	var tabs := game.modal_layer.find_child("InventoryTabs", true, false) as TabContainer
	var grid: GridContainer = tabs.get_child(1).grid
	var item: Button
	for slot in grid.get_children():
		if slot is Button and slot.tooltip_text == "巡路短刃":
			item = slot
			break
	expect(item != null and item.icon != null and is_equal_approx(item.size.x, item.size.y),
		"Gear grid exposes the existing weapon instance in a square icon slot")
	if item != null:
		item.pressed.emit()
		await process_frame
		expect(find_button(game.modal_layer, "强化") == null and find_button(game.modal_layer, "阅读装备故事") != null
			and game.run.data.lamp_coins == 100, "Gear detail displays its story without an enhancement action")
	var position: String = game.run.actor("hero").position
	game.run.grant_relic("tender_gauze", "hero", position)
	game._inventory_dialog("hero", 2, "tender_gauze")
	await process_frame
	tabs = game.modal_layer.find_child("InventoryTabs", true, false) as TabContainer
	var details: VBoxContainer = tabs.get_child(2).details
	expect(details.find_children("*", "Label", true, false).any(func(label): return label.text == "持续 · 持有即生效")
		and not details.find_children("*", "Label", true, false).any(func(label): return "共鸣" in label.text)
		and find_button(details, "共鸣") == null and find_button(details, "解除共鸣") == null
		and find_button(details, "阅读遗器故事") != null,
		"Passive relic details show automatic activation and retain the story button without attunement controls")
	game.queue_free()
	await create_timer(0.3).timeout

func execute() -> void:
	check_catalogs()
	check_equipment()
	check_shop_refresh()
	check_bulk_trade()
	check_relics()
	check_migration()
	check_removed_enhancements_migration()
	check_battle()
	await check_ui()
	print("EQUIPMENT SYSTEM: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

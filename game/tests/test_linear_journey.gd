extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Run = preload("res://scripts/domain/expedition.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Chess = preload("res://scripts/domain/chess_battle.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")

var checks := 0
var failures := 0
var save_path := "user://linear-journey-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("execute")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func seed_for(kind: String, stake: int, step: int = 0, event_roll: int = -1, shop_at: int = -1) -> int:
	for seed_value in range(1, 2000):
		if shop_at >= 0 and not Journey.shop_offered(str(seed_value), shop_at):
			continue
		var roller := Journey._roller(str(seed_value), "result:%d:%d" % [step, stake])
		if Journey._draw(stake, roller) == kind and (event_roll < 0 or roller.randi_range(0, 3) == event_roll):
			return seed_value
	assert(false, "No seed matches the requested test encounter.")
	return 0

func new_run(seed_value: int, journey: bool = true) -> RefCounted:
	var run := Run.new()
	run.save_path = save_path
	run.new_run(seed_value, "wayfarer", journey)
	return run

func check_pools() -> void:
	var seen := {}
	for stake in Journey.POOLS.size():
		var counts := {}
		var roller := Journey._roller("20261126", "distribution:%d" % stake)
		for i in 10000:
			var kind := Journey._draw(stake, roller)
			counts[kind] = int(counts.get(kind, 0)) + 1
		for kind in Journey.POOLS[stake]:
			expect(absi(counts.get(kind, 0) - Journey.POOLS[stake][kind] * 100) < 180, "Stake weights match the PRD.")
			seen[kind] = true
	expect(seen.size() == 5 and not seen.has("shop") and not seen.has("boss"),
		"The five risk encounters share the random pools. Shops are offered independently.")
	for step in Journey.STOPS - 1:
		var merchant_offers := 0
		for sample in 2000:
			merchant_offers += int(Journey.shop_offered(str(sample), step))
		expect(absi(merchant_offers - 600) < 75, "The merchant appears at roughly 30 percent of offers at stop %d." % step)
	expect(not Journey.shop_offered("42", Journey.STOPS - 1), "The finale remains a boss fight.")

	for id in Journey.ENCOUNTERS:
		var passage: Array = Journey.ENCOUNTERS[id]
		expect(passage[2].length() <= 28 and passage[3].all(func(label): return label.length() <= 12),
			id + " keeps the story to a single sentence and uses short actions.")

func check_checkpoints() -> void:
	var seed_value := seed_for("chest", 2)
	var run := new_run(seed_value)
	var initial: int = int(run.data.lamp_coins)
	var unwritable: String = run.save_path + "/missing"
	run.save_path = unwritable
	expect(not Journey.choose(run, 0, 2).ok and Journey.current(run.data).is_empty() and run.data.lamp_coins == initial,
		"Failed save rolls back the choice and its rewards.")
	run.save_path = save_path
	expect(Journey.choose(run, 0, 2).ok, "A valid choice reveals and saves a chest.")
	var entry := Journey.current(run.data)
	expect(entry.kind == "chest" and entry.settled and entry.coins_change >= 11 and entry.coins_change <= 18,
		"High stakes scale the chest reward.")
	var reload := Run.new()
	expect(reload.load_game(save_path).ok, "The resolved journey file is readable.")
	var restored := Journey.current(reload.data)
	expect(restored.get("kind") == entry.kind and restored.get("text") == entry.text and restored.get("settled", false)
		and int(restored.get("coins_change", 0)) == entry.coins_change and reload.data.lamp_coins == run.data.lamp_coins,
		"Reopening a resolved checkpoint preserves the result and resources.")
	expect(not Journey.choose(run, 0, 0).ok and Journey.advance(run, 0).ok and not Journey.advance(run, 0).ok
		and not Journey.choose(run, 0, 2).ok, "Settled choices and previously used step tokens cannot be repeated.")
	var rest := new_run(seed_for("rest", 0))
	rest.actor("hero").hp = 1
	var base := roundi(rest.actor("hero").hp_max * 0.25)
	expect(Journey.choose(rest, 0, 0).ok and Journey.current(rest.data).hp_change == roundi(base * 0.6), "Rest heals at the selected stake scale.")

func check_shop_and_companion() -> void:
	var seed_value := seed_for("chest", 2, 0, -1, 0)
	var run := new_run(seed_value)
	var passage := Journey.encounter(run.data)
	expect(passage.choices.size() == 4 and passage.choices[Journey.SHOP_CHOICE] == {"label": "商店", "kind": "shop"},
		"A visible shop is offered alongside the three risk choices.")
	expect(run.save_game().ok and run.load_game().ok and Journey.encounter(run.data).choices == passage.choices,
		"Saving and reopening an unchosen stop keeps the same offers.")
	var bypass := new_run(seed_value)
	expect(Journey.choose(bypass, 0, 2).ok and Journey.current(bypass.data).kind == "chest"
		and not bypass.data.has("battle_shop"), "Choosing a risk option can bypass an offered shop.")
	run.save_path = save_path + "/missing"
	expect(not Journey.choose(run, 0, Journey.SHOP_CHOICE).ok and Journey.current(run.data).is_empty()
		and not run.data.has("battle_shop"), "A failed shop checkpoint restores the unentered stop.")
	run.save_path = save_path
	expect(Journey.choose(run, 0, Journey.SHOP_CHOICE).ok and Journey.shop_active(run.data) and not Journey.advance(run, 0).ok,
		"Taking the optional shop opens it once and blocks advancing until checkout.")
	var reload := Run.new()
	reload.save_path = save_path
	expect(reload.load_game().ok, "The open shop checkpoint is readable.")
	var before: Dictionary = run.data.battle_shop
	var after: Dictionary = reload.data.battle_shop
	expect(after.cell == before.cell, "The shop location survives reloading.")
	for category in ["stock", "relic_stock"]:
		expect(after[category].size() == before[category].size()
			and before[category].keys().all(func(id): return int(after[category].get(id, -1)) == before[category][id]),
			"Shop inventory survives reloading: " + category)
	var offers: Array = reload.recruit_shop_offers(reload.actor("hero").position)
	expect(not offers.is_empty() and offers == run.recruit_shop_offers(run.actor("hero").position),
		"The revealed companion offers survive reloading.")
	var recruit: String = offers[0]
	var price: int = reload.recruit_shop_price(reload.actor("hero").position)
	expect(reload.recruit_companion(recruit).ok and recruit in reload.card_deck(), "Existing recruitment adds the card to the deck.")
	reload.data.erase("pending_story_rewards")
	expect(Journey.close_shop(reload).ok and Journey.current(reload.data).coins_change == -price and not reload.data.has("battle_shop"),
		"The shop settlement reports spending and clears temporary stock.")
	expect(reload.load_game().ok and reload.actor(recruit).joined and not Journey.close_shop(reload).ok,
		"Shop purchases and closure cannot be repeated after reloading.")
	run = new_run(seed_for("event", 0, 0, 0))
	expect(Journey.choose(run, 0, 0).ok and run.joined_ids().size() == 2 and run.joined_ids()[1] in run.card_deck(),
		"A roadside companion event joins the party through the existing system.")

func check_migration_and_failure() -> void:
	var old := new_run(42, false)
	old.data.version = 13
	DirAccess.remove_absolute(save_path + ".legacy-map.bak")
	old.data.lamp_coins = 17
	old.data.chapter = 3
	old.actor("hero").hp = 22
	old.data.pending_battle = {"position": old.data.start, "origin": old.data.start, "npc": "", "ambush": false}
	var deck: Array = old.card_deck()
	expect(old.save_game().ok, "The old map save is written.")
	var migrated := Run.new()
	migrated.save_path = save_path
	expect(migrated.load_game().ok and migrated.migrate_to_journey().ok and migrated.load_game().ok,
		"The old save migrates and remains readable.")
	var original: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path + ".legacy-map.bak"))
	expect(original is Dictionary and original.get("version") == 13 and not original.has("journey"),
		"Migration keeps a separate copy of the original map save.")
	expect(migrated.data.journey.step == 0 and Journey.current(migrated.data).is_empty() and migrated.data.pending_battle.is_empty()
		and migrated.data.lamp_coins == 17 and migrated.actor("hero").hp == 22 and migrated.card_deck() == deck,
		"Migration starts the new route while keeping the party's earned resources and cards.")
	var fatal := new_run(seed_for("event", 0, 0, 1))
	fatal.actor("hero").hp = 1
	expect(Journey.choose(fatal, 0, 0).ok and fatal.data.status == "failed" and fatal.actor("hero").hp == 0
		and not Journey.advance(fatal, 0).ok and fatal.load_game().ok, "A fatal journey event persists as a finished run.")
	var abandoned := new_run(seed_for("chest", 2, 0, -1, 0))
	expect(Journey.choose(abandoned, 0, Journey.SHOP_CHOICE).ok, "The fixture opens a shop.")
	Journey.current(abandoned.data).choice = 0
	expect(abandoned.save_game().ok and abandoned.load_game().ok and Journey.shop_active(abandoned.data),
		"Previously saved random shops remain open with their original inventory.")
	expect(Journey.abandon(abandoned).ok and abandoned.load_game().ok
		and abandoned.data.status == "failed" and not abandoned.data.has("battle_shop"), "Abandoning an open shop creates a readable final save.")

func check_battle_exit() -> void:
	var run := new_run(seed_for("battle", 1))
	expect(Journey.choose(run, 0, 1).ok, "The fixture reveals a standard battle.")
	var model := Chess.new()
	expect(model.begin(run, run.data.pending_battle, run.card_deck()).ok and model.retreat(),
		"A player can retreat from an intermediate battle.")
	var result := Journey.current(run.data)
	expect(result.settled and result.hp_change < 0 and not run.data.has("pending_victory")
		and run.load_game().ok and Journey.advance(run, 0).ok, "Retreat leaves a wound and advances the same route.")
	run = new_run(seed_for("elite", 2))
	expect(Journey.choose(run, 0, 2).ok, "The fixture reveals an elite battle.")
	model = Chess.new()
	if not model.begin(run, run.data.pending_battle, run.card_deck()).ok:
		expect(false, "The elite battle starts.")
		return
	model.commanders[Chess.PLAYER].hp = 0
	expect(model._check_outcome() and run.data.status == "failed" and run.actor("hero").hp == 0
		and run.load_game().ok and Journey.current(run.data).settled, "A card battle defeat ends and saves the journey.")

func press_named(host: Node, button_name: String) -> bool:
	var button := host.find_child(button_name, true, false) as Button
	if button == null or button.disabled or not button.is_visible_in_tree():
		expect(false, "Visible, enabled button: " + button_name)
		return false
	button.pressed.emit()
	return true

func press_text(host: Node, prefix: String) -> bool:
	for child in host.find_children("*", "Button", true, false):
		if child.text.begins_with(prefix) and child.is_visible_in_tree() and not child.disabled:
			child.pressed.emit()
			return true
	expect(false, "Visible, enabled button: " + prefix)
	return false

func check_card_reward_pool() -> void:
	var run := new_run(41)
	var full: Array = ["highdrake", "oathguard", "lorne"]
	for id in Cards.collectible_spells():
		run.data.card_copies[id] = Cards.limit(id)
		for copy in Cards.limit(id):
			full.append(id)
	expect(run.save_card_deck(full).ok and run.victory_card_offers("full").is_empty(),
		"A full deck has no card reward candidates.")
	full.erase("brace")
	full.erase("ward")
	run.data.card_copies.brace = 1
	run.data.card_copies.ward = 1
	expect(run.save_card_deck(full).ok, "The reward fixture leaves two eligible cards.")
	var offers: Array = run.victory_card_offers("two-eligible")
	expect(offers.size() == 2 and "brace" in offers and "ward" in offers,
		"Only eligible cards are offered when fewer than three remain.")

func check_victory_card_choice(game: Node, claim_card: bool, finale: bool) -> void:
	var run: RefCounted = game.run
	var before: Array = run.card_deck()
	var offers: Array = run.data.pending_victory.card_offers.duplicate()
	var coins: int = run.data.lamp_coins
	var relics: Dictionary = run.data.relic_inventory.duplicate()
	var addable := offers.all(func(id):
		return offers.count(id) == 1 and Cards.is_victory_card(id, run.data) and before.count(id) < Cards.limit(id))
	expect(offers.size() == 3 and addable, "Victory draws three distinct, addable spell or defense cards.")
	expect(game.modal_layer.find_child("VictoryLoot", true, false) != null,
		"The card choice is shown alongside existing loot.")
	game._continue_run()
	expect(run.data.pending_victory.card_offers == offers and run.card_deck() == before,
		"Reload restores the same unclaimed offer and deck.")
	expect(not run.resolve_victory_card("highdrake").ok, "A card outside the offer cannot be claimed.")
	var confirm := game.modal_layer.find_child("ClaimVictoryCard", true, false) as Button
	expect(confirm != null and confirm.disabled, "Adding a card requires a selection.")
	if claim_card:
		press_named(game.modal_layer, "VictoryCard_" + offers[0])
		press_named(game.modal_layer, "VictoryCard_" + offers[1])
		var first := game.modal_layer.find_child("VictoryCard_" + offers[0], true, false) as Button
		expect(first != null and not first.button_pressed, "Selecting a different card clears the first selection.")
		var writable: String = run.save_path
		run.save_path = writable + "/missing"
		press_named(game.modal_layer, "ClaimVictoryCard")
		expect(run.card_deck() == before and run.victory_card_pending()
			and game.modal_layer.find_child("VictoryCardError", true, false).visible,
			"Failed saves retain the offer and roll back the added card.")
		run.save_path = writable
		press_named(game.modal_layer, "ClaimVictoryCard")
		before.append(offers[1])
	else:
		press_named(game.modal_layer, "SkipVictoryCard")
	var same_relics: bool = run.data.relic_inventory.size() == relics.size() and relics.keys().all(
		func(id): return int(run.data.relic_inventory.get(id, -1)) == int(relics[id]))
	expect(run.card_deck() == before and not run.resolve_victory_card(offers[0]).ok
		and int(run.data.lamp_coins) == coins and same_relics,
		"Only the chosen card is added, once, and the loot is retained.")
	game._continue_run()
	expect(run.card_deck() == before and game.modal_layer.find_child("VictoryCardResult", true, false) != null,
		"Reload preserves the resolved receipt without offering the cards again.")
	expect(press_text(game.modal_layer, "查看结局" if finale else "返回旅途"),
		"After resolving cards the receipt continues to the correct destination.")

func check_playable_route(game: Node) -> void:
	game._start_new()
	var run: RefCounted = game.run
	var battle_count := 0
	var boss_count := 0
	for i in Journey.STOPS:
		var screen: Node = game.ui.get_node_or_null("JourneyScreen")
		expect(screen != null, "The journey is the default expedition screen.")
		if screen == null:
			return
		expect(screen.find_children("JourneyChoice*", "Button", true, false).size() == (1 if i == Journey.STOPS - 1 else 3),
			"The route keeps its usual risk buttons.")
		var merchant := screen.find_child("JourneyShopChoice", true, false) as Button
		expect((merchant != null) == Journey.shop_offered(run.data.journey.seed, i), "The shop button matches this stop's roll.")
		if i == 1:
			expect(merchant != null and merchant.text == "商店", "The optional shop button has no risk label.")
			if not press_named(screen, "JourneyShopChoice"):
				return
			expect(game.modal_layer.find_child("ShopView", true, false) != null, "The visible shop opens in one click.")
		else:
			if not press_named(screen, "JourneyChoice0" if i == Journey.STOPS - 1 else "JourneyChoice2"):
				return
		var entry := Journey.current(run.data)
		var kind: String = entry.kind
		expect(not Journey.choose(run, i, 1).ok, "Another route option is locked after reveal.")
		if kind in Journey.BATTLES:
			var pending: Dictionary = run.data.pending_battle.duplicate(true)
			var enemies := Journey.battle_enemies(run.data, pending)
			game._continue_run()
			expect(int(run.data.pending_battle.get("journey_step", -1)) == int(pending.journey_step)
				and Journey.battle_enemies(run.data, run.data.pending_battle) == enemies,
				"Reload keeps the revealed encounter and opponents.")
			if not press_named(game.ui, "JourneyEnter"):
				return
			if kind == "boss":
				boss_count += 1
			else:
				battle_count += 1
			if not press_text(game.modal_layer, "开始战斗") or game.combat == null:
				return
			expect(game.combat.final_battle == (kind == "boss") and game.ui.has_node("ChessBattle"),
				"The selected node enters the real card battle.")
			if kind == "boss":
				expect(not game.combat.can_retreat(), "The final battle is terminal.")
				expect(game.combat.commanders[Chess.ENEMY].name == "捕鲸机", "The final opponent is the jammed winch.")
			game.combat.commanders[Chess.ENEMY].hp = 0
			game.combat._check_outcome()
			game._finish_battle()
			if kind == "boss":
				expect(settlement_ends_at_surface(run), "Breaking the winch settles the final encounter directly.")
			expect(run.data.has("pending_victory") and not run.data.has("battle_shop"), "Battles show loot without opening an unrelated merchant.")
			check_victory_card_choice(game, battle_count == 1 or kind == "boss", kind == "boss")
		elif kind == "shop":
			game._continue_run()
			if not press_named(game.ui, "JourneyEnter") or not press_text(game.modal_layer, "离开商店"):
				return
		var settled := Journey.current(run.data)
		expect(settled.get("settled", false), "The revealed node records its settlement.")
		if i < Journey.STOPS - 1 and not press_named(game.ui, "JourneyAdvance"):
			return
	expect(battle_count > 0 and boss_count == 1 and run.data.status == "won" and run.data.journey.history.size() == Journey.STOPS,
		"All seven stops can complete through the game's normal entry points.")

func settlement_ends_at_surface(run: RefCounted) -> bool:
	return run.data.status == "won" and Journey.current(run.data).text.begins_with("绞盘停了")

func execute() -> void:
	check_pools()
	check_checkpoints()
	check_shop_and_companion()
	check_migration_and_failure()
	check_battle_exit()
	check_card_reward_pool()
	var game := Main.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.sound.set_volume(0.0, false)
	game.run.save_path = save_path
	game.chosen_seed = str(seed_for("elite", 2, 0, -1, 1))
	check_playable_route(game)
	game.queue_free()
	await process_frame
	await process_frame
	for suffix in ["", ".bak", ".legacy-map.bak", ".tmp"]:
		DirAccess.remove_absolute(save_path + suffix)
	print("Linear journey checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)

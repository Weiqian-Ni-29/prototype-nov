extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Run = preload("res://scripts/domain/expedition.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Trail = preload("res://scripts/presentation/atlas_trail.gd")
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

func seed_for(kind: String, stake: int, step: int = 0, event_roll: int = -1) -> int:
	for seed_value in range(1, 2000):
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
	expect(seen.size() == 6 and not seen.has("boss"), "All six intermediate encounters are possible, with no early boss.")

	for id in Journey.ENCOUNTERS:
		var passage: Array = Journey.ENCOUNTERS[id]
		expect(passage[2].length() <= 90 and passage[3].all(func(label): return label.length() <= 12),
			id + " keeps the story to a single sentence and uses short actions.")

const LEGACY := ["valley", "market", "gate", "girl_lamp", "ridge", "reedbed", "hospital", "girl_berth",
	"camp", "foundry", "council", "girl_reply", "war_camp", "clock_core"]
const LONG_ROUTE := ["valley", "market", "sluice", "gate", "tide_chain", "girl_lamp",
	"ridge", "reedbed", "suspension", "hospital", "spring", "girl_berth",
	"camp", "foundry", "hoist", "council", "smelter_row", "girl_reply",
	"air_post", "proof_press", "war_camp", "clock_core"]

func check_maps() -> void:
	var seed_value := seed_for("chest", 2)
	var run := new_run(seed_value)
	for map_id in Journey.MAPS.keys() + [Journey.DEFAULT_MAP]:
		run.new_run(seed_value, "wayfarer", true, map_id)
		var planned: Array = run.data.journey.route.duplicate()
		run.new_run(seed_value, "wayfarer", true, map_id)
		expect(planned.size() == 30 and planned[4] == "gate" and planned[12] == "hospital"
			and planned[20] == "council" and planned[28] == Journey.FINAL, "All four bosses follow the new approaches")
		for pair_of_stops in Journey.EXTRA + Journey.OUTPOSTS:
			for station in pair_of_stops:
				expect(planned.count(station) == 1 and Journey.ENCOUNTERS[station][3].size() == 3,
					"Each new stop has a unique encounter and three choices: " + station)
				var corrupt: Dictionary = run.data.duplicate(true)
				corrupt.journey.route[planned.find(station)] = "clock_core"
				expect(not Journey.valid(corrupt), "New stations cannot be forged or skipped")
		expect(run.data.journey.route == planned, "Suggested stops are reproducible on " + map_id)
		var pair := Journey.roads(run.data.journey, 0)
		var other: String = pair[0] if pair[0] != planned[1] else pair[1]
		expect(not Journey.advance(run, 0, other).ok, "A fork cannot skip the encounter or its rewards.")
		expect(Journey.choose(run, 0, 2).ok and not Journey.advance(run, 0).ok
			and not Journey.advance(run, 0, "gate").ok, "A fork requires an explicit reachable stop.")
		run.save_path = save_path + "/missing"
		expect(not Journey.advance(run, 0, other).ok and run.data.journey.step == 0
			and run.data.journey.route == planned, "A failed write rolls back both the path and position.")
		run.save_path = save_path
		expect(Journey.advance(run, 0, other).ok and not Journey.advance(run, 0, planned[1]).ok,
			"Only one path can be taken per fork.")
		expect(run.load_game().ok and Journey.map_id(run.data.journey) == map_id and Journey.node_id(run.data) == other
			and Journey.current(run.data).is_empty(), "Saving a route does not draw an encounter before choosing an action.")
		var bad: Dictionary = run.data.duplicate(true)
		bad.journey.route[1] = "clock_core"
		expect(not Journey.valid(bad), "A shortcut to a different chapter is rejected.")
		bad.journey = run.data.journey.duplicate(true)
		bad.journey.map_id = "unknown"
		expect(not Journey.valid(bad), "Unknown map identifiers cannot be loaded.")

	run = new_run(seed_value)
	run.data.journey.route = LEGACY.duplicate()
	run.data.journey.erase("map_id")
	run.data.journey.route[1] = "ford"
	run.data.journey.route[5] = "quarry"
	run.data.journey.route[9] = "breach"
	expect(Journey.choose(run, 0, 2).ok and run.load_game().ok and "ford" in Journey.roads(run.data.journey, 0),
		"Legacy saves keep their seeded destination, even when outside the default map.")
	expect(Journey.advance(run, 0, "ford").ok and run.load_game().ok and Journey.node_id(run.data) == "ford",
		"A legacy route can still proceed to its original stop.")

	for bias in Journey.SIGNPOSTS:
		for stake in Journey.POOLS.size():
			var roller := Journey._roller("41", bias)
			var hits := 0
			for i in 1500:
				if Journey._draw(stake, roller, bias) == bias:
					hits += 1
			var weight: int = Journey.POOLS[stake].get(bias, 0)
			expect(hits == 0 if weight == 0 else absi(hits - (weight + 50) * 10) < 90,
				"Signposts only boost eligible encounters: %s/%d" % [bias, stake])

func check_atlas_marks() -> void:
	var run := new_run(seed_for("chest", 2))
	expect(run.save_game().ok and run.load_game().ok and Journey.atlas_marks(run.data.journey, 0) == 0,
		"A save without souvenirs starts with no marks.")
	var before: Dictionary = run.data.duplicate(true)
	var rng_state: int = run.rng.state
	expect(not run.collect_atlas_mark(1, 0) and not run.collect_atlas_mark(-1, 0)
		and not run.collect_atlas_mark(0, -1) and not run.collect_atlas_mark(0, 3),
		"Only current chapter landmarks can be marked.")
	run.save_path = save_path + "/missing"
	expect(not run.collect_atlas_mark(0, 2) and run.data == before, "An unwritable mark leaves no partial record.")
	run.save_path = save_path
	expect(run.collect_atlas_mark(0, 2) and not run.collect_atlas_mark(0, 2) and run.collect_atlas_mark(0, 0),
		"A landmark can be recorded once, in any order.")
	before.journey.atlas_marks = 5
	before.transaction += 2
	expect(run.data == before and run.rng.state == rng_state, "Souvenirs do not settle a stop, alter resources or roll encounters.")
	expect(run.load_game().ok and Journey.atlas_marks(run.data.journey, 0) == 5 and Journey.atlas_marks(run.data.journey, 1) == 0,
		"Reload restores separate landmark bits.")
	expect(Journey.choose(run, 0, 2).ok and Journey.current(run.data).kind == "chest"
		and run.collect_atlas_mark(0, 1) and Journey.atlas_marks(run.data.journey, 0) == 7
		and Journey.advance(run, 0, "market").ok and run.load_game().ok and Journey.atlas_marks(run.data.journey, 0) == 7,
		"Completing a district collection preserves the seeded choice and the next stop.")
	for malformed in [-1, 1.5, "1", 8, 4096]:
		var corrupt: Dictionary = run.data.duplicate(true)
		corrupt.journey.atlas_marks = malformed
		expect(not Journey.valid(corrupt), "A mark must be a whole bit field limited to reached chapters.")
	for status in ["failed", "won", "battle"]:
		run.data.status = status
		run.data.journey.erase("atlas_marks")
		expect(not run.collect_atlas_mark(0, 1), "No marks during battle or after the ending.")
	expect(not new_run(42, false).collect_atlas_mark(0, 0), "The earlier hex map has no chapter landmarks.")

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
	expect(not Journey.choose(run, 0, 0).ok and Journey.advance(run, 0, "woods").ok and not Journey.advance(run, 0, "market").ok
		and not Journey.choose(run, 0, 2).ok, "Settled choices and previously used step tokens cannot be repeated.")
	var rest := new_run(seed_for("rest", 0))
	rest.actor("hero").hp = 1
	var base := roundi(rest.actor("hero").hp_max * 0.25)
	expect(Journey.choose(rest, 0, 0).ok and Journey.current(rest.data).hp_change == roundi(base * 0.6), "Rest heals at the selected stake scale.")

func check_shop_and_companion() -> void:
	var run := new_run(seed_for("shop", 0))
	expect(Journey.choose(run, 0, 0).ok and Journey.shop_active(run.data) and not Journey.advance(run, 0).ok,
		"A revealed shop opens independently and must be settled before advancing.")
	var reload := Run.new()
	reload.save_path = save_path
	expect(reload.load_game().ok, "The open shop checkpoint is readable.")
	var before: Dictionary = run.data.battle_shop
	var after: Dictionary = reload.data.battle_shop
	expect(after.cell == before.cell and after.stock.keys() == before.stock.keys()
		and after.stock.keys().all(func(id): return int(after.stock[id]) == before.stock[id])
		and after.relic_stock.keys() == before.relic_stock.keys(), "Shop inventory survives reloading.")
	var offers: Array = reload.recruit_shop_offers(reload.actor("hero").position)
	expect(not offers.is_empty() and offers == run.recruit_shop_offers(run.actor("hero").position),
		"The revealed companion offers survive reloading.")
	var recruit: String = offers[0]
	expect(reload.recruit_companion(recruit).ok and recruit in reload.card_deck(), "Existing recruitment adds the card to the deck.")
	reload.data.erase("pending_story_rewards")
	expect(Journey.close_shop(reload).ok and Journey.current(reload.data).coins_change == -6 and not reload.data.has("battle_shop"),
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
	var abandoned := new_run(seed_for("shop", 0))
	expect(Journey.choose(abandoned, 0, 0).ok and Journey.abandon(abandoned).ok and abandoned.load_game().ok
		and abandoned.data.status == "failed" and not abandoned.data.has("battle_shop"), "Abandoning an open shop creates a readable final save.")

func check_battle_exit() -> void:
	var run := new_run(seed_for("battle", 1))
	expect(Journey.choose(run, 0, 1).ok, "The fixture reveals a standard battle.")
	var model := Chess.new()
	expect(model.begin(run, run.data.pending_battle, run.card_deck()).ok and model.retreat(),
		"A player can retreat from an intermediate battle.")
	var result := Journey.current(run.data)
	expect(result.settled and result.hp_change < 0 and not run.data.has("pending_victory")
		and run.load_game().ok and Journey.advance(run, 0, "market").ok, "Retreat leaves a wound and advances the same route.")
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

func check_steps(trail: Trail, roads: Array, destination: Vector2) -> void:
	var taken := [trail.travel_path]
	var on_deck := true
	for tick in 1200:
		if not trail.walking:
			break
		var before := trail.walker
		trail.walk(0.04)
		var road := trail.paths[trail.travel_path]
		on_deck = on_deck and before.distance_to(trail.walker) <= Trail.WALK_SPEED * sqrt(trail.units) * 0.04 + 0.01 \
			and road.get_closest_point(trail.walker).distance_to(trail.walker) < 0.05
		if taken.back() != trail.travel_path:
			taken.append(trail.travel_path)
	expect(on_deck and taken == roads, "Each step stays on the connected decks %s" % [roads])
	expect(not trail.walking and trail.walker.distance_to(destination) < 0.1, "Arrive on foot at the exact target")

func check_walks() -> void:
	for width in [8, 6, 4]:
		for chapter in 4:
			for branch in (2 if chapter < 3 else 1):
				var trail := Trail.new()
				trail.setup(chapter, 0, branch, null, true, width)
				trail.focus_branch = branch
				var origin := trail.walker
				trail.explore(Vector2(640, 120), true)
				if chapter < 3 or width > 4:
					trail.explore(trail.stops.back(), true)
				trail.explore(trail.paths[0].sample_baked(110), false)
				expect(not trail.walking and trail.walker == origin, "Water, locked roads and unsettled exits do not start travel")
				if chapter < 3:
					var other := 1 - branch
					trail.explore(trail.paths[other].sample_baked(330 * trail.units), true)
					for tick in 16:
						trail.walk(0.04)
					var mid := trail.walker
					trail.walk_to_stop(true)
					expect(mid == trail.walker and mid.distance_to(origin) > 40, "Changing forks does not relocate the courier")
					check_steps(trail, [other, branch], trail.stops[branch + 1])
				trail.free()

				var last: int = width - 1 - (2 if chapter == 3 else 0)
				trail = Trail.new()
				trail.setup(chapter, last, branch, null, true, width)
				var chain := [branch, branch+2, 4, 5, 6, 7, 8] if chapter < 3 else [0, 1, 2, 3, 4]
				chain.resize(last)
				trail.explore(origin, false)
				var reverse := chain.duplicate()
				reverse.reverse()
				check_steps(trail, reverse, origin)
				trail.walk_to_stop(false)
				check_steps(trail, chain, trail.stops.back())
				trail.free()

func finish_walk(game: Node, step: int) -> void:
	var atlas = game.modal_layer.get_node("RouteMap")
	expect(game.stage_transition and atlas.trail.walking and game.run.data.journey.step == step,
		"Reduced motion still waits for the walk before advancing the journey")
	for tick in 200:
		if not game.stage_transition:
			break
		atlas._process(0.05)
	expect(not game.stage_transition and game.run.data.journey.step == step+1, "Only arrival advances to the next stop")

func check_playable_route(game: Node, total: int = Journey.STOPS) -> void:
	game.reduce_chess_movement = true
	game._start_new()
	var run: RefCounted = game.run
	if total != Journey.STOPS:
		run.data.journey.route = LEGACY.duplicate() if total == Journey.LEGACY_STOPS else LONG_ROUTE.duplicate()
		game._refresh()
	expect(run.data.journey.route.size() == total, "Correct route length")
	var battle_count := 0
	var boss_count := 0
	for i in total:
		var screen: Node = game.ui.get_node_or_null("JourneyScreen")
		expect(screen != null, "The journey is the default expedition screen.")
		if screen == null:
			return
		expect(screen.find_children("JourneyChoice*", "Button", true, false).size() == Journey.encounter(run.data).choices.size(),
			"Only actions and stake labels appear before reveal.")
		var id := Journey.node_id(run.data)
		if Journey.at_fork(i, run.data.journey):
			press_named(screen, "JourneyMap")
			expect(game.modal_layer.has_node("RouteMap") and game.modal_layer.find_child("MapConfirm", true, false) == null,
				"Unsettled stops have a read-only overview.")
			press_named(game.modal_layer, "MapBack")
		var choice_index := 2 if id == "clock_core" else 0 if Journey.BOSSES.has(id) or id in Journey.INTERLUDES or i == 1 else 2
		if not press_named(screen, "JourneyChoice%d" % choice_index):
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
			expect(game.combat.final_battle == (id == Journey.FINAL) and game.ui.has_node("ChessBattle"),
				"The selected node enters the real card battle.")
			if kind == "boss":
				expect(not game.combat.can_retreat(), "The final battle is terminal.")
				expect(game.combat.commanders[Chess.ENEMY].name == Journey.SPEAKERS[id][0], "Each gate has the selected story boss.")
			game.combat.commanders[Chess.ENEMY].hp = 0
			game.combat._check_outcome()
			game._finish_battle()
			if kind == "boss":
				expect(run.data.status == "exploring" and Journey.current(run.data).settled, "Boss victory keeps the route open for the next chapter or final choice.")
			expect(run.data.has("pending_victory") and not run.data.has("battle_shop"), "Battles show loot without opening an unrelated merchant.")
			check_victory_card_choice(game, battle_count == 1 or kind == "boss", false)
		elif kind == "shop":
			if not press_named(game.ui, "JourneyEnter") or not press_text(game.modal_layer, "离开商店"):
				return
		var settled := Journey.current(run.data)
		expect(settled.get("settled", false), "The revealed node records its settlement.")
		if i < total - 1 and not press_named(game.ui, "JourneyAdvance"):
			return
		if i < total - 1:
			var atlas = game.modal_layer.get_node("RouteMap")
			var trail = atlas.trail
			var road: Curve2D = trail.paths[trail.next_path()]
			expect(road.get_point_position(0) == trail.walker, "Travel starts at the current landing")
			expect(atlas.chapter_size == Journey.span(run.data.journey) - (2 if atlas.chapter == 3 else 0),
				"Chapter counter matches the active save")
			if Journey.STATIONS.has(id):
				expect(atlas._stop_title(trail.current_point) == Journey.STATIONS[id][0], "The active pin names " + id)
			if not atlas.next_chapter:
				expect(road.get_point_position(road.point_count - 1) == trail.stops[trail.next_stop()],
					"Movement ends at the next pin without a jump")
				var next_id: String = run.data.journey.route[i+1]
				if Journey.STATIONS.has(next_id):
					expect(atlas.destination == Journey.STATIONS[next_id][0], "Confirm describes the next stop " + next_id)
		if Journey.at_fork(i, run.data.journey):
			var destination: String = Journey.roads(run.data.journey, Journey.chapter_index(i, run.data.journey))[1]
			var original: Array = run.data.journey.route.duplicate()
			var transaction: int = run.data.transaction
			press_named(game.modal_layer, "MapOption_" + destination)
			press_named(game.modal_layer, "MapBack")
			expect(run.data.journey.route == original and run.data.journey.step == i and run.data.transaction == transaction,
				"Preview and cancel leave the current run untouched.")
			press_named(game.ui, "JourneyMap")
			if not press_named(game.modal_layer, "Pin_" + destination):
				return
			finish_walk(game, i)
			expect(Journey.node_id(run.data) == destination, "The selected branch becomes the next encounter.")
		elif i < total - 1:
			if not press_named(game.modal_layer, "MapConfirm"):
				return
			finish_walk(game, i)
			if Journey.crosses_chapter(i, run.data.journey):
				var next_map = game.modal_layer.get_node("RouteMap")
				expect(next_map.chapter == Journey.chapter_index(i+1, run.data.journey) and next_map.local_step == 0, "Next district opens in order.")
				press_named(game.modal_layer, "ReturnToStop")
		if i < total-1:
			expect(Journey.encounter(run.data).scene == Journey.scene_path(i+1, run.data.journey), "Encounter scene follows the active chapter.")
	expect(battle_count > 0 and boss_count == 4 and run.data.status == "won" and run.data.journey.history.size() == total,
		"All %d stops can complete through the game's normal entry points." % total)

func check_good_ending(run: RefCounted) -> void:
	expect(run.data.journey.ending == "dawn" and Journey.good_ending_ready(run.data) and Journey.evidence(run.data).size() == 3,
		"Repairing the lamp, reserving berths and winning the beacon battle unlocks the chosen dawn ending.")
	expect(run.load_game().ok and run.data.journey.ending == "dawn", "The chosen good ending survives reload.")

func execute() -> void:
	check_walks()
	check_pools()
	check_maps()
	check_atlas_marks()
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
	game.chosen_seed = str(seed_for("elite", 2))
	check_playable_route(game)
	check_good_ending(game.run)
	check_playable_route(game, Journey.LONG_STOPS)
	check_good_ending(game.run)
	check_playable_route(game, Journey.LEGACY_STOPS)
	check_good_ending(game.run)
	game.queue_free()
	await process_frame
	await process_frame
	for suffix in ["", ".bak", ".legacy-map.bak", ".tmp"]:
		DirAccess.remove_absolute(save_path + suffix)
	print("Linear journey checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)

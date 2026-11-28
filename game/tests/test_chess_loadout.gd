extends SceneTree

const Run = preload("res://scripts/domain/expedition.gd")
const Chess = preload("res://scripts/domain/chess_battle.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("execute")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func check_expanded_collection() -> void:
	var run := Run.new()
	run.save_path = "user://test-expanded-card-collection.json"
	run.new_run(81, "wayfarer")
	var starter_deck := run.card_deck()
	expect(run.save_card_deck(starter_deck).ok, "The original starter deck saves normally")
	var loaded := Run.new()
	loaded.save_path = run.save_path
	expect(loaded.load_game(run.save_path).ok and loaded.card_deck() == starter_deck,
		"Opening an existing deck keeps the cards the player saved")
	var expanded := Cards.COLLECTION_CARDS.keys()
	var owned := Cards.collection(loaded.data.actors, loaded.data)
	expect(expanded.size() == 20, "All twenty collection cards are retained")
	for id in expanded:
		var card := Cards.definition(id)
		expect(id in owned and Cards.limit(id) == 2 and card.kind == "spell"
			and card.cost >= 1 and card.cost <= Chess.MANA_LIMIT
			and ResourceLoader.exists("res://assets/ui/item-icons/%s.png" % card.icon, "Texture2D"),
			"%s is an available spell with art, a legal cost, and a two-copy limit" % id)
	var deck := starter_deck + expanded
	expect(loaded.save_card_deck(deck).ok and run.load_game(run.save_path).ok and run.card_deck() == deck,
		"The expansion cards can all be saved in a deck and reloaded")

func execute() -> void:
	check_expanded_collection()
	var run := Run.new()
	run.save_path = "user://test-chess-loadout.json"
	run.new_run(81, "wayfarer")
	var deck := run.card_deck()
	var start: String = run.actor("hero").position
	var owned := Cards.collection(run.data.actors, run.data)
	var curve := {}
	var partners := []
	var mobility := []
	for id in deck:
		var card := Cards.owned_definition(id, run.data.actors, run.data)
		curve[card.cost] = int(curve.get(card.cost, 0)) + 1
		if card.kind == "partner":
			partners.append(id)
		if card.has("relocate"):
			mobility.append(id)
	expect(curve == {1: 6, 2: 4, 3: 3, 4: 3, 6: 2, 7: 1, 8: 1}
		and partners == ["highdrake", "oathguard", "lorne", "eve"]
		and mobility == ["tailwind_spell", "sidestep_spell"], "The starter deck matches the reviewed cost curve")
	expect(Cards.valid_deck(deck, run.data.actors, true, run.data) and "ice_spell" not in owned,
		"The entire starter deck is owned and ice remains an unlock")
	var blade_id: String = "gear:" + run.actor("hero").equipment.weapon
	deck.append(blade_id)
	var uid := blade_id.trim_prefix("gear:")
	var original := Cards.owned_definition(blade_id, run.data.actors, run.data)
	run.data.lamp_coins = 100
	var quote: Dictionary = run.enhancement_quote("hero", uid)
	expect(run.save_card_deck(deck).ok and run.enhance_card("hero", uid).ok
		and run.data.lamp_coins == 100 - quote.price, "Enhancement charges lamps and saves the same card instance")
	var upgraded := Cards.owned_definition(blade_id, run.data.actors, run.data)
	expect(upgraded.level == 1 and upgraded.equip_guard == 1 and run.card_deck() == deck and original.level == 0,
		"Upgrading a gear instance updates the card without editing its deck slot")
	expect(original.name == "巡路短刃" and upgraded.name == "巡路短刃 · 普通 +1",
		"Common gear card names show enhancement only once upgraded")
	var accessory_id: String = run.actor("hero").equipment.accessory
	run.data.gear_instances[accessory_id].quality = "rare"
	expect(Cards.owned_definition("gear:" + accessory_id, run.data.actors, run.data).name == "旧灯护符 · 稀有",
		"Unenhanced rare cards still show rarity")
	run.data.gear_instances[accessory_id].quality = "common"
	var store: String = run.data.start
	run.data.pending_victory = {"enemies": 1, "members": ["hero"], "revived": [], "relic": ""}
	run.open_battle_shop()
	var offer: String = run.spell_shop_offers(store)[0]
	var balance: int = run.data.lamp_coins
	expect(run.buy_spell("hero", offer).ok and run.data.lamp_coins == balance - 8
		and offer in Cards.collection(run.data.actors, run.data) and run.card_deck() == deck + [offer]
		and run.spell_shop_offers(store).is_empty(),
		"A paid spell is appended to the current deck and takes the store's current blueprint slot")
	expect(not run.buy_spell("hero", offer).ok and run.shop_refresh_cost(store) == 1
		and run.card_deck() == deck + [offer], "A spell purchase cannot repeat or alter refresh costs")
	run.retreat_party(start)
	run.data.tiles[start].enemies = ["boar"]
	var encounter := {"position": start, "origin": start, "npc": "", "ambush": false}
	run.close_battle_shop()
	run.data.erase("pending_victory")
	var battle := Chess.new()
	expect(battle.begin(run, encounter, deck).ok and battle.hands[0].size() == 3
		and battle.hands[1].size() == 3 and battle.piles[0].size() == deck.size() - 3, "Both sides draw exactly three from shuffled decks")
	battle.hands[0] = [blade_id]
	battle.mana[Chess.PLAYER] = upgraded.cost
	expect(battle.play(0, 10) and battle.board[10].armor == 2 and battle.attack_power(battle.board[10]) == 6
		and battle.board[10].weapon == blade_id and battle.can_move_piece(), "The enhanced card equips the commander without using the board action")
	battle.hands[Chess.PLAYER] = ["highdrake"]
	battle.mana[Chess.PLAYER] = 3
	expect(battle.play(0, 9) and battle.board[9].name == "山岭酒客" and battle.mana[Chess.PLAYER] == 0,
		"A starter partner deploys for its printed cost")
	battle.retreat() # The next encounter below starts from a separate expedition.
	run.new_run(81, "wayfarer")
	start = run.actor("hero").position
	run.grant_relic("dry_ink_seal", "hero", start)
	run.grant_relic("banked_ember_box", "hero", start)
	run.grant_relic("rime_thimble", "hero", start)
	run.data.tiles[start].enemies = ["boar"]
	battle = Chess.new()
	expect(battle.begin(run, encounter, run.card_deck()).ok
		and battle.piles[0].size() == run.card_deck().size() - 3
		and battle.hands[0].has("temp:ember_spell") and battle.hands[0].size() == 5,
		"A spell granted by a relic enters hand without drawing or changing deck size")
	var spell_index: int = battle.hands[0].find("temp:ember_spell")
	var enemy := battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	enemy.armor = 2
	var old_hp: int = enemy.hp
	battle.board[4] = enemy
	battle.board[7] = battle._piece(battle.definition("foe:archer"), Chess.ENEMY)
	expect(4 not in battle.card_targets(0, spell_index), "A blocker stops a two-square spell")
	battle.board[7] = {}
	expect(battle.play(spell_index, 4, Chess.PLAYER, 10) and enemy.armor == 0 and enemy.hp == old_hp - 1
		and battle.board[10].leader and battle.can_move_piece(), "A spell resolves relic damage and armor without moving a piece")
	var loaded := Run.new()
	expect(loaded.load_game(run.save_path).ok and "ice_spell" in Cards.collection(loaded.data.actors, loaded.data),
		"A relic spell unlock survives reloading")
	check_progression()
	check_small_deck_damage_curve()
	check_mobility_spell_shop()
	check_legacy_loadout()
	check_weather_migration()
	check_expedition_save_migration()
	print("CHESS LOADOUT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func check_small_deck_damage_curve() -> void:
	var run := Run.new()
	run.save_path = "user://test-small-deck-mana-curve.json"
	run.new_run(81, "wayfarer")
	var cell: String = run.actor("hero").position
	run.data.tiles[cell].enemies = ["boar"]
	var battle := Chess.new()
	var deck := ["ember_spell", "ember_spell", "stone_shard", "stone_shard"]
	expect(battle.begin(run, {"position": cell, "origin": cell, "npc": ""}, deck).ok,
		"The four-card damage deck is legal")
	var opponent: Dictionary = battle.commanders[Chess.ENEMY]
	opponent.hp = 30
	opponent.armor = 0
	expect(battle.move(10, 7) and battle.play(battle.hands[Chess.PLAYER].find("ember_spell"), 1, Chess.PLAYER, 7),
		"The guaranteed first-turn damage card has a two-square line after the free move")
	# Keep the target in place to measure the ceiling imposed by the fees alone.
	battle._start_turn(Chess.PLAYER)
	var rock: int = battle.hands[Chess.PLAYER].find("stone_shard")
	expect(battle.piles[Chess.PLAYER].is_empty() and rock >= 0
		and not battle.play(rock, 1, Chess.PLAYER, 7)
		and battle.play(battle.hands[Chess.PLAYER].find("ember_spell"), 1, Chess.PLAYER, 7),
		"Drawing the whole small deck on turn two does not make the four-damage spell affordable")
	battle._start_turn(Chess.PLAYER)
	expect(battle.play(0, 1, Chess.PLAYER, 7) and opponent.hp == 22 and battle.fatigue[Chess.PLAYER] == 1,
		"The uninterrupted three-turn spell ceiling remains eight and thin decks already take fatigue")

func check_mobility_spell_shop() -> void:
	var run := Run.new()
	run.save_path = "user://test-mobility-spell-shop.json"
	run.new_run(81, "wayfarer")
	run.data.erase("starter_loadout")
	run.data.spell_collection = Cards.LEGACY_STARTER_SPELLS.duplicate()
	var deck := run.card_deck()
	expect(run.save_game().ok and run.load_game().ok and run.card_deck() == deck and deck.size() == 11,
		"An older save with a default deck keeps its original eleven cards")
	var cell: String = run.actor("hero").position
	run.data.pending_victory = {"enemies": 1, "members": ["hero"], "revived": [], "relic": ""}
	run.data.lamp_coins = 40
	run.open_battle_shop()
	var mobility := ["tailwind_spell", "sidestep_spell"]
	expect(not run.save_card_deck(deck + mobility).ok, "The movement spells must be unlocked before adding them to the deck")
	for i in 3:
		var offers := run.spell_shop_offers(cell)
		expect(offers.size() == 1, "The post-battle shop stocks one remaining spell blueprint")
		if offers.is_empty():
			return
		expect(run.buy_spell("hero", offers[0]).ok, "The spell can be bought from the current shop stock")
		deck.append(offers[0])
		if i < 2:
			expect(run.refresh_shop("hero").ok, "Refreshing shop stock offers another locked spell")
	expect(run.card_deck() == deck and run.save_game().ok and run.load_game().ok and run.card_deck() == deck
		and mobility.all(func(id): return id in deck and id in run.data.spell_collection),
		"Both purchased movement spells remain unlocked and in the saved deck after reloading")


func check_progression() -> void:
	var run := Run.new()
	run.save_path = "user://test-chess-progression.json"
	var earlier_hp := 0
	for tier in 5:
		run.new_run(41, "wayfarer")
		var cell: String = run.actor("hero").position
		run.data.tiles[cell].enemies = ["boar"]
		run.data.explored.clear()
		for key in run.data.tiles.keys().slice(0, ceili(run.data.tiles.size() * tier / 5.0)):
			run.data.explored[key] = true
		var battle := Chess.new()
		var result := battle.begin(run, {"position": cell, "origin": cell, "npc": "", "ambush": false}, run.card_deck())
		expect(result.ok and battle.difficulty == tier and battle.commanders[Chess.ENEMY].hp > earlier_hp,
			"Each new exploration band increases enemy strength")
		var enemy_deck: Array = battle.hands[Chess.ENEMY] + battle.piles[Chess.ENEMY]
		expect(enemy_deck.size() == 12 and enemy_deck.filter(func(card): return card.begins_with("foe:")).size() == tier,
			"Enemy deck retains the same size and gains a reinforcement at each band")
		expect(enemy_deck.all(func(card): return not battle.definition(card).is_empty() and enemy_deck.count(card) <= 2),
			"Generated enemy decks use playable cards and obey the copy limits")
		earlier_hp = battle.commanders[Chess.ENEMY].hp
		expect(battle.hands[Chess.PLAYER].any(func(card):
			var entry := battle.definition(card)
			return entry.has("damage") or entry.get("slot") == "weapon"), "First battle guarantees an attack option")
	expect(Chess.difficulty_tier(0, true, false) == 1 and Chess.difficulty_tier(80, true, false) == 4,
		"Elite encounters use the next band, capped at the maximum")

	var battle := Chess.new()
	var roller := RandomNumberGenerator.new()
	var boar_deck := battle._enemy_deck(["boar"], "boar", roller)
	var spiders := battle._enemy_deck(["spider"], "spider", roller)
	expect(boar_deck.count("brace") == 2 and spiders.count("ice_spell") == 2 and boar_deck.count("ice_spell") == 1,
		"Facing a different commander changes the enemy deck even in the first difficulty band")
	battle.difficulty = 2
	var squad := battle._enemy_deck(["boar", "swarm", "swarm"], "boar", roller)
	expect(squad.count("foe:swarm") == 1 and "foe:archer" in squad,
		"The enemy recruits from its encounter first, with at most one copy of each reinforcement")

func check_legacy_loadout() -> void:
	var run := Run.new()
	run.save_path = "user://test-chess-v8-migration.json"
	run.new_run(18, "wayfarer")
	var hero_cell: String = run.actor("hero").position
	run.actor("eve").position = hero_cell
	run.join_companion("eve")
	run.data.version = 8
	run.data.erase("starter_loadout")
	run.data.spell_collection = []
	var equipment := run.card_deck().slice(0, 4)
	run.data.card_deck = ["support_vanguard", "support_archer", "support_medic", "support_guard",
		"eve", "ward", "rain", "sun"] + equipment
	expect(run.save_game().ok and run.load_game().ok and Cards.valid_deck(run.card_deck(), run.data.actors, true, run.data)
		and run.card_deck().size() == 10 and "eve" in run.card_deck()
		and run.actor("eve").joined and "support_vanguard" not in run.card_deck(),
		"Version 8 saves retain recruited cards and replace former free support")

func check_weather_migration() -> void:
	var run := Run.new()
	run.save_path = "user://test-chess-v10-weather-migration.json"
	run.new_run(41, "wayfarer")
	var start: String = run.actor("hero").position
	var original_deck := run.card_deck()
	run.grant_relic("telescope", "hero", start)
	run.data.version = 10
	run.data.weather = "rain"
	run.data.card_deck = original_deck + ["rain", "sun", "fog_spell"]
	run.data.spell_collection.append("fog_spell")
	for id in Relics.REMOVED_WEATHER_RELICS:
		run.data.relic_seen[id] = true
		run.data.relic_inventory[id] = 1
	run.data.relic_attunement = ["telescope", "rainstone"]
	run.data.relic_intros.append({"id": "crossed_wind_chimes", "finder": "hero", "position": start,
		"npc": "", "lead": "", "stage": 0, "new_sight": []})
	run.data.relic_claims["field_cache:" + start] = {"success": true, "relic_id": "rainstone", "delivered": true}
	run.data.battle_offers["battle:" + start + ":"] = "rain_bell"
	run.data.pending_victory = {"enemies": 1, "members": ["hero"], "revived": [], "relic": "rain_bell"}
	run.open_battle_shop()
	run.data.battle_shop.relic_stock["rain_bell"] = 1
	run.data.pending_story_rewards = {"source": "旧奖励", "items": [{"kind": "relic", "id": "rainstone", "count": 1}]}
	expect(run.save_game().ok and run.load_game().ok, "A version-ten save with weather cards and relics opens successfully")
	expect(run.card_deck() == original_deck and Cards.valid_deck(run.card_deck(), run.data.actors, true, run.data)
		and not run.data.spell_collection.has("fog_spell") and not run.data.has("weather"),
		"Migration removes retired cards and map weather without padding the deck")
	expect(run.data.relic_inventory.keys() == ["telescope"] and run.data.relic_seen.keys() == ["telescope"]
		and run.passive_relic_ids() == ["telescope"] and run.data.relic_intros.size() == 1
		and run.data.relic_claims["field_cache:" + start].relic_id == ""
		and run.data.relic_claims["field_cache:" + start].delivered and run.data.battle_offers["battle:" + start + ":"] == ""
		and run.data.pending_victory.relic == "" and not run.data.has("pending_story_rewards")
		and not run.data.battle_shop.relic_stock.has("rain_bell"),
		"Retired weather loot is removed from inventory, receipts, passive effects, and pending offers")
	var short_deck := original_deck.slice(0, Cards.OPENING_HAND)
	run.data.tiles[start].enemies = ["boar"]
	var battle := Chess.new()
	var encounter := {"position": start, "origin": start, "npc": ""}
	expect(battle.begin(run, encounter, short_deck).ok and battle.hands[0].size() == 3 and battle.piles[0].is_empty(),
		"An opening-hand-sized deck starts battle")

func check_expedition_save_migration() -> void:
	var run := Run.new()
	run.save_path = "user://test-expedition-v12-fields.json"
	run.new_run(41, "wayfarer")
	var deck := run.card_deck() + ["sunforge_flare", "lantern_vigil"]
	expect(run.save_card_deck(deck).ok, "The save fixture includes cards added after the starter deck")
	run.data.version = 12
	run.data.day = 3
	run.data.steps_today = 2
	run.data.weather = "rain"
	run.data.actors.hero.element = "none"
	run.data.actors.eve.element = "water"
	run.data.log.append_array(["第 2 天，晴。", "第 3 天，雨。", "抵达山地。"])
	expect(run.save_game().ok and run.load_game().ok, "Version twelve remains compatible")
	expect(run.data.version == Run.SAVE_VERSION and not run.data.has("weather")
		and run.data.actors.values().all(func(actor): return not actor.has("element"))
		and run.data.log.slice(-3) == ["第 2 天。", "第 3 天。", "抵达山地。"],
		"Migration clears obsolete map and actor fields and converts old date announcements")
	expect(run.data.day == 3 and run.data.steps_today == 2 and run.card_deck() == deck
		and run.save_game().ok and run.load_game().ok, "Progress and card choices survive migration and resaving")

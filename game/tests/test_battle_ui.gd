extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Run = preload("res://scripts/domain/expedition.gd")
const Chess = preload("res://scripts/domain/chess_battle.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Marks = preload("res://scripts/presentation/card_marks.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const Items = preload("res://scripts/domain/expedition_items.gd")
const ChessView = preload("res://scripts/presentation/chess_battle_view.gd")
const History = preload("res://scripts/presentation/chess_card_history.gd")
const DeckEditor = preload("res://scripts/presentation/card_deck_editor.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("execute")

func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", message)

func fixture(enemy: String = "boar", ambush: bool = false) -> RefCounted:
	var run := Run.new()
	run.save_path = "user://test-card-chess-domain.json"
	run.new_run(41, "wayfarer")
	var cell: String = run.actor("hero").position
	run.data.tiles[cell].enemies = [enemy]
	var battle := Chess.new()
	expect(battle.begin(run, {"position": cell, "origin": cell, "npc": "", "ambush": ambush}, run.card_deck()).ok, "Battle fixture starts")
	return battle

func check_mana() -> void:
	var battle = fixture()
	expect(battle.mana == [1, 1] and battle.mana_capacity == [1, 1], "Each side opens with one full crystal")
	battle.hands[Chess.PLAYER] = ["brace", "pike"]
	battle.hands[Chess.ENEMY] = ["ward"]
	expect(battle.card_targets(Chess.PLAYER, 1).is_empty() and not battle.play(1, 10)
		and battle.mana[Chess.PLAYER] == 1 and battle.hands[Chess.PLAYER].size() == 2,
		"An unaffordable play does not spend mana or the card")
	expect(not battle.play(0, 1) and battle.mana[Chess.PLAYER] == 1, "An illegal target does not spend mana")
	expect(battle.play(0, 10) and battle.mana[Chess.PLAYER] == 0 and battle.can_move_piece(),
		"A valid play spends mana and leaves the board action available")
	expect(battle.end_turn() and not battle.end_turn(), "The turn can be ended manually exactly once")
	battle.enemy_turn()
	expect(battle.mana[Chess.PLAYER] == 2 and battle.mana_capacity[Chess.PLAYER] == 2
		and battle.hands[Chess.ENEMY] == ["ward"] and battle.mana[Chess.ENEMY] == 1,
		"Turn two refills the player and the enemy cannot play an unaffordable card on its first turn")
	expect(battle.move(10, 7) and battle.mana[Chess.PLAYER] == 2, "Movement does not cost mana")
	expect(battle.end_turn(), "The player can end with unspent mana")
	battle.enemy_turn()
	expect(battle.mana[Chess.PLAYER] == 3 and battle.mana_capacity[Chess.ENEMY] == 2,
		"Each side gains capacity at the start of its own turn")
	battle.hands[Chess.PLAYER] = ["brace", "pike"]
	battle.board[9] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.board[4] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	expect(battle.play(0, 7) and battle.mana[Chess.PLAYER] == 2, "The player can play a card before moving")
	expect(battle.move(7, 4) and battle.mana[Chess.PLAYER] == 2 and battle.can_act(),
		"A basic attack uses the free board action and leaves the turn active")
	expect(not battle.move(9, 6) and not battle.can_move_piece(), "Another unit cannot move after the team's attack")
	var hero_square: int = battle.board.find(battle.commanders[Chess.PLAYER])
	expect(battle.play(0, hero_square) and battle.mana[Chess.PLAYER] == 0 and battle.can_act(),
		"The player can spend the remaining mana after their board action")
	battle.mana_capacity[Chess.PLAYER] = Chess.MANA_LIMIT
	battle._start_turn(Chess.PLAYER)
	expect(battle.mana[Chess.PLAYER] == 10 and battle.mana_capacity[Chess.PLAYER] == 10,
		"At the cap, spent crystals still refill")
	var ambushed = fixture("boar", true)
	ambushed.hands[Chess.ENEMY] = []
	ambushed.enemy_turn()
	expect(ambushed.turn == Chess.PLAYER and ambushed.round_number == 1 and ambushed.mana[Chess.PLAYER] == 1,
		"The player's first turn starts at one even when the enemy goes first")

func check_expanded_cards() -> void:
	var battle = fixture()
	var hero: int = battle.board.find(battle.commanders[Chess.PLAYER])
	var enemy: int = battle.board.find(battle.commanders[Chess.ENEMY])
	var nearby_enemy := hero - Chess.COLS * 2
	for id in Cards.COLLECTION_CARDS:
		var card := Cards.definition(id)
		var victim: Dictionary = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
		victim.merge({"armor": 0, "hp": 30, "hp_max": 30}, true)
		battle.board[nearby_enemy] = victim
		var commander: Dictionary = battle.board[hero]
		commander.armor = 0
		commander.hp = 1
		battle.hands[Chess.PLAYER] = [id]
		battle.mana[Chess.PLAYER] = int(card.cost) - 1
		expect(not card.has("element") and battle.card_targets(Chess.PLAYER, 0).is_empty(),
			"%s has no element and checks its mana cost" % id)
		battle.mana[Chess.PLAYER] = card.cost
		var target := nearby_enemy if card.has("damage") else hero
		var source := hero if Cards.requires_spell_source(card) else -1
		expect(battle.play(0, target, Chess.PLAYER, source) and battle.mana[Chess.PLAYER] == 0, "%s can be played at its listed cost" % id)
		if card.has("damage"):
			expect(victim.hp == 30 - int(card.damage) and victim.has("slow_until") == card.get("slow", false),
				"%s deals the listed damage and applies its status" % id)
		else:
			expect(commander.armor == card.armor and commander.hp == mini(commander.hp_max, 1 + int(card.get("heal", 0))),
				"%s grants the listed armor and healing" % id)

	battle.board[nearby_enemy] = {}
	battle.hands[Chess.PLAYER] = ["ember_spell", "sunforge_flare"]
	battle.mana[Chess.PLAYER] = Chess.MANA_LIMIT
	expect(enemy not in battle.card_targets(Chess.PLAYER, 0) and enemy in battle.card_targets(Chess.PLAYER, 1),
		"The three-square spell reaches a target beyond the usual spell range")
	battle.board[nearby_enemy] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	expect(enemy not in battle.card_targets(Chess.PLAYER, 1), "A blocker still stops the three-square spell")
	battle.board[nearby_enemy] = {}
	expect(battle.play(1, enemy, Chess.PLAYER, hero) and battle.last_attack.from == hero and battle.mana[Chess.PLAYER] == 2,
		"The eight-cost spell uses the actual three-square attack source")

func check_enemy_turn_budget() -> void:
	var battle = fixture()
	battle.hands[Chess.ENEMY] = ["brace", "brace"]
	expect(not battle.play(0, 1, Chess.ENEMY) and not battle.move(1, 4, Chess.ENEMY),
		"The enemy cannot use its cards or pieces during the player's turn")
	battle.mana_capacity[Chess.ENEMY] = 2
	battle.mana[Chess.ENEMY] = 2
	var first_pile: Array = battle.piles[Chess.ENEMY].duplicate()
	battle.end_turn()
	var moves_taken := 0
	var cards_played := 0
	for step in 4:
		if battle.turn != Chess.ENEMY:
			break
		var previous_mana: int = battle.mana[Chess.ENEMY]
		battle.enemy_turn(true)
		if battle.turn == Chess.ENEMY:
			if battle.mana[Chess.ENEMY] < previous_mana:
				cards_played += 1
			elif battle.last_enemy_action.has("from"):
				moves_taken += 1
	expect(moves_taken == 1 and cards_played == 2 and battle.turn == Chess.PLAYER
		and battle.round_number == 2 and battle.mana[Chess.ENEMY] == 0,
		"The enemy can play several cards and uses at most one board action per turn")
	expect(battle.piles[Chess.ENEMY] == first_pile and battle.turns_started == [2, 1],
		"The first enemy turn uses the opening hand without an extra draw")
	battle.piles[Chess.ENEMY] = ["ward", "pike"]
	battle.end_turn()
	battle.enemy_turn(true)
	expect(battle.turn == Chess.ENEMY and battle.piles[Chess.ENEMY] == ["pike"]
		and battle.mana_capacity[Chess.ENEMY] == 3 and battle.turns_started == [2, 2],
		"The second enemy turn gains one crystal and draws from its own pile")
	var enemy_square: int = battle.board.find(battle.commanders[Chess.ENEMY])
	expect(not battle.play(0, battle.board.find(battle.commanders[Chess.PLAYER]), Chess.ENEMY)
		and not battle.move(battle.board.find(battle.commanders[Chess.PLAYER]), enemy_square, Chess.ENEMY),
		"Enemy card targets and moving pieces obey the same ownership rules as player actions")
	battle.enemy_turn()
	expect(battle.turn == Chess.PLAYER and battle.piles[Chess.ENEMY] == ["pike"],
		"Resolving further enemy actions does not draw again")

func check_rules() -> void:
	var battle = fixture()
	expect(battle.board.size() == 12 and battle.board.filter(func(piece): return not piece.is_empty()).size() == 2,
		"Three-by-four board begins with just the commanders")
	expect(battle.board[1].side == Chess.ENEMY and battle.board[10].side == Chess.PLAYER,
		"Both commanders start in their center rear squares")
	expect(not battle.board[10].has("element") and not battle.board[1].has("element"),
		"Both commanders are defined by their combat stats and actions")
	expect(battle.hands.all(func(hand): return hand.size() == 3)
		and battle.piles[Chess.PLAYER].size() == battle.run.card_deck().size() - 3
		and battle.piles[Chess.ENEMY].size() == 9,
		"Both teams draw exactly three opening cards")
	expect(battle.moves(10).keys() == [6, 7, 8, 9, 11], "Commander can move one square horizontally, vertically or diagonally")
	battle.hands[Chess.PLAYER] = ["highdrake"]
	battle.mana_capacity[Chess.PLAYER] = 3
	battle.mana[Chess.PLAYER] = 3
	expect(not battle.play(0, 4) and not battle.play(0, 10) and battle.can_act(), "Cannot deploy onto enemy ground or an occupied square")
	expect(battle.play(0, 7) and battle.board[7].hp == 8 and battle.can_move_piece(),
		"Partner deployment uses the relic's life bonus and leaves the board action available")
	battle.end_turn()
	expect(not battle.move(7, 4), "The player cannot move during the enemy turn")
	battle.enemy_turn()
	expect(battle.round_number == 2 and battle.hands[Chess.PLAYER].size() == 1 and battle.piles[Chess.ENEMY].size() == 9,
		"Next friendly turn draws once and the enemy opening turn uses its three opening cards")

	battle.board[4] = battle._piece(battle.definition("foe:furnace"), Chess.ENEMY)
	battle.board[4].hp = 6
	battle.board[4].armor = 1
	expect(battle.moves(7).get(4) == "attack" and not battle.moves(7).has(1),
		"Enemy blocks the two-square move behind it")
	expect(battle.move(7, 4) and battle.board[4].hp == 2 and battle.board[4].armor == 0
		and battle.board[7].name == "山岭酒客", "Nonlethal attack consumes armor first and leaves both pieces in place")
	var hit: Dictionary = battle.take_attack()
	expect(hit.from == 7 and hit.target == 4 and hit.defender.hp == 6 and hit.defender.armor == 1
		and hit.hp == 2 and hit.armor == 0 and hit.hp_loss == 4 and hit.armor_loss == 1
		and not hit.lethal and battle.take_attack().is_empty(), "Attack presentation receives pre-hit cards and actual losses once")
	expect(hit.retaliation.armor_loss == 1 and hit.retaliation.hp_loss == 2 and battle.board[7].hp == 6,
		"The defender's attack damages the initiator in the same exchange, armor first")
	var exchange: Dictionary = battle.battle_history.back()
	expect(exchange.kind == "attack" and exchange.attack.damage == 5 and exchange.attack.retaliation.hp_loss == 2
		and exchange.attack.defender.hp == 6, "Taking the animation payload leaves a historical snapshot of both hits")
	battle._start_turn(Chess.PLAYER)
	expect(battle.move(7, 4) and battle.board[7].is_empty() and battle.board[4].name == "山岭酒客",
		"Only the lethal attack captures the square")
	hit = battle.take_attack()
	expect(hit.lethal and hit.hp_loss == 2 and hit.hp == 0 and hit.retaliation.hp_loss == 3
		and battle.board[4].hp == 3, "A defeated unit still returns its full damage before the survivor occupies its square")
	battle.board[4].hp = 3
	battle.hands[Chess.PLAYER] = ["eve"]
	battle.mana[Chess.PLAYER] = 3
	expect(battle.play(0, 7) and battle.board[4].hp == 6, "Ivy heals the adjacent wounded ally on deployment")
	battle.hands[Chess.PLAYER] = ["ward"]
	battle.mana[Chess.PLAYER] = 2
	expect(battle.play(0, 7) and battle.board[7].armor == 2 and battle.board[4].armor == 2 and battle.board[10].armor == 3,
		"Column defense applies to every friendly piece in the column")
	battle.hands[Chess.PLAYER] = ["pike"]
	battle.mana[Chess.PLAYER] = 2
	expect(battle.play(0, 10) and battle.attack_power(battle.board[10]) == 5, "Weapon raises the attack of the chosen piece")
	var wayfarer_gear := Gear.card({"definition_id": "grave_wayfarer_armor", "quality": Gear.QUALITIES[0]})
	var armor_before: int = battle.board[10].armor
	battle._apply_card(Chess.PLAYER, "gear:wayfarer", wayfarer_gear, 10)
	expect(wayfarer_gear.damage_reduction == 2 and battle.board[10].armor == armor_before
		and battle.equipment_at(battle.board[10], "armor").name == "磐纹重铠",
		"Wayfarer armor from an existing save resolves to the persistent armor design")
	battle.hands[Chess.PLAYER] = ["brace"]
	battle.mana[Chess.PLAYER] = 1
	expect(battle.play(0, 7) and battle.take_attack().is_empty(),
		"Playing a defense card after a board action does not create an attack animation")
	battle._start_turn(Chess.PLAYER)
	battle.commanders[Chess.ENEMY].hp = 1
	battle.commanders[Chess.ENEMY].armor = 0
	battle.board[battle.board.find(battle.commanders[Chess.ENEMY])] = {}
	battle.board[1] = battle.commanders[Chess.ENEMY]
	var spot: String = battle.position
	var before: Dictionary = battle.run.actor("hero").inventory.duplicate()
	expect(battle.move(4, 1) and battle.outcome == "victory" and battle.run.data.pending_battle.is_empty()
		and battle.run.data.tiles[spot].enemies.is_empty(), "Capturing the enemy commander settles the actual encounter")
	expect(battle.run.actor("hero").inventory == before and battle.run.data.has("pending_victory")
		and battle.run.data.peace.has(spot) and battle.run.data.pending_victory.coins >= 4,
		"Victory awards loot and creates a saved receipt")
	battle._finish("victory")
	expect(battle.run.actor("hero").inventory == before, "Settlement cannot grant twice")

func check_equipment_replacement() -> void:
	var battle = fixture()
	var unit: Dictionary = battle.board[10]
	battle.mana[Chess.PLAYER] = 10
	battle.hands[Chess.PLAYER] = ["temp:pike", "blade"]
	var base_attack: int = battle.attack_power(unit)
	expect(battle.play(0, 10) and battle.attack_power(unit) == base_attack + 1 and battle._attack_range(unit) == 2,
		"The temporary pike grants its attack and range")
	expect(not battle.play(0, 1) and battle.hands[Chess.PLAYER] == ["blade"] and unit.weapon == "temp:pike",
		"A replacement cannot target an enemy")
	expect(battle.play(0, 10) and battle.hands[Chess.PLAYER] == ["temp:pike"] and unit.weapon == "blade"
		and battle.attack_power(unit) == base_attack + 2 and battle._attack_range(unit) == 1
		and battle.mana[Chess.PLAYER] == 6 and battle.can_move_piece(),
		"Swapping the weapon charges only the new card, returns the exact ID, and replaces attack and range")

	var armor_uid := Items.add_gear(battle.run.data, "frontier_guard_armor", "common", "actor", "hero")
	var other_armor_uid := Items.add_gear(battle.run.data, "padded_coat", "common", "actor", "hero")
	var armor := "gear:" + armor_uid
	var other_armor := "gear:" + other_armor_uid
	var base_armor: int = unit.armor
	battle.mana[Chess.PLAYER] = 10
	battle.hands[Chess.PLAYER] = [armor, other_armor, "brace"]
	expect(battle.play(0, 10) and unit.armor == base_armor + 5, "The shieldplate grants its five armor")
	expect(battle.take_armor_gains().map(func(gain): return gain.amount) == [5], "Equipping the shieldplate reports its actual gain")
	battle._damage(unit, 2)
	expect(battle.play(1, 10) and battle.take_armor_gains().map(func(gain): return gain.amount) == [3],
		"A subsequent defense reports only the new armor")
	expect(battle.play(0, 10) and unit.armor == base_armor + 3 and battle.take_armor_gains().is_empty()
		and battle.hands[Chess.PLAYER] == [armor] and unit.weapon == "blade",
		"An armor swap removes the old coat armor and preserves spell armor and the equipped weapon")

	var charm_uid := Items.add_gear(battle.run.data, "lamp_charm", "common", "actor", "hero")
	var legendary_charm_uid := Items.add_gear(battle.run.data, "lamp_charm", "legendary", "actor", "hero")
	var charm := "gear:" + charm_uid
	var legendary_charm := "gear:" + legendary_charm_uid
	var base_hp_max: int = unit.hp_max
	battle.hands[Chess.PLAYER] = [legendary_charm, charm]
	battle.mana[Chess.PLAYER] = 3
	unit.hp = 1
	expect(battle.play(0, 10) and unit.hp_max == base_hp_max + 1 and unit.hp == 3 and unit.armor == base_armor + 4,
		"The legendary charm grants its first-equip armor and healing")
	unit.hp = 1
	expect(battle.play(0, 10) and unit.hp_max == base_hp_max + 1 and unit.hp == 1
		and unit.armor == base_armor + 3 and battle.hands[Chess.PLAYER] == [legendary_charm],
		"Swapping charms removes the old armor and retains the shared HP bonus")
	expect(not battle.play(0, 10) and unit.hp == 1 and battle.hands[Chess.PLAYER] == [legendary_charm],
		"An unaffordable replacement leaves the equipment and hand intact")
	battle.mana[Chess.PLAYER] = 2
	expect(battle.play(0, 10) and unit.hp == 1 and unit.hp_max == base_hp_max + 1 and unit.armor == base_armor + 3,
		"Re-equipping the same legendary charm does not repeat its armor or healing")

func check_persistent_armor() -> void:
	var battle = fixture()
	var run_data: Dictionary = battle.run.data
	var heavy := "gear:" + Items.add_gear(run_data, "stone_vow_armor", "common", "actor", "hero")
	var thorns := "gear:" + Items.add_gear(run_data, "oath_witness_armor", "common", "actor", "hero")
	var blood := "gear:" + Items.add_gear(run_data, "ember_warden_armor", "common", "actor", "hero")
	var unit: Dictionary = battle.commanders[Chess.PLAYER]
	var enemy: Dictionary = battle.commanders[Chess.ENEMY]
	battle.mana[Chess.PLAYER] = 10
	battle.hands[Chess.PLAYER] = [heavy, thorns, blood]
	unit.armor = 0
	var initial_hp: int = unit.hp
	expect(battle.play(0, 10) and battle.mana[Chess.PLAYER] == 5, "Heavy armor equips at five mana")
	battle.board[1] = {}
	battle.board[4] = enemy
	battle.turn = Chess.ENEMY
	battle.hands[Chess.ENEMY] = ["ember_spell"]
	expect(battle.play(0, 10, Chess.ENEMY, 4) and unit.hp == initial_hp
		and battle.take_attack().damage == 0, "Persistent reduction can stop a two-point rival spell")
	battle._fatigue(Chess.PLAYER)
	expect(unit.hp == initial_hp - 1, "Fatigue bypasses persistent reduction")
	battle.turn = Chess.PLAYER
	expect(battle.play(0, 10), "Thorn armor replaces the previous armor")
	battle.board[4] = {}
	battle.board[7] = enemy
	enemy.hp = 15
	enemy.armor = 0
	unit.armor = 3
	battle.turn = Chess.ENEMY
	expect(battle.move(7, 10, Chess.ENEMY) and enemy.hp == 9
		and battle.take_attack().retaliation.damage == 6, "An enemy melee hit absorbed by armor still empowers the response")
	battle.turn = Chess.PLAYER
	battle.mana[Chess.PLAYER] = 3
	unit.armor = 5
	unit.hp = 3
	expect(battle.play(0, 10) and battle.outcome == "defeat" and battle.board[10].is_empty()
		and unit.armor == 5, "Blood armor can defeat the wearer before its armor bonus is applied")

func check_equipment_feedback() -> void:
	var battle = fixture()
	var armor := "gear:" + Items.add_gear(battle.run.data, "frontier_guard_armor", "common", "actor", "hero")
	var charm_uid := Items.add_gear(battle.run.data, "frontier_guard_accessory", "legendary", "actor", "hero")
	var charm := "gear:" + charm_uid
	battle.hands[Chess.PLAYER] = ["blade", armor, charm, "brace", "pike"]
	battle.mana[Chess.PLAYER] = 10
	battle.mana_capacity[Chess.PLAYER] = 10
	battle.board[10].hp -= 3
	battle.draw_count = 0
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	var tile := view.cells[10]
	for entry in [["weapon", "Attack", "巡路短刃"], ["armor", "Armor", "叠盾守甲"], ["accessory", "Health", "交岗铜扣"]]:
		var previous: String = tile.get_node(entry[1]).get_child(0).text
		var recorded := view.card_history.shown_count
		await click(view.hand_buttons[0])
		await click(tile)
		var effect := view.equipment_effect
		expect(effect != null and effect.slot == entry[0] and effect.tile == tile and view.end_turn_button.disabled
			and tile.get_node(entry[1]).get_child(0).text == previous and view.card_history.shown_count == recorded,
			"The equip animation holds the affected slot, stat and history until contact")
		if effect != null and not effect.landed:
			await effect.contact
		expect(is_instance_valid(effect) and effect.visible and not view.is_action_playing() and not view.end_turn_button.disabled
			and entry[2] in tile.accessibility_name and tile.get_node(entry[1]).get_child(0).text != previous
			and view.card_history.shown_count == recorded + 1,
			"The slot, stat and history update together while the equip effect fades")
		if entry[0] == "armor":
			var feedback := view.stat_gain_overlay
			expect(feedback != null and feedback.numbers_only and feedback.numbers[0].get_child(0).text == "护甲 +5",
				"Armor equipping shows the resolved armor gain alongside the equipment effect")
	var recovery := view.stat_gain_overlay
	expect(recovery != null and recovery.numbers_only
		and recovery.numbers.any(func(number): return number.get_child(0).text == "生命 +1"),
		"An equipping heal reports only actual healing and does not look like a second spell")
	await click(view.hand_buttons[0])
	await click(tile)
	expect(view.equipment_effect == null and view.stat_gain_effect != null
		and battle.equipment_at(battle.board[10], "armor").card_id == armor,
		"A defense card grants armor without playing an equipment animation or filling the slot")
	if view.stat_gain_effect != null:
		await view.stat_gain_effect.released
	battle.mana[Chess.PLAYER] = 2
	view.render()
	view.reduce_movement = true
	await click(view.hand_buttons[0])
	await click(tile)
	expect(not view.is_action_playing() and "护沿短戟" in tile.accessibility_name and view.hand_ids == ["blade"]
		and view.get_children().any(func(node): return node is ChessView.EquipmentEffect and node.reduced_motion and node.landed),
		"Reduced-motion swaps update the slot immediately, return the old card, and leave a short highlight")
	view.queue_free()
	await process_frame

	battle = fixture()
	battle.turn = Chess.ENEMY
	battle.hands[Chess.ENEMY] = ["blade"]
	battle.mana[Chess.ENEMY] = 2
	view = ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	expect(battle.play(0, 1, Chess.ENEMY), "The opponent equips a weapon through the normal card play")
	view.present_action()
	expect(view.pending_reveal and view.equipment_effect == null and "武器 空槽" in view.cells[1].accessibility_name,
		"The opponent's card reveal precedes the equipment animation and leaves the old slot visible")
	if view.reveal_card != null:
		await view.reveal_card.tree_exited
	var effect := view.equipment_effect
	expect(effect != null and effect.tile == view.cells[1] and view.card_history.shown_count == 0,
		"After revealing the card, the opponent's animation begins on the receiving chess piece")
	if effect != null and not effect.landed:
		await effect.contact
	expect("巡路短刃" in view.cells[1].accessibility_name and view.card_history.shown_count == 1,
		"The opposing slot and history update on contact")
	view.queue_free()
	await process_frame

func check_weapon_compatibility() -> void:
	var battle = fixture("archer")
	battle.board[7] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.board[4] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	var uid := Items.add_gear(battle.run.data, "grove_mender_weapon", "common", "actor", "hero")
	var staff := "gear:" + uid
	battle.hands[Chess.PLAYER] = [staff, "blade", "temp:pike"]
	battle.mana[Chess.PLAYER] = 7
	expect(battle.card_targets(Chess.PLAYER, 0) == [7] and battle.card_targets(Chess.PLAYER, 1) == [10],
		"Ranged and melee weapons only target matching allies")
	expect(not battle.play(0, 10) and not battle.play(1, 7) and battle.mana[Chess.PLAYER] == 7
		and battle.hands[Chess.PLAYER] == [staff, "blade", "temp:pike"], "Incompatible plays preserve the cards and mana")
	expect(battle.play(0, 7) and battle.board[7].weapon == staff and battle.play(0, 10)
		and battle.play(0, 10) and battle.hands[Chess.PLAYER] == ["blade"] and battle.board[10].weapon == "temp:pike",
		"Matching weapon swaps still work and return the old melee weapon to hand")
	battle.turn = Chess.ENEMY
	battle.mana[Chess.ENEMY] = 2
	battle.hands[Chess.ENEMY] = ["blade"]
	expect(battle.card_targets(Chess.ENEMY, 0) == [4] and not battle.play(0, 1),
		"The enemy follows the same restrictions for its ranged commander")
	var enemy_deck: Array = battle._enemy_deck(["archer"], "archer", RandomNumberGenerator.new())
	expect(enemy_deck.size() == 12 and "staff" in enemy_deck and "blade" not in enemy_deck and "pike" not in enemy_deck,
		"A ranged commander receives only compatible weapons in its enemy deck")

func check_ranged_balance() -> void:
	var battle = fixture("archer")
	var ivy := Cards.definition("eve")
	var lorne := Cards.definition("lorne")
	var highdrake := Cards.definition("highdrake")
	expect(ivy.cost == 3 and ivy.attack == 2 and ivy.hp == 6 and lorne.cost == 2 and lorne.attack == 2
		and lorne.hp == 6 and lorne.diagonal, "Low-cost and healing ranged companions have distinct roles")
	expect(highdrake.cost == 3 and highdrake.attack == 5 and highdrake.hp == 8,
		"The mobile melee vanguard deploys starting on turn three")
	var archer: Dictionary = battle.definition("foe:archer")
	var boar: Dictionary = battle.definition("foe:boar")
	expect(archer.cost == 3 and archer.attack == 2 and archer.hp == 3 and boar.cost == 2,
		"Enemy deployments use the same ranged balance rule")
	expect(battle.commanders[Chess.ENEMY].attack == 2 and battle.commanders[Chess.ENEMY].hp == 7,
		"The starting enemy archer trades base stats for retaliation immunity without a deployment fee")
	battle.hands[Chess.PLAYER] = ["eve"]
	battle.mana[Chess.PLAYER] = 2
	expect(not battle.play(0, 7) and battle.hands[Chess.PLAYER] == ["eve"], "Two mana cannot deploy Ivy")
	battle.mana[Chess.PLAYER] = 3
	expect(battle.play(0, 7) and battle.board[7].hp == ivy.hp and battle.mana[Chess.PLAYER] == 0,
		"Three mana deploys Ivy with the card's displayed stats")

func check_retaliation() -> void:
	var battle = fixture()
	var attacker: Dictionary = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	var defender: Dictionary = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	battle.board[7] = attacker
	battle.board[4] = defender
	attacker.hp = 1
	attacker.armor = 1
	defender.hp = 2
	defender.armor = 0
	defender.attack = 9
	expect(battle.move(7, 4), "Ivy can use a ranged attack against an adjacent enemy")
	var hit: Dictionary = battle.take_attack()
	expect(hit.lethal and hit.retaliation.is_empty() and battle.board[7].is_empty() and battle.board[4] == attacker
		and attacker.hp == 1 and attacker.armor == 1,
		"Ivy takes no counter damage and keeps armor when taking the adjacent enemy's square")
	expect(battle.ally_losses == 0 and battle.enemy_losses == 1 and not battle.can_move_piece(),
		"The ranged attack records only the defender's loss and spends the board action")

	battle = fixture()
	battle.board[7] = battle._piece(Cards.definition("highdrake"), Chess.PLAYER)
	battle.board[0] = battle.board[1]
	defender = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	battle.board[1] = defender
	battle.board[7].hp = 1
	battle.board[7].armor = 0
	defender.hp = 1
	defender.armor = 0
	expect(not battle.moves(1).has(7) and battle.move(7, 1), "A melee vanguard can reach two squares")
	hit = battle.take_attack()
	expect(hit.lethal and hit.retaliation.lethal and battle.board[7].is_empty() and battle.board[1].is_empty()
		and battle.ally_losses == 1 and battle.enemy_losses == 1,
		"Melee attackers still take the defender's simultaneous counter even beyond the defender's reach")

	battle = fixture()
	battle.board[4] = battle.board[1]
	battle.board[1] = {}
	battle.board[7] = battle.board[10]
	battle.board[10] = {}
	battle.commanders[Chess.PLAYER].hp = 1
	battle.commanders[Chess.PLAYER].armor = 0
	battle.commanders[Chess.ENEMY].hp = 1
	battle.commanders[Chess.ENEMY].armor = 0
	expect(battle.move(7, 4) and battle.commanders[Chess.ENEMY].hp == 0 and battle.outcome == "defeat",
		"Losing the traveler ends the expedition even when the exchange also defeats the rival commander")

	battle = fixture()
	battle.board[4] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	battle.board[4].hp = 1
	battle.board[4].armor = 0
	battle.hands[Chess.PLAYER] = ["ember_spell"]
	var hp_before: int = battle.board[10].hp
	var armor_before: int = battle.board[10].armor
	expect(battle.play(0, 4, Chess.PLAYER, 10) and battle.board[4].is_empty() and battle.board[10].hp == hp_before
		and battle.board[10].armor == armor_before, "A lethal damage spell leaves its caster in place without retaliation")
	hit = battle.take_attack()
	expect(hit.get("spell") == "余烬" and hit.from == 10 and hit.target == 4 and hit.defender.hp == 1
		and hit.lethal and hit.retaliation.is_empty() and battle.take_attack().is_empty(),
		"The fire spell supplies its source, pre-hit target, and lethal result exactly once")

func check_spell_feedback() -> void:
	var battle = fixture()
	var target: Dictionary = battle.board[1]
	target.armor = 1
	var caster: Dictionary = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.board[4] = caster
	battle.board[0] = battle._piece(Cards.definition("lorne"), Chess.PLAYER)
	battle.board[7] = battle.board[10]
	battle.board[10] = {}
	battle.hands[Chess.PLAYER] = ["ice_spell"]
	battle.board_action_used[Chess.PLAYER] = true
	battle.draw_count = 0
	expect(not battle.play(0, 1) and not battle.play(0, 1, Chess.PLAYER, 7) and battle.mana[Chess.PLAYER] == 1,
		"A player damage spell requires a friendly source with a clear line")
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	view.hand_buttons[0].pressed.emit()
	expect(view.selected_card == -1 and view.hand_status.text.begins_with("先选") and battle.mana[Chess.PLAYER] == 1,
		"Selecting a damage spell before the caster leaves the card and mana untouched")
	view.cells[7].pressed.emit()
	view.hand_buttons[0].pressed.emit()
	expect(view._legal().is_empty(), "A caster blocked by an ally cannot borrow the other ally's targets")
	view.cells[4].pressed.emit()
	expect(view.selected_square == 4 and view.selected_card == -1, "Changing caster requires selecting the spell again")
	view.hand_buttons[0].pressed.emit()
	expect(view._legal().get(1) == "spell_hit", "A caster can be selected after spending the board action")
	view.cells[1].pressed.emit()
	var effect := view.attack_effect
	expect(effect != null and effect.spell and not effect.attack.has("element") and effect.attack.from == 4 and effect.attack.target == 1
		and effect.attack.defender.armor == 1 and view.end_turn_button.disabled,
		"Ice Needle starts at the selected ally, even when another ally could cast it")
	if effect != null:
		if not effect.contacted:
			await effect.impact
		expect(effect.attack.hp_loss == 0 and effect.attack.slowed and effect.losses.get_child_count() == 2
			and target.slow_until == battle.round_number, "An absorbed Ice Needle still shows armor loss and slow at contact")
		await effect.finished
	expect(not view.is_action_playing() and not view.end_turn_button.disabled and view.card_history.shown_count == 1,
		"Input and the card record update after the spell animation")
	var spell_lines := "\n".join(History._detail_lines(battle.battle_history.back()))
	expect("护甲抵挡 1 点" in spell_lines and "减速" in spell_lines and "移动" not in spell_lines,
		"An absorbed damage spell records the caster, armor and slow as one hit")
	view.queue_free()
	await process_frame

func check_mobility_spells() -> void:
	var battle = fixture()
	var ally: Dictionary = battle._piece(Cards.definition("lorne"), Chess.PLAYER)
	battle.board[9] = ally
	battle.hands[Chess.PLAYER] = ["tailwind_spell", "sidestep_spell"]
	battle.mana[Chess.PLAYER] = 3
	battle.draw_count = 0
	expect(not battle.play(0, 9) and not battle.play(0, 4, Chess.PLAYER, 1) and battle.mana[Chess.PLAYER] == 3,
		"Missing and enemy spell sources are rejected without spending mana")
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	await click(view.cells[9])
	await click(view.cells[6])
	var movement := view.movement_effect
	expect(movement != null and is_equal_approx(movement.duration, 0.36) and battle.board[6] == ally
		and not battle.can_move_piece() and not view.cells[6].has_node("PieceFace") and view.end_turn_button.disabled,
		"The ordinary move settles once and holds the tile face and input until the animation ends")
	if movement != null:
		view.hand_buttons[0].pressed.emit()
		expect(view.selected_card == -1, "Movement locks hand input")
		await movement.finished
	expect(view.cells[6].has_node("PieceFace") and not view.is_action_playing(), "The landed piece is restored to the board")
	await click(view.hand_buttons[0])
	expect(view.selected_card == -1 and view.hand_status.text.begins_with("先选"), "A movement spell asks for a source before selecting the card")
	await click(view.cells[6])
	await click(view.hand_buttons[0])
	expect(battle.mana[Chess.PLAYER] == 3 and battle.board[6] == ally and view._legal().get(0) == "move",
		"Selecting the spell source previews the destination before committing")
	battle.board[3] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	expect(not view._legal().has(0) and not battle.play(0, 0, Chess.PLAYER, 6), "Tailwind cannot cross a blocked square")
	battle.board[3] = {}
	ally.slow_until = battle.round_number
	expect(not view._legal().has(0) and view._legal().has(3), "Slow limits Tailwind to one square")
	ally.erase("slow_until")
	await click(view.cells[0])
	movement = view.movement_effect
	expect(movement != null and is_equal_approx(movement.duration, 0.44)
		and movement.pattern == "straight" and view.card_history.shown_count == 1,
		"Two-square Tailwind plays the longer wind effect before updating the card record")
	if movement != null:
		await movement.finished
	var tailwind: Dictionary = battle.battle_history.back()
	expect(battle.board[0] == ally and battle.board[6].is_empty() and battle.mana[Chess.PLAYER] == 1
		and not battle.can_move_piece() and tailwind.card.name == "顺风"
		and tailwind.movement.from == 6 and tailwind.movement.target == 0 and view.card_history.shown_count == 2,
		"Tailwind moves the archer again and records the destination")
	expect(battle.played_cards[-1].effects.size() == 1, "Departure from the source square is not logged as a defeat")
	await click(view.cells[0])
	await click(view.hand_buttons[0])
	battle.board[4] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	expect(not view._legal().has(4) and not battle.play(0, 4, Chess.PLAYER, 0), "Sidestep cannot land on an enemy")
	battle.board[4] = {}
	await click(view.cells[4])
	movement = view.movement_effect
	expect(movement != null and movement.pattern == "diagonal" and is_equal_approx(movement.duration, 0.36),
		"Sidestep uses a short arcing move")
	if movement != null:
		expect(view.stage.actors[0].player.assigned_animation == "walk", "Sidestep animates the moving 3D pawn")
		await movement.finished
		expect(not view.stage.actors.has(0) and view.stage.actors[4].uid == ally.uid
			and view.stage.actors[4].player.assigned_animation == "idle",
			"The pawn lands at the destination and returns to idle")
	expect(battle.board[4] == ally and battle.board[0].is_empty() and battle.mana[Chess.PLAYER] == 0
		and battle.hands[Chess.PLAYER].is_empty() and not battle.can_move_piece(),
		"The same unit can move a third time by spending its second spell and mana")
	battle = fixture()
	battle.hands[Chess.PLAYER] = ["tailwind_spell"]
	expect(not battle.play(0, 4, Chess.PLAYER, 10), "One crystal cannot cast Tailwind")
	battle.mana[Chess.PLAYER] = 2
	expect(battle.play(0, 4, Chess.PLAYER, 10) and battle.can_move_piece() and battle.move(4, 7),
		"Using a movement spell first preserves the ordinary board action")
	view.queue_free()
	await process_frame

func check_movement_routes() -> void:
	for horizontal_blocked in [false, true]:
		var battle = fixture()
		battle.board[11] = battle.board[10]
		battle.board[10] = {}
		battle.board[7] = battle._piece(Cards.definition("frost_archer"), Chess.PLAYER)
		battle.board[7].bend_move = true
		if horizontal_blocked:
			battle.board[6] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
		expect(battle.move(7, 9), "Relic bends can reach the diagonal destination through an open corner")
		var event: Dictionary = battle.take_movement()
		expect(event.get("via") == (10 if horizontal_blocked else 6) and event.mover.bend_move
			and not battle.board[9].has("bend_move") and battle.take_movement().is_empty(),
			"Movement records the preferred open corner and snapshots the mover before consuming the relic")

func check_enemy_movement() -> void:
	var battle = fixture()
	battle.turn = Chess.ENEMY
	battle.hands[Chess.ENEMY] = ["tailwind_spell"]
	battle.mana[Chess.ENEMY] = 2
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	expect(battle.play(0, 7, Chess.ENEMY, 1), "Enemy Tailwind can choose its source")
	view.present_action()
	expect(view.pending_reveal and view.movement_effect == null and view.cells[1].has_node("PieceFace")
		and not view.cells[7].has_node("PieceFace"), "The enemy piece remains at its source during the card reveal")
	if view.reveal_card != null:
		await view.reveal_card.tree_exiting
	var movement := view.movement_effect
	expect(movement != null and not view.pending_reveal and view.card_history.shown_count == 0,
		"The enemy movement starts after the card reveal and before the history update")
	if movement != null:
		await movement.finished
	expect(view.cells[7].has_node("PieceFace") and view.card_history.shown_count == 1,
		"The enemy card and destination appear together after landing")
	view.reduce_movement = true
	expect(battle.move(7, 4, Chess.ENEMY), "Enemy movement is still available after casting Tailwind")
	view.present_action()
	movement = view.movement_effect
	expect(movement != null and movement.reduced_motion and movement.ghosts.is_empty()
		and is_equal_approx(movement.duration, 0.11), "Reduced motion marks the two squares without a traveling afterimage")
	view.queue_free()
	await process_frame
	expect(not is_instance_valid(movement), "Leaving a battle clears the movement overlay and its tween")

func check_attack_feedback() -> void:
	var battle = fixture("archer")
	var enemy: Dictionary = battle.board[1]
	battle.board[4] = enemy
	battle.board[1] = {}
	expect(enemy.range == 1 and enemy.attack_delivery == "ranged" and enemy.attack_projectile == "arrow"
		and Cards.definition("support_vanguard").get("attack_delivery", "melee") == "melee",
		"Attack delivery is independent of legal reach for archers and melee vanguards")
	battle.board[7] = battle.board[10]
	battle.board[10] = {}
	battle.board[7].armor = 10
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	var target_rect := view.cells[7].get_global_rect()
	var round_before: int = battle.round_number
	# Force the board action to be the archer shooting the neighboring commander.
	enemy.move = 0
	enemy.diagonal = false
	battle.hands[Chess.ENEMY] = []
	battle.turn = Chess.ENEMY
	battle.enemy_turn(true)
	view.present_action()
	var effect := view.attack_effect
	expect(effect != null and effect.ranged and effect.arrow and effect.attack.from == 4 and effect.attack.target == 7
		and battle.round_number == round_before and not view.turn_banner.visible and view.menu.disabled,
		"The real enemy action animates an adjacent ranged attack before returning player input")
	if effect != null:
		var before := effect.attacker.position
		await effect.impact
		expect(effect.attacker.position.is_equal_approx(before) and effect.losses.get_child_count() == 1
			and effect.losses.get_child(0).get_child(0).text.begins_with("护甲")
			and effect.defender.get_node("Armor").get_child(0).text == str(battle.board[7].armor)
			and view.cells[7].get_global_rect() == target_rect,
			"An armor-only projectile leaves the attacker and grid in place and updates only armor")
		expect(not effect.retaliation_losses.visible and effect.retaliation_losses.get_child_count() == 0
			and enemy.hp == effect.attack.attacker.hp and enemy.armor == effect.attack.attacker.armor,
			"The attacking archer takes no counter damage and shows no retaliation indicator")
		await effect.finished
	expect(not view.is_attack_playing() and not view.menu.disabled, "The attack overlay releases its input lock")

	battle.turn = Chess.PLAYER
	battle.board[7].attack = 0
	view.render()
	view.cells[7].pressed.emit()
	view.cells[4].pressed.emit()
	effect = view.attack_effect
	expect(effect != null and not effect.ranged, "Normal player input triggers the melee presentation")
	if effect != null:
		await effect.impact
		expect(effect.losses.get_child_count() == 1 and effect.losses.get_child(0).get_child(0).text == "未造成伤害",
			"A zero-damage hit shows no armor or health loss")
		expect(effect.retaliation_losses.visible and effect.retaliation_losses.get_child_count() == 1
			and effect.retaliation_losses.get_child(0).get_child(0).text.begins_with("护甲"),
			"A melee attack against a ranged defender still shows counter damage")
		await effect.finished
	view.queue_free()
	await process_frame

func check_strike_edges() -> void:
	# The suite also rejects engine-level errors during the deferred draw.
	# Exercise the last subpixel-wide frame independent of the host frame rate.
	var effect := preload("res://scripts/presentation/chess_impact.gd").new()
	root.add_child(effect)
	for style in ["melee", "ranged", "block"]:
		effect.setup(style,"",false)
		for heading in [Vector2.ZERO,Vector2(-15,17),Vector2.UP]:
			for t in [0.0,.35,.369999,.37]:
				effect.seek(t,Vector2(175,180),heading)
				await process_frame
			expect(effect.direction.is_normalized(), "Contact direction stays valid in " + style)
	effect.queue_free()
	await process_frame

func check_final_strikes() -> void:
	for scenario in ["victory", "defeat", "exchange", "spell", "minor", "fatigue"]:
		var battle = fixture()
		battle.board[4] = battle.board[1]
		battle.board[1] = {}
		battle.board[7] = battle.board[10]
		battle.board[10] = {}
		var lose: bool = scenario in ["defeat", "exchange", "fatigue"]
		var reduced: bool = scenario in ["exchange", "spell", "fatigue"]
		if scenario == "minor":
			battle.board[1] = battle.board[4]
			battle.board[4] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
		battle.board[4].armor = 0
		battle.board[4].hp = 8 if scenario in ["defeat", "fatigue"] else 1
		battle.board[7].armor = 0
		battle.board[7].hp = 1 if lose else 12
		battle.draw_count = 0
		if scenario == "spell":
			battle.hands[Chess.PLAYER] = ["ember_spell"]
		var view := ChessView.new()
		root.add_child(view)
		view.setup(battle, null, reduced)
		await process_frame
		await process_frame
		match scenario:
			"defeat":
				battle.turn = Chess.ENEMY
				expect(battle.move(4, 7, Chess.ENEMY), "The rival strikes the traveler.")
			"spell":
				expect(battle.play(0, 4, Chess.PLAYER, 7), "The caster deals the final blow.")
			"fatigue":
				battle.piles[Chess.PLAYER] = []
				battle._start_turn_with_armor_feedback(Chess.PLAYER)
			_:
				expect(battle.move(7, 4), "The traveler strikes the rival.")
		var expected := "" if scenario == "minor" else "defeat" if lose else "victory"
		var transaction: int = battle.run.data.transaction
		view.present_action()
		expect(battle.outcome == expected and view.is_action_playing() and view.menu.disabled
			and view.end_turn_button.disabled, "The board stays locked until the last pose: " + scenario)
		if scenario == "fatigue":
			expect(view.falls.has(7) and view.falls[7].ending == "defeat", "Fatigue gives a fallen commander the same farewell.")
			await create_timer(0.58).timeout
		elif view.attack_effect:
			var fx := view.attack_effect
			var primary := fx.counter if scenario == "exchange" else fx.strike
			expect(primary.ending == ("minor" if scenario == "minor" else expected)
				and fx.decisive == (scenario != "minor") and primary.quiet == reduced,
				"A counter-death and its verdict agree with the model: " + scenario)
			expect(scenario != "exchange" or fx.strike.ending == "minor", "A double loss shows a single verdict.")
			view.present_action()
			expect(view.attack_effect == fx, "Repeating presentation cannot restart a strike.")
			await fx.impact
			expect(view.is_action_playing() and fx.contacted, "Hit contact does not release the action lock.")
			await fx.finished
		else:
			expect(false, "Missing strike presentation: " + scenario)
		expect(not view.is_action_playing() and int(battle.run.data.transaction) == transaction
			and battle.outcome == expected, "One presentation has exactly one settlement: " + scenario)
		expect(view.stage.actors.has(7) == (not battle.board[7].is_empty())
			and view.stage.actors.has(4) == (not battle.board[4].is_empty()), "No defeated 3D figure remains: " + scenario)
		view.queue_free()
		await process_frame

func check_fatigue() -> void:
	var battle = fixture()
	battle.board[7] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.board[4] = battle._piece(battle.definition("foe:furnace"), Chess.ENEMY)
	battle.piles = [[], []]
	var hero: Dictionary = battle.commanders[Chess.PLAYER]
	var enemy: Dictionary = battle.commanders[Chess.ENEMY]
	var hero_hp: int = hero.hp
	var enemy_hp: int = enemy.hp
	var ivy_hp: int = battle.board[7].hp
	battle._draw(Chess.PLAYER)
	expect(battle.fatigue == [1, 0] and hero.hp == hero_hp and hero.armor == 0 and battle.board[7].hp == ivy_hp - 1,
		"First empty draw hits the entire team, shield first, without changing the opponent's fatigue")
	battle._draw(Chess.PLAYER)
	battle._draw(Chess.ENEMY)
	expect(battle.fatigue == [2, 1] and hero.hp == hero_hp - 2 and battle.board[7].hp == ivy_hp - 3
		and enemy.hp == enemy_hp and battle.board[4].armor == 0, "Fatigue increases separately and damages all living pieces")
	hero.hp = 2
	battle._draw(Chess.PLAYER)
	battle._check_outcome()
	expect(battle.outcome == "defeat" and battle.run.data.status == "failed", "Fatigue can defeat the commander before another action")

func ranged_threat_fixture(card_id: String) -> RefCounted:
	var battle = fixture()
	battle.commanders[Chess.ENEMY].hp = 3
	battle.commanders[Chess.ENEMY].armor = 0
	battle.board[7] = battle._piece(Cards.definition("lorne"), Chess.PLAYER)
	battle.board[6] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.board[6].hp = 1
	for square in [0, 2, 3, 5]:
		battle.board[square] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
		battle.board[square].move = 0
	battle.turn = Chess.ENEMY
	battle.hands[Chess.ENEMY] = [card_id]
	battle.mana_capacity[Chess.ENEMY] = 2
	battle.mana[Chess.ENEMY] = 2
	return battle

func check_enemy_strategy() -> void:
	var battle = ranged_threat_fixture("foe:boar")
	var board_before := JSON.stringify(battle.board)
	var run_before := JSON.stringify(battle.run.data)
	var save_before := FileAccess.get_file_as_string(battle.run.save_path)
	var action: Dictionary = battle._choose_enemy_action()
	expect(action.get("card_index") == 0 and action.get("target") == 4,
		"Enemy deploys into the firing lane instead of taking a kill")
	expect(JSON.stringify(battle.board) == board_before and JSON.stringify(battle.run.data) == run_before
		and FileAccess.get_file_as_string(battle.run.save_path) == save_before and battle.hands[Chess.ENEMY] == ["foe:boar"],
		"Trial actions leave the real board, cards, expedition and save untouched")
	battle.hands[Chess.PLAYER] = ["ember_spell", "blade", "pike"]
	battle.piles[Chess.PLAYER].reverse()
	expect(battle._choose_enemy_action() == action, "The same public position produces the same action with different hidden cards")
	battle.enemy_turn(true)
	expect(battle.turn == Chess.ENEMY and battle.hands[Chess.ENEMY].is_empty()
		and battle.board[4].get("side") == Chess.ENEMY and not battle.moves(7).has(1) and battle.board[6].hp == 1,
		"The enemy first uses its hand to block the lane and preserves its free board action")
	battle.enemy_turn()
	expect(battle.turn == Chess.PLAYER and not battle.moves(7).has(1),
		"The lane stays blocked when the full turn ends")

	battle = ranged_threat_fixture("brace")
	battle.enemy_turn(true)
	expect(battle.commanders[Chess.ENEMY].armor == 3 and battle.board[6].hp == 1
		and battle.moves(7).has(1) and battle.attack_power(battle.board[7]) == 2,
		"Enemy grants armor with a spell when it must survive an open firing lane")

	battle = fixture()
	battle.board[4] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.board[4].hp = 1
	battle.board[4].attack = 1
	battle.board[11] = battle.board[10]
	battle.board[10] = battle._piece(Cards.definition("lorne"), Chess.PLAYER)
	battle.commanders[Chess.ENEMY].hp = 2
	battle.commanders[Chess.ENEMY].armor = 0
	battle.hands[Chess.ENEMY] = []
	battle.turn = Chess.ENEMY
	battle.enemy_turn()
	expect(battle.board[4].get("name") == "精灵医师" and battle.board.find(battle.commanders[Chess.ENEMY]) != 4,
		"Commander declines the capture that would step into a lethal two-square attack")

	battle = fixture()
	battle.board[4] = battle.board[1]
	battle.board[1] = {}
	battle.board[7] = battle.board[10]
	battle.board[10] = {}
	battle.commanders[Chess.PLAYER].hp = 3
	battle.commanders[Chess.PLAYER].armor = 0
	battle.board[3] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.board[3].hp = 1
	battle.board[0] = battle._piece(battle.definition("foe:furnace"), Chess.ENEMY)
	battle.board[0].attack = 20
	battle.turn = Chess.ENEMY
	battle.enemy_turn()
	expect(battle.outcome == "defeat" and battle.board[7].get("leader", false) and battle.board[3].hp == 1,
		"Enemy takes the immediate commander win over a higher-damage attack on a partner")

func check_companion_recruitment() -> void:
	var run := Run.new()
	run.save_path = "user://test-companion-recruitment.json"
	run.new_run(41, "wayfarer")
	expect(not run.actor("lorne").joined and "lorne" in Cards.collection(run.data.actors, run.data)
		and Cards.valid_deck(run.card_deck(), run.data.actors, true, run.data),
		"The starter card is available before the companion joins the expedition")
	expect(not run.recruit_companion("lorne").ok and run.data.lamp_coins == 8, "Recruitment requires a post-battle shop")
	var cell: String = run.data.start
	run.data.battles = 1
	run.data.pending_victory = {"enemies": 1, "members": ["hero"], "revived": [], "relic": ""}
	run.open_battle_shop()
	run.data.tiles[cell].enemies = ["boar"]
	expect(not run.recruit_companion("lorne").ok, "Enemies block recruitment")
	run.data.tiles[cell].enemies.clear()
	run.data.lamp_coins = 5
	expect(not run.recruit_companion("lorne").ok and run.data.lamp_coins == 5, "Recruitment requires the full price")
	run.data.lamp_coins = 6
	expect(run.recruit_companion("lorne").ok and run.data.lamp_coins == 0 and "lorne" in Cards.collection(run.data.actors)
		and not run.recruit_companion("lorne").ok and run.card_deck().count("lorne") == 1,
		"Recruitment charges once and keeps the existing starter card without duplicating it")
	var saved := Run.new()
	saved.save_path = run.save_path
	expect(saved.load_game().ok and saved.actor("lorne").joined, "Paid recruitment survives loading")
	var base := Cards.definition("lorne")
	var deck: Array = saved.card_deck()
	saved.data.tiles[cell].enemies = ["boar"]
	saved.close_battle_shop()
	saved.data.erase("pending_victory")
	var battle := Chess.new()
	expect(battle.begin(saved, {"position": cell, "origin": cell, "npc": "", "ambush": false}, deck).ok,
		"Recruited cards enter a real battle")
	battle.board[9] = battle.board[10]
	battle.board[10] = {}
	battle.hands[Chess.PLAYER] = ["lorne"]
	battle.mana_capacity[Chess.PLAYER] = base.cost
	battle.mana[Chess.PLAYER] = base.cost
	expect(battle.play(0, 10) and battle.board[10].attack == base.attack and battle.board[10].hp == base.hp
		and battle._attack_range(battle.board[10]) == 2 and not battle.moves(10).has(1),
		"The recruited card deploys with its printed stats and two-square range")

func check_battle_income() -> void:
	for reward in [["furnace_elite", 8, 12], ["war_god", 16, 20]]:
		var battle = fixture(reward[0])
		var before: int = battle.run.data.lamp_coins
		battle._finish("victory")
		var coins: int = battle.run.data.pending_victory.coins
		expect(coins >= reward[1] and coins <= reward[2] and battle.run.data.lamp_coins == before + coins,
			"Victory pays its battle-tier coin reward and records it on the receipt")
		battle._finish("victory")
		expect(battle.run.data.lamp_coins == before + coins, "Reopening settlement does not pay twice")

func scroll_into_view(control: Control) -> void:
	var parent := control.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			parent.ensure_control_visible(control)
		parent = parent.get_parent()

func await_gate(game: Node) -> void:
	var deadline := Time.get_ticks_msec()+3800
	while game.stage_transition and Time.get_ticks_msec()<deadline:
		await process_frame
	expect(not game.stage_transition, "The battle gate releases input before the first turn")

func click(node: Button, point_in_button: Vector2 = Vector2(0.5, 0.5)) -> void:
	expect(node != null and not node.disabled, "Visible enabled button: " + (str(node.name) if node != null else "<missing>"))
	if node != null and not node.disabled:
		scroll_into_view(node)
		await process_frame
		var rect := node.get_global_rect()
		var point := rect.position + rect.size * point_in_button
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			root.push_input(event, true)
	await process_frame

func button_named(parent: Node, title: String) -> Button:
	for node in parent.find_children("*", "Button", true, false):
		if node.text == title and node.is_visible_in_tree():
			return node as Button
	return null

func inspect_card(editor: Control, card: Button) -> void:
	await click(card)
	await create_timer(0.32).timeout
	expect(editor.detail != null, "A single card click opens detail after the double-click window")
	if editor.detail != null and editor.detail.motion != null and editor.detail.motion.is_running():
		await editor.detail.motion.finished
	await process_frame

func close_card_detail(editor: Control) -> void:
	if editor.detail == null:
		return
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	if editor.detail != null:
		await create_timer(0.23).timeout
	expect(editor.detail == null, "Escape closes card detail")

func drag_card(card: Button, target: Control) -> void:
	scroll_into_view(target)
	await process_frame
	var from := card.get_global_rect().get_center()
	var to := target.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.position = from
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	root.push_input(press, true)
	var previous := from
	for point in [from + Vector2(24, 0), to]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.relative = point - previous
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		previous = point
	expect(root.gui_is_dragging(), "A card starts a native drag")
	var release := InputEventMouseButton.new()
	release.position = to
	release.button_index = MOUSE_BUTTON_LEFT
	root.push_input(release, true)
	await process_frame

func check_editor_draft() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	await process_frame
	game.sound.set_volume(0, false)
	game.run.save_path = "user://test-card-editor-draft.json"
	game._start_new(false)
	var gear_id: String = "gear:" + game.run.actor("hero").equipment.weapon
	var suffix := gear_id.replace(":", "_")
	expect(game.run.save_card_deck([gear_id]).ok, "An expedition accepts a one-card draft")
	game.run.data.lamp_coins = 0
	var cell: String = game.run.actor("hero").position
	game.run.data.tiles[cell].enemies = []
	game._deck_dialog()
	var editor = game.modal_layer.find_child("CardDeckEditor", true, false)
	editor.search.text = "巡路短刃"
	editor.search.text_changed.emit(editor.search.text)
	editor.reduce_motion = true
	await inspect_card(editor, editor.find_child("Collection_" + suffix, true, false))
	expect(editor.find_child("EnhanceDeckCard", true, false) == null and editor.detail.heading.text == "巡路短刃"
		and editor.deck == [gear_id] and editor.cost_bars[1].value == 1 and editor.selected == gear_id,
		"Inspecting gear shows its base name and leaves the card and deck intact")
	await close_card_detail(editor)
	await click(editor.find_child("Remove_" + suffix, true, false))
	expect(editor.deck.is_empty() and editor.cost_bars[1].value == 0 and not editor.done.disabled
		and editor.deck_title.has_focus() and "草稿" in editor.guidance.text,
		"An empty draft can be saved and focus goes to the list heading after removing its last row")
	await click(editor.done)
	expect(game.run.card_deck().is_empty(), "Saving through the ordinary editor persists the empty draft")

	game.run.grant_relic("mint_distillate", "hero", cell)
	game.run.data.tiles[cell].enemies = ["boar"]
	game._open_current_encounter(false)
	editor = game.modal_layer.find_child("CardDeckEditor", true, false)
	editor.reduce_motion = true
	await process_frame
	var preparation := editor.find_child("DeckPreparation", true, false) as OptionButton
	expect(preparation != null and editor.done.disabled and "3 张" in editor.guidance.text,
		"An encounter with an empty draft offers preparation and disables starting")
	if preparation != null:
		preparation.select(1)
		preparation.item_selected.emit(1)
		await inspect_card(editor, editor.find_child("Collection_mend_spell", true, false))
		await click(editor.add_button)
		expect(game.run.prepared_relic == "mint_distillate" and preparation.selected == 1
			and editor.done.disabled and "2 张" in editor.guidance.text and editor.cost_bars[0].value == 1,
			"Deck changes preserve the chosen preparation and count only cards toward the minimum and curve")
	game.queue_free()
	await process_frame

func check_editor_scroll() -> void:
	var run := Run.new()
	run.new_run(41, "wayfarer")
	for actor in run.data.actors.values():
		actor.joined = true
	for id in Cards.collectible_spells():
		run.data.card_copies[id] = 2
	var deck := Cards.collection(run.data.actors, run.data)
	deck.erase("mend_spell")
	var editor := DeckEditor.new()
	editor.size = Vector2(1020, 650)
	root.add_child(editor)
	editor.setup(run.data.actors, deck, false, "", run, "", true)
	await process_frame
	await process_frame
	editor.collection_scroll.scroll_vertical = 168
	editor.deck_scroll.scroll_vertical = 116
	await process_frame
	editor._open_detail(editor._tile("mend_spell"))
	await click(editor.add_button)
	expect(editor.deck.size() > 30 and editor.deck.count("mend_spell") == 1
		and editor.selected == "mend_spell" and editor.add_button.has_focus(),
		"A large deck can still receive cards and keeps focus on Add below the copy limit")
	expect(editor.collection_scroll.scroll_vertical == 168 and editor.deck_scroll.scroll_vertical == 116,
		"Adding to long lists preserves both independent scroll positions")
	editor.queue_free()
	await process_frame

func check_ui() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	await process_frame
	game.sound.set_volume(0, false)
	game.run.save_path = "user://test-card-chess-ui.json"
	game._start_new(false)
	game.run.unlock_spell("ice_spell")
	game.run.data.card_copies.ice_spell = 2
	game.run.data.card_copies.lantern_vigil = 1
	await process_frame
	await click(button_named(game.ui, "卡组"))
	var editor = game.modal_layer.find_child("CardDeckEditor", true, false)
	expect(editor != null and editor.grid.get_child_count() >= 9, "Map opens the full illustrated collection")
	if editor == null:
		game.queue_free()
		return
	var initial_deck: Array = editor.deck.duplicate()
	for keyword in ["近战", "远程", "法攻", "位移", "减速", "同列", "治疗"]:
		editor.search.text = keyword
		editor.search.text_changed.emit(keyword)
		var matches: Array = editor.grid.get_children()
		expect(not matches.is_empty(), "Find marked cards by " + keyword)
		for tile in matches:
			expect(keyword in tile.tooltip_text and tile.find_child("CardTag", true, false) != null
				and tile.find_child("CardEffect", true, false) != null, "Display matched type and effect " + keyword)
	editor.search.clear()
	editor.search.text_changed.emit("")
	await click(editor.sort_order)
	var costs: Array = editor.grid.get_children().map(func(tile):
		return Cards.owned_definition(tile.card_id, game.run.data).cost)
	var by_cost := costs.duplicate()
	by_cost.sort()
	expect(costs == by_cost and costs.size() == editor.available.size(), "Sort the full collection by cost")
	await click(editor.available_only)
	var free_copies: Array = editor.available.filter(func(id):
		return initial_deck.count(id) < Cards.limit(id, game.run.data))
	expect(not free_copies.is_empty() and editor.grid.get_child_count() == free_copies.size()
		and editor.grid.get_children().all(func(tile): return tile.card_id in free_copies),
		"Show only cards with room for another copy")
	await click(editor.find_child("ClearCardFilters", true, false))
	expect(not editor.available_only.button_pressed and not editor.sort_order.button_pressed,
		"Clearing filters restores the collection order and exhausted cards")
	var original_rng: int = game.run.rng.state
	var before_trial: int = game.run.data.transaction
	await click(editor.practice)
	var trial = editor.get_node_or_null("CardOpening")
	expect(trial != null and trial.trial and trial.amount == 3, "Trial deals a three-card opening hand")
	if trial != null:
		await click(trial.again)
		await click(trial.leave)
	expect(not editor.has_node("CardOpening") and game.run.rng.state == original_rng
		and game.run.data.transaction == before_trial and editor.deck == initial_deck
		and game.run.card_deck() == initial_deck, "Repeat draws preserve the real deck, save and RNG")
	await click(editor.type_buttons["weapon"])
	expect(editor.grid.get_child_count() > 0 and editor.grid.get_children().all(func(tile):
		return Cards.owned_definition(tile.card_id, game.run.data).kind == "weapon"),
		"The weapon filter shows the weapons in the collection")
	await click(editor.type_buttons["all"])
	expect(editor.cost_bars.map(func(bar): return int(bar.value)) == [6, 4, 3, 3, 0, 2, 1, 1, 0, 0]
		and editor.cost_bars.all(func(bar): return bar.max_value == 6),
		"The deck chart plots the reviewed twenty-card cost curve")
	var displayed_costs: Array[int] = []
	for row in editor.slots.get_children():
		displayed_costs.append(int(row.find_child("CardCost", true, false).get_child(0).text))
	var sorted_costs := displayed_costs.duplicate()
	sorted_costs.sort()
	expect(displayed_costs == sorted_costs and displayed_costs.size() == initial_deck.size(),
		"Deck rows sort the entire starter deck by cost")
	expect(editor.cost_buttons.size() == 11 and editor.cost_buttons.back().text == "10+"
		and editor.cost_bars.size() == 10 and editor._cost_bucket(11) == 10,
		"All and ten cost slots match the ten chart buckets, with 10+ grouping higher costs")
	for cost in range(1, 11):
		await click(editor.cost_buttons[cost])
		var cards: Array[Node] = editor.grid.get_children()
		var matching: int = editor.available.filter(func(id):
			return Cards.owned_definition(id, game.run.data).cost == cost).size()
		expect(cards.size() == matching and cards.all(func(button): return ("%d 费" % cost) in button.accessibility_name),
			"Clicking cost %d shows the owned cards at that cost" % cost)
	await click(editor.cost_buttons[8])
	await inspect_card(editor, editor.find_child("Collection_lantern_vigil", true, false))
	await click(editor.add_button)
	expect(editor.deck.count("lantern_vigil") == 1 and editor.cost_bars[7].value == 2,
		"Adding the displayed eight-cost card updates its chart bar")
	await close_card_detail(editor)
	await click(editor.find_child("Remove_lantern_vigil", true, false))
	expect(editor.deck == initial_deck and editor.cost_bars[7].value == 1, "Removing the added card restores its chart bar")
	await click(editor.find_child("ClearCardFilters", true, false))
	editor.search.text = "选一枚受伤的友方棋子，回复 2 点生命"
	editor.search.text_changed.emit(editor.search.text)
	expect(editor.grid.get_child_count() == 1 and editor.selected == "mend_spell", "Search finds the starter healing card by effect")
	editor.search.clear()
	editor.search.text_changed.emit("")
	expect(editor.search.get_parent().get_child_count() == 2
		and editor.find_child("ElementIcon", true, false) == null, "Collection cards and search have no element controls")
	await click(editor.type_buttons["spell"])
	await click(editor.cost_buttons[1])
	editor.search.text = "选一枚受伤的友方棋子，回复 2 点生命"
	editor.search.text_changed.emit(editor.search.text)
	expect(editor.selected == "mend_spell" and editor.grid.get_child_count() == 1,
		"Type, cost, and text filters intersect")
	await click(editor.cost_buttons[2])
	expect(editor.empty_collection.visible and editor.selected.is_empty()
		and editor.deck == initial_deck and editor.cost_bars[0].value == 6,
		"No matching cards clears the selection without touching the deck")
	await click(editor.find_child("ClearCardFilters", true, false))
	expect(editor.search.text.is_empty() and editor.kind == "all"
		and editor.cost_buttons[0].button_pressed and editor.grid.get_child_count() == editor.available.size(),
		"Clear restores the type, cost, and search defaults")
	editor.search.text = "冰针"
	editor.search.text_changed.emit(editor.search.text)
	await process_frame
	var ice := editor.find_child("Collection_ice_spell", true, false) as Button
	await inspect_card(editor, ice)
	expect(editor.deck == initial_deck and editor.detail != null and editor.detail_id == "ice_spell"
		and "1 费，已入组 0 张，上限 2 张" in ice.accessibility_name,
		"Single click shows the correct card without editing the draft")
	await close_card_detail(editor)
	expect(ice.has_focus(), "Dismissing detail restores focus to the card")
	await click(ice)
	await click(ice)
	expect(editor.detail == null and editor.deck.count("ice_spell") == 1
		and editor.find_child("DeckCardTransfer", true, false) != null,
		"Double-clicking a collection card adds one with a transfer effect and does not open detail")
	var ice_row := editor._deck_card("ice_spell") as Button
	await inspect_card(editor, ice_row)
	expect(editor.detail != null and editor.detail_source == ice_row and editor.deck.count("ice_spell") == 1,
		"Single-clicking the deck row also opens detail")
	await close_card_detail(editor)
	await click(ice_row)
	await click(ice_row)
	expect(editor.detail == null and editor.deck == initial_deck and editor._deck_card("ice_spell") == null,
		"Double-clicking a deck row moves one copy out and removes its last row")
	await drag_card(ice, editor.search)
	expect(editor.deck == initial_deck and editor.error.visible and editor.search.text == "冰针",
		"Dropping outside the list leaves the deck and search intact")
	await drag_card(ice, editor.find_child("Remove_brace", true, false))
	expect(editor.deck.count("ice_spell") == 1 and editor.cost_bars[0].value == 7
		and not editor.error.visible and "已入组 1 张" in ice.accessibility_name,
		"Dropping onto a deck row updates the card, deck, and distribution together")
	await inspect_card(editor, ice)
	await click(editor.find_child("AddDeckCard", true, false))
	var capped := editor.find_child("AddDeckCard", true, false) as Button
	expect(editor.total.text == "22 张" and capped != null and capped.disabled and editor.remove_button.has_focus(),
		"The detail adds a card and moves focus to Remove at the same-name limit")
	await close_card_detail(editor)
	await drag_card(ice, editor.deck_scroll)
	expect(editor.deck.count("ice_spell") == 2 and "同名上限" in editor.error.text,
		"Dragging onto the list also enforces the per-card limit and explains the rejection")
	await click(ice)
	await click(ice)
	expect(editor.deck.count("ice_spell") == 2 and editor.detail == null and "同名上限" in editor.error.text,
		"Double-click also enforces the same-name limit")
	ice_row = editor._deck_card("ice_spell")
	await drag_card(ice_row, editor.search)
	expect(editor.deck.count("ice_spell") == 2, "Dragging out of the editor without reaching the collection cancels removal")
	await drag_card(ice_row, ice)
	expect(editor.deck.count("ice_spell") == 1 and editor.cost_bars[0].value == 7
		and editor.selected == "ice_spell" and editor.search.text == "冰针" and editor._deck_card("ice_spell") == ice_row,
		"Dragging back to a collection card removes one copy and preserves the same row and filters")
	await click(editor.find_child("ConfirmCardDeck", true, false))
	var saved := Run.new()
	expect(saved.load_game(game.run.save_path).ok and saved.card_deck().size() == 21 and saved.card_deck().count("ice_spell") == 1,
		"The edited deck persists in the expedition save")
	var cell: String = game.run.actor("hero").position
	game.run.data.tiles[cell].enemies = ["boar"]
	game._open_current_encounter(false)
	await process_frame
	var start := game.modal_layer.find_child("ConfirmCardDeck", true, false) as Button
	await click(start)
	await await_gate(game)
	var view = game.ui.find_child("ChessBattle", true, false)
	expect(view != null and view.is_visible_in_tree(), "Normal encounter shows the chess board")
	if view != null:
		expect(root.get_visible_rect().encloses(view.get_global_rect()) and view.cells.size() == 12 and view.hand_buttons.size() == 3,
			"Board fits the viewport with twelve squares and a three-card opening hand")
		expect(game.combat.piles[Chess.PLAYER].size() == 18 and game.combat.piles[Chess.ENEMY].size() == 9,
			"The battle uses the saved twenty-one-card deck and the usual twelve enemy cards")
		expect(view.enemy_cards.text == "手牌 3\n牌库 9" and view.enemy_mana_ratio.text == "1/1"
			and view.enemy_deck_back.visible, "The rail shows the opponent's opening resources without showing card faces")
		var grid := view.find_child("ChessGrid", true, false) as GridContainer
		expect(grid != null and grid.columns == Chess.COLS and grid.get_child_count() == view.cells.size(),
			"The chess grid contains only the twelve squares")
		var grid_rect := grid.get_global_rect()
		var view_rect: Rect2 = view.get_global_rect()
		var rail := view.find_child("ChessMana", true, false) as Control
		expect(is_equal_approx(grid_rect.position.x - view.card_history.get_global_rect().end.x, 19.0+view.stage.SIDE)
			and rail != null and rail.get_global_rect().position.x > grid_rect.end.x
			and is_equal_approx(rail.get_global_rect().end.x, view_rect.end.x - 15.0),
			"The board expands up to its right-side mana column")
		var board_labels: Array[Node] = view.find_children("*", "Label", true, false)
		expect(not board_labels.any(func(label): return label.text in ["左路", "中路", "右路", "敌方\n后排", "敌方\n前排",
			"己方\n前排", "己方\n后排", "共鸣遗器", "战斗记录"]), "Board headings and the sidebar are absent")
		var menu := view.find_child("ChessMainMenu", true, false) as Button
		var retreat_rect: Rect2 = view.retreat.get_global_rect()
		var menu_rect := menu.get_global_rect() if menu != null else Rect2()
		var menu_top_right := Vector2(menu_rect.end.x, menu_rect.position.y)
		var view_top_right := Vector2(view_rect.end.x, view_rect.position.y)
		expect(menu != null and menu_top_right.distance_to(view_top_right) <= 22
			and retreat_rect.size == Vector2(48, 40) and menu_rect.size == Vector2(48, 40)
			and is_equal_approx(menu_rect.position.y, retreat_rect.position.y)
			and is_equal_approx(menu_rect.position.x - retreat_rect.end.x, 4.0),
			"Retreat and Main Menu sit side by side in a compact top-right row")
		expect(menu != null and menu.text.is_empty() and menu.accessibility_name == "主菜单"
			and menu.icon != null and menu.icon.resource_path.ends_with("/story-main-menu.svg")
			and view.retreat.text.is_empty() and view.retreat.accessibility_name == "撤退"
			and view.retreat.icon != null and view.retreat.icon.resource_path.ends_with("/chess-retreat.svg"),
			"The navigation buttons show only their icons and expose accessible names")
		for square in [1, 10]:
			var tile: Button = view.cells[square]
			var labels := tile.find_children("*", "Label", true, false)
			var textures := tile.find_children("*", "TextureRect", true, false)
			expect(not labels.any(func(label): return "主战者" in label.text),
				"Commander square %d omits the visible role label" % square)
			var has_crown := textures.any(func(rect):
				return rect.is_visible_in_tree() and rect.texture != null and rect.texture.resource_path.ends_with("/crown-badge.svg"))
			expect(has_crown, "Commander square %d still shows its crown" % square)
			expect("主战者" in tile.accessibility_name, "Commander square %d announces the role to screen readers" % square)
		await click(view.retreat)
		await click(button_named(game.modal_layer, "取消，继续远征"))
		await click(view.find_child("ChessSquare10", true, false))
		await click(view.find_child("ChessSquare7", true, false))
		if view.movement_effect != null:
			await view.movement_effect.finished
		expect(game.combat.turn == Chess.PLAYER and not game.combat.can_move_piece()
			and not view.end_turn_button.disabled, "A mouse move spends the board action and leaves End Turn available")
		game.combat.piles[Chess.PLAYER][0] = "ward"
		game.combat.hands[Chess.ENEMY] = []
		await click(view.end_turn_button)
		expect(view.end_turn_button.disabled and view.end_turn_button.text == "敌方回合", "End Turn hands off to the enemy")
		game.battle_timer = 0.0
		await process_frame
		await process_frame
		expect(game.combat.turn == Chess.ENEMY and game.combat.board_action_used[Chess.ENEMY]
			and view.turn_banner_text.text == "敌方回合" and not game.combat.last_enemy_action.is_empty(),
			"The enemy resolves its action before the player gets another turn")
		if view.movement_effect != null:
			await view.movement_effect.finished
		elif view.attack_effect != null:
			await view.attack_effect.finished
		game.battle_timer = 0.0
		await process_frame
		await process_frame
		expect(game.combat.round_number == 2 and view.hand_buttons.size() == 4, "Enemy responds once and the next card animates into the hand")
		await create_timer(view.DRAW_DURATION+0.06).timeout
		await click(view.hand_buttons[-1])
		expect(view.selected_card == 3,
			"Clicking the drawn card raises it")
		expect(is_zero_approx(view.hand_buttons[-1].rotation)
			and view.hand_buttons[-1].position.y < view.hand_buttons[0].position.y,
			"The selected hand card straightens and rises above the fan")
		await click(menu)
		await click(button_named(game.modal_layer, "确认"))
		game._continue_run(false)
		expect(game.modal_layer.find_child("CardDeckEditor", true, false) != null and not game.run.data.pending_battle.is_empty(),
			"Continuing resumes the saved encounter before the board")
	game.queue_free()
	await process_frame

func check_card_marks() -> void:
	var battle = fixture()
	var definitions: Array[Dictionary] = []
	for id in Cards.ACTIONS.keys() + Cards.COLLECTION_CARDS.keys() + Cards.SUPPORT.keys() + Cards.Catalog.COMPANIONS.keys() + ["coat"]:
		definitions.append(Cards.definition(id))
	for id in Gear.DATA:
		for quality in Gear.QUALITIES:
			definitions.append(Gear.card({"definition_id": id, "quality": quality}))
	for id in Chess.ENEMY_SUPPORT_COSTS:
		definitions.append(battle.definition("foe:" + id))
	var font := Theme.new()
	preload("res://scripts/presentation/lettering.gd").install(font)
	for card in definitions:
		var caption := Marks.summary(card)
		var detail := Marks.tooltip(card)
		expect(not Marks.role(card).is_empty() and not Marks.effect(card).is_empty()
			and caption in detail and card.trait in detail, "Mark and explain " + card.name)
		if card.kind == "partner":
			expect(Marks.role(card) == Cards.attack_type(card) and Marks.scope(card) == "%d格" % battle.reach_pattern(card).attack,
				"Partner attack delivery and actual range " + card.name)
		elif card.kind == "weapon":
			expect(Marks.role(card) == Cards.attack_type(card) and ("+%d" % card.attack) in caption,
				"Weapon eligibility and bonus " + card.name)
		elif card.has("damage"):
			expect(("伤害%d" % card.damage) in caption and Marks.scope(card) == "%d格" % card.get("cast_range", 2)
				and ("减速" in caption) == card.get("slow", false), "Spell damage and targeting " + card.name)
		else:
			expect(Marks.role(card) not in ["近战", "远程", "法攻"], "Support has no invented attack type " + card.name)
		for line in [Marks.effect(card), Marks.condition(card)]:
			var width := font.default_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			expect(width <= ChessView.HAND_CARD_WIDTH - 16, "%s fits the hand at %.1f px" % [line, width])
	for id in ["ward", "windbreak", "deepwater_refuge", "camp_spring", "cup_card", "tailwind_spell"]:
		var card := Cards.definition(id)
		expect(Marks.summary(card) == Marks.summary(battle.definition("temp:" + id)), "Temporary card keeps its marks " + id)
	expect(Marks.scope(Cards.definition("ward")) == "同列" and Marks.scope(Cards.definition("windbreak")) == "同排",
		"Rows and columns are distinct")
	var coat := Gear.card({"definition_id":"ember_warden_armor","quality":"common"})
	var charm := Gear.card({"definition_id":"lamp_charm","quality":"legendary"})
	expect("可致死" in Marks.condition(coat) and "减伤1" in Marks.effect(coat), "Risk and mitigation are both visible")
	expect("首装" in Marks.condition(charm) and "甲+1" in Marks.condition(charm) and "回血1" in Marks.condition(charm),
		"First equip benefits use the actual quality")

func check_hand_layout() -> void:
	var battle = fixture()
	var starter_deck: Array = battle.run.card_deck()
	var large_hand := starter_deck + starter_deck + ["ember_spell", "mend_spell"]
	battle.hands[Chess.PLAYER] = large_hand
	battle.draw_count = 0
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	var hand_bounds := Rect2(Vector2.ZERO, view.hand.size).grow(0.1)
	var all_inside := true
	for button in view.hand_buttons:
		var card_transform := view.hand.get_global_transform().affine_inverse() * button.get_global_transform()
		for corner in [Vector2.ZERO, Vector2(button.size.x, 0), button.size, Vector2(0, button.size.y)]:
			all_inside = all_inside and hand_bounds.has_point(card_transform * corner)
	expect(view.hand_buttons.size() == large_hand.size() and all_inside, "A large hand fits inside its panel")
	expect(view.hand_buttons.all(func(button): return is_equal_approx(button.size.aspect(), 5.0 / 7.0)),
		"Every hand card has a five-by-seven portrait aspect ratio")
	view._hover_card(0)
	expect(view.hand_buttons[0].z_index > view.hand_buttons[-1].z_index,
		"A raised card appears above the entire large hand")
	view.queue_free()
	await process_frame

func check_mana_display() -> void:
	var battle = fixture()
	battle.hands[Chess.PLAYER] = ["ember_spell", "pike", "temp:mend_spell"]
	battle.draw_count = 0
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	var bottom := view.mana_crystals[0]
	var bottom_y := bottom.global_position.y
	var ratio_y := view.mana_ratio.global_position.y
	expect(view.mana_row.get_child_count() == 1 and view.mana_ratio.text == "1/1"
		and bottom.get_global_rect().end.y <= ratio_y, "The first turn has one crystal and the ratio below it")
	expect(view.end_turn_button.get_global_rect().position.y >= view.mana_ratio.get_global_rect().end.y,
		"End Turn sits at the bottom of the rail below the player's mana")
	var pike := view.hand_buttons[1]
	var type := pike.find_child("AttackType", true, false) as PanelContainer
	expect(type != null and type.get_child(0).text == "近战", "The pike hand card displays a melee tag despite its reach")
	var badge := pike.find_child("ManaCost", true, false) as TextureRect
	expect(badge != null and badge.get_child(0).text == "2"
		and badge.position.x < pike.size.x * 0.5 and badge.position.y < pike.size.y * 0.5,
		"Hand cards show their cost in the top left")
	await click(pike)
	expect(view.selected_card == -1 and "法力不足" in view.hand_status.text, "Clicking an unaffordable card explains the shortfall")
	battle.mana_capacity[Chess.PLAYER] = 3
	battle.mana[Chess.PLAYER] = 1
	battle.hands[Chess.ENEMY] = ["brace"]
	battle.piles[Chess.ENEMY] = []
	battle.mana_capacity[Chess.ENEMY] = 2
	battle.mana[Chess.ENEMY] = 0
	view.render()
	await process_frame
	await process_frame
	expect(view.mana_row.get_child_count() == 3 and view.mana_ratio.text == "1/3"
		and is_equal_approx(bottom.global_position.y, bottom_y)
		and is_equal_approx(view.mana_ratio.global_position.y, ratio_y)
		and view.mana_crystals[2].global_position.y < view.mana_crystals[1].global_position.y
		and view.mana_crystals[1].global_position.y < bottom_y
		and bottom.self_modulate == Color.WHITE and view.mana_crystals[2].self_modulate != Color.WHITE,
		"Crystals grow upwards from a fixed baseline, with spent crystals dimmed")
	expect(view.enemy_cards.text == "手牌 1\n牌库 0" and view.enemy_mana_ratio.text == "0/2"
		and not view.enemy_deck_back.visible, "Enemy resources update separately and an exhausted deck loses its card back")
	view.queue_free()
	await process_frame

func check_card_history() -> void:
	var battle = fixture()
	battle.draw_count = 0
	battle.hands[Chess.PLAYER] = ["ward"]
	battle.mana[Chess.PLAYER] = 2
	battle.mana_capacity[Chess.PLAYER] = 10
	battle.board[7] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await click(view.hand_buttons[0])
	await click(view.cells[10])
	var first: Dictionary = battle.played_cards[0]
	expect(first.side == Chess.PLAYER and first.effects.size() == 2
		and first.effects[0].square == 10 and first.effects[1].square == 7
		and first.effects.all(func(effect): return effect.summary == "护甲 +2"),
		"A real player area card records both affected pieces and their actual armor gain")
	if view.stat_gain_effect != null:
		await view.stat_gain_effect.released
	var history := view.card_history
	var entry := history.rows.get_child(0) as Button
	expect(history.shown_count == 1 and entry.accessibility_name == "列阵" and entry.text.is_empty()
		and view.reveal_card == null, "A player card adds an icon-only entry without a central reveal")
	expect(is_equal_approx(history.size.x, 44.0) and history.get_global_rect().end.x < view.cells[0].global_position.x
		and view.mana_crystals.size() == 10, "History is a narrow rail immediately left of the board")
	await move_mouse(entry.get_global_rect().get_center())
	var description := "\n".join(History._detail_lines(battle.battle_history.back()))
	expect(history.popover.visible and history._shade.visible and history._marks.visible
		and "回合" not in description and description.count("护甲 +2") == 2, "Hover shows a grayscale board and per-target results")
	await move_mouse(history.popover.get_global_rect().get_center())
	await create_timer(0.20).timeout
	expect(history.popover.visible, "The details stay open when the pointer enters their panel")
	await click(entry)
	var extra_entries := ceili(history.scroll.size.y / History.ENTRY_SIZE) + 5
	for index in extra_entries:
		battle.mana[Chess.PLAYER] = 1
		battle.hands[Chess.PLAYER] = ["brace"]
		battle.play(0, 10)
	view.render()
	await move_mouse(view.cells[11].get_global_rect().get_center())
	await create_timer(0.20).timeout
	expect(history.popover.visible and history.rows.get_child(0) == entry,
		"Reading a fixed record keeps its position when more actions arrive")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	await process_frame
	await process_frame
	expect(not history.popover.visible and not history._shade.visible, "Escape restores the board")
	expect(history.shown_count == extra_entries + 1 and history.rows.get_child(extra_entries) == entry,
		"New actions move ahead of older entries")
	var wheel := InputEventMouseButton.new()
	wheel.position = history.scroll.get_global_rect().get_center()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.factor = 1.0
	await move_mouse(wheel.position)
	root.push_input(wheel, true)
	await process_frame
	expect(history.scroll.scroll_vertical > 0, "The mouse wheel scrolls the full history")
	view.queue_free()
	await process_frame

func check_deck_draw() -> void:
	var battle = fixture()
	battle.hands[Chess.PLAYER] = ["brace", "ward", "ember_spell"]
	battle.piles[Chess.PLAYER] = ["mend_spell"]
	battle.draw_count = 0
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	var top := view.deck_layers[0]
	expect(top.visible and top.global_position.x >= view.hand.get_global_rect().end.x
		and not view.deck_layers[1].visible and view.pile.text == "牌库 1 张",
		"The last card sits in the right-hand deck")
	var first_position := view.hand_buttons[0].position
	battle._draw(Chess.PLAYER)
	view.render()
	var drawn := view.hand_buttons[-1]
	expect(view.pile.text == "牌库 1 张" and view.hand_label.text == "手牌  3 张" and drawn.disabled,
		"A queued draw keeps the displayed counts and cannot be selected")
	var saw_lift := false
	var saw_departure := false
	var saw_reveal := false
	var saw_fan_expand := false
	var timeout := Time.get_ticks_msec() + 2000
	while drawn.disabled and Time.get_ticks_msec() < timeout:
		await process_frame
		var leaf = view.flight_table.leaves.get(3)
		if leaf == null or not drawn.disabled or not leaf.root.visible:
			continue
		if not leaf.showing_front and view.pile.text == "牌库 1 张":
			var center: Vector2 = view.flight_table.global_position + leaf.center
			saw_lift = saw_lift or center.distance_to(top.get_global_rect().get_center()) < 15.0
		if not leaf.showing_front and view.pile.text.begins_with("牌库 0 张"):
			saw_departure = saw_departure or view.empty_deck.visible and not top.visible
		if leaf.showing_front and leaf.mesh.get_child_count() == 2:
			saw_reveal = true
			saw_fan_expand = saw_fan_expand or not view.hand_buttons[0].position.is_equal_approx(first_position)
	expect(saw_lift and saw_departure and saw_reveal and saw_fan_expand,
		"The card lifts from the deck, decrements it, flips, and makes space in the hand")
	expect(view.animating.is_empty() and view.flight_table.leaves.is_empty() and drawn.visible
		and view.hand_label.text == "手牌  4 张" and drawn.scale.is_equal_approx(Vector2.ONE),
		"The last draw settles and increases the hand count")
	await click(drawn)
	expect(view.selected_card == 3, "The drawn card becomes selectable after landing")
	view.queue_free()
	await process_frame

func check_board_badges() -> void:
	var battle = fixture()
	battle.board[11] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	var flush := true
	for square in view.cells.size():
		var rect := view.cells[square].get_global_rect()
		if square % Chess.COLS < Chess.COLS - 1:
			flush = flush and is_equal_approx(rect.end.x, view.cells[square + 1].get_global_rect().position.x)
		if square + Chess.COLS < view.cells.size():
			flush = flush and is_equal_approx(rect.end.y, view.cells[square + Chess.COLS].get_global_rect().position.y)
	expect(flush, "All twelve square buttons share edges with their neighbors")
	for square in [1, 10, 11]:
		var tile := view.cells[square]
		var unit: Dictionary = battle.board[square]
		var rect := tile.get_global_rect()
		for stat in [["Attack", battle.attack_power(unit), Vector2(-1, 1)],
				["Health", unit.hp, Vector2(1, 1)], ["Armor", unit.armor, Vector2(1, -1)]]:
			var badge := tile.get_node_or_null(stat[0]) as TextureRect
			var number := badge.get_child(0) as Label if badge != null else null
			var badge_rect := badge.get_global_rect() if badge != null else Rect2()
			var quadrant := (badge_rect.get_center() - rect.get_center()).sign()
			expect(number != null and number.text == str(stat[1]) and badge.texture != null
				and rect.grow(-1).encloses(badge_rect) and quadrant == stat[2],
				"%s shows the correct %s badge fully inside its corner" % [unit.name, stat[0]])
	var left := view.cells[10]
	var right := view.cells[11]
	for square in [10, 11]:
		var tile := view.cells[square]
		var tag := tile.get_node("AttackType") as PanelContainer
		expect(tag.get_child(0).text == ("近战" if square == 10 else "远程")
			and tile.get_node("Armor").get_global_rect().end.y <= tag.get_global_rect().position.y
			and tag.get_global_rect().end.y <= tile.get_node("Health").get_global_rect().position.y,
			"The type tag fits between the armor and health badges")
	var slot := right.get_node("PieceFace/EquipmentSlots/weapon")
	var empty_weapon := slot.find_children("*", "TextureRect", true, false)[0] as TextureRect
	expect(empty_weapon.texture.resource_path.ends_with("/chess-bow.svg"), "Ivy's empty weapon slot shows a bow")
	var health := left.get_node("Health") as TextureRect
	await click(left, (health.get_global_rect().get_center() - left.global_position) / left.size)
	expect(view.selected_square == 10, "Clicking the health badge selects its unit")
	var armor := right.get_node("Armor") as TextureRect
	await click(right, (armor.get_global_rect().get_center() - right.global_position) / right.size)
	expect(view.selected_square == 11, "Clicking the adjacent armor badge selects the neighboring unit")
	battle.board[11].hp -= 1
	battle.board[11].armor = 0
	view.render()
	expect(right.get_node("Health").get_child(0).text == str(battle.board[11].hp)
		and right.get_node("Armor").get_child(0).text == "0", "Re-rendering shows the latest health and armor")
	battle.hands[Chess.PLAYER] = ["brace"]
	view.render()
	await click(view.hand_buttons[0])
	expect(view._legal().has(10) and view.find_child("CastChessSpell", true, false) == null,
		"Defense cards target a piece directly")
	var armor_before: int = battle.board[10].armor
	await click(left)
	expect(battle.board[10].armor == armor_before + 3 and battle.hands[Chess.PLAYER].is_empty(),
		"Clicking the target applies the defense card")
	if view.stat_gain_effect != null:
		await view.stat_gain_effect.released
	expect(battle.can_move_piece() and not view.end_turn_button.disabled, "Playing a card leaves the board action and End Turn available")
	await click(view.end_turn_button)
	expect(battle.turn == Chess.ENEMY and view.end_turn_button.disabled, "The player can end even with legal moves")
	expect(view.find_child("ElementIcon", true, false) == null
		and view.cells.all(func(tile): return "属性" not in tile.accessibility_name),
		"The board and its accessible labels present both sides without element badges")
	view.queue_free()
	await process_frame

func _detail_text(view: Node) -> String:
	var parts: Array[String] = []
	if view.hover_detail_body != null:
		for node in view.hover_detail_body.find_children("*", "Label", true, false):
			parts.append(node.text)
	return "\n".join(parts)

func move_mouse(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event, true)
	await process_frame
	await process_frame

func check_target_arrow() -> void:
	var battle = fixture()
	battle.board[3] = battle.board[10]
	battle.board[10] = {}
	battle.board[4] = battle._piece(battle.definition("foe:boar"), Chess.ENEMY)
	battle.board[5] = battle._piece(battle.definition("foe:archer"), Chess.ENEMY)
	battle.hands[Chess.PLAYER] = ["ember_spell", "tailwind_spell"]
	battle.mana[Chess.PLAYER] = 2
	battle.draw_count = 0
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	var arrow := view.aim_arrow
	var attack_tile := view.cells[4]
	var portrait := attack_tile.get_node("PieceFace/Identity/Portrait") as Control
	var attack_point := portrait.get_global_transform_with_canvas() * (portrait.size * 0.5)
	await move_mouse(attack_point)
	expect(view.hover_detail.visible and view.detail_index == 4 and not arrow.visible,
		"Hovering an enemy without a source opens its unit details")
	view.cells[3].pressed.emit()
	await move_mouse(attack_point)
	await create_timer(0.09).timeout
	expect(arrow.visible and arrow.valid and arrow.color == ChessView.AIM_TINTS.attack
		and arrow.shape == ChessView.TargetArrow.Shape.ATTACK
		and arrow.tip.is_equal_approx(arrow.rect_in_layer(attack_tile).get_center())
		and not view.hover_detail.visible and battle.can_move_piece(),
		"A selected piece previews a legal attack without opening enemy details or committing the attack")
	var clear_attack := InputEventKey.new()
	clear_attack.keycode = KEY_ESCAPE
	clear_attack.pressed = true
	root.push_input(clear_attack, true)
	await process_frame
	await process_frame
	expect(view.selected_square == -1 and not arrow.visible and view.hover_detail.visible and view.detail_index == 4,
		"Canceling restores the hovered enemy details without needing another mouse movement")

	view.cells[3].pressed.emit()
	var empty_tile := view.cells[6]
	var empty_center := empty_tile.get_global_transform_with_canvas() * (empty_tile.size * 0.5)
	await move_mouse(empty_center + Vector2(12, 9))
	await create_timer(0.09).timeout
	expect(arrow.visible and arrow.valid and arrow.color == ChessView.AIM_TINTS.move
		and arrow.shape == ChessView.TargetArrow.Shape.MOVE
		and arrow.tip.is_equal_approx(arrow.rect_in_layer(empty_tile).get_center()),
		"The legal movement arrow follows the pointer and settles at the center of the target cell")
	await move_mouse(Vector2(1, 1))
	expect(not arrow.visible and view.selected_square == 3 and battle.can_move_piece(),
		"Leaving the board hides the arrow while preserving the source and action")
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.pressed = true
	root.push_input(key, true)
	empty_tile.grab_focus()
	await process_frame
	await process_frame
	expect(arrow.visible and arrow.valid and arrow.tip.is_equal_approx(arrow.rect_in_layer(empty_tile).get_center()),
		"Keyboard focus previews a legal target even when the pointer is outside")
	key = InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key, true)
	expect(view.selected_square == -1 and not arrow.visible and battle.can_move_piece(), "Escape cancels without moving")

	view.cells[3].pressed.emit()
	view.hand_buttons[0].pressed.emit()
	var enemy := view.cells[5]
	var blocked_point := enemy.get_global_transform_with_canvas() * (enemy.size * Vector2(0.62, 0.43))
	await move_mouse(blocked_point)
	expect(arrow.visible and not arrow.valid and view.hand_status.text == "路径被棋子挡住",
		"An obstructed spell route shows the invalid arrow and explains the blocker")
	enemy.pressed.emit()
	expect(view.selected_card == 0 and battle.played_cards.is_empty() and battle.mana[Chess.PLAYER] == 2,
		"Clicking a blocked target keeps the selected spell and resources")
	var right := InputEventMouseButton.new()
	right.position = blocked_point
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	root.push_input(right, true)
	expect(view.selected_card == -1 and view.selected_square == -1 and not arrow.visible, "Right click cancels the spell")

	view.cells[3].pressed.emit()
	view.hand_buttons[1].pressed.emit()
	empty_tile.pressed.emit()
	expect(arrow.confirming and view.movement_effect != null and battle.board[6].leader and battle.can_move_piece(),
		"Spell relocation plays while the confirmation arrow recedes and consumes only mana")
	if view.movement_effect != null:
		await view.movement_effect.finished
	expect(not arrow.visible and not view.is_action_playing(), "The confirmation arrow does not remain after settlement")
	view.queue_free()
	await process_frame

func check_healing_feedback() -> void:
	var battle = fixture()
	var hero: Dictionary = battle.board[10]
	hero.hp -= 1
	var partner: Dictionary = battle._piece(Cards.definition("lorne"), Chess.PLAYER)
	partner.hp = 2
	battle.board[6] = partner
	battle.board[9] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.hands[Chess.PLAYER] = ["mend_spell", "mend_spell"]
	battle.mana[Chess.PLAYER] = 2
	battle.relic_ids = ["herbal_case"]
	battle.draw_count = 0
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	view.hand_buttons[0].pressed.emit()
	var full := view.cells[9]
	await move_mouse(full.get_global_transform_with_canvas() * (full.size * 0.5))
	expect(view.aim_arrow.visible and not view.aim_arrow.valid and view.hand_status.text == "生命已满",
		"Full health is an invalid target for a pure healing spell")
	full.pressed.emit()
	expect(view.selected_card == 0 and view.stat_gain_effect == null and battle.mana[Chess.PLAYER] == 2,
		"An invalid healing click preserves the spell and spends nothing")
	view.cells[6].pressed.emit()
	var effect := view.stat_gain_effect
	expect(effect != null and not effect.landed and partner.hp == 5 and view.cells[6].get_node("Health").get_child(0).text == "2",
		"The healing rules settle immediately, while the tile keeps its old health until contact")
	if effect != null:
		await effect.contact
		expect(effect.numbers[0].get_child(0).text == "生命 +3" and view.cells[6].get_node("Health").get_child(0).text == "5",
			"Healing contact shows the actual relic-boosted amount and synchronizes the health badge")
		await effect.released
		expect(effect.visible and not view.end_turn_button.disabled and "生命 +3" in "\n".join(History._detail_lines(battle.battle_history.back())),
			"The floating value lingers after controls and the card history become available")
	view.reduce_movement = true
	view.hand_buttons[0].pressed.emit()
	view.cells[10].pressed.emit()
	effect = view.stat_gain_effect
	expect(effect != null and effect.landed and effect.reduced and effect.numbers[0].get_child(0).text == "生命 +1" and hero.hp == hero.hp_max,
		"Reduced motion still displays the capped amount when only one health point is missing")
	if effect != null:
		await effect.released
	view.queue_free()
	await process_frame

	battle = fixture()
	battle.turn = Chess.ENEMY
	battle.hands[Chess.ENEMY] = ["mend_spell"]
	battle.board[1].hp -= 1
	view = ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	var before: String = view.cells[1].get_node("Health").get_child(0).text
	expect(battle.play(0, 1, Chess.ENEMY), "Enemy healing is a real card play")
	view.present_action()
	expect(view.pending_reveal and view.stat_gain_effect == null and view.cells[1].get_node("Health").get_child(0).text == before,
		"Enemy healing waits for the reveal and holds the previous health value")
	if view.reveal_card != null:
		await view.reveal_card.tree_exiting
	effect = view.stat_gain_effect
	expect(effect != null and not view.pending_reveal and view.card_history.shown_count == 0,
		"The enemy healing animation takes over before the card record updates")
	if effect != null:
		await effect.released
	expect("生命 +1" in "\n".join(History._detail_lines(battle.battle_history.back())),
		"The enemy card record contains the same actual recovery amount")
	view.queue_free()
	await process_frame

	battle = fixture()
	battle.hands[Chess.PLAYER] = ["camp_respite", "broth_card"]
	battle.mana[Chess.PLAYER] = 5
	battle.board[9] = partner.duplicate(true)
	battle.board[9].hp = battle.board[9].hp_max - 3
	battle.board[10].hp -= 1
	battle.board[11] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	expect(battle.play(0, 10), "A healing defense can target an entire row")
	var card_healing: Dictionary = battle.take_healing()
	expect(card_healing.get("restored", []).map(func(item): return [item.square, item.amount]) == [[9, 3], [10, 1]]
		and battle.take_healing().is_empty(), "Area healing emits one actual amount for each healed unit and skips full units")
	expect(battle.play(0, 10) and battle.take_healing().is_empty(), "A full-health armor grant does not show a +0 healing number")

func check_armor_feedback() -> void:
	var battle = fixture()
	var hero: Dictionary = battle.board[10]
	var ally: Dictionary = battle._piece(Cards.definition("lorne"), Chess.PLAYER)
	ally.hp -= 2
	battle.board[6] = ally
	battle.board[7] = battle._piece(Cards.definition("eve"), Chess.PLAYER)
	battle.hands[Chess.PLAYER] = ["brace", "ward", "broth_card", "broth_card"]
	battle.mana[Chess.PLAYER] = 7
	battle.relic_ids = ["surplus_cotton"]
	battle.draw_count = 0
	var view := ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	var old_armor := int(hero.armor)
	view.hand_buttons[0].pressed.emit()
	view.cells[10].pressed.emit()
	var effect := view.stat_gain_effect
	expect(effect != null and not effect.landed and hero.armor == old_armor + 4
		and view.cells[10].get_node("Armor").get_child(0).text == str(old_armor), "The armor badge waits for the shield formation")
	if effect != null:
		await effect.contact
		expect(effect.get_node("ArmorAmount10").get_child(0).text == "护甲 +4"
			and view.cells[10].get_node("Armor").get_child(0).text == str(old_armor + 4),
			"One number includes both the defensive card and the actual relic bonus")
		await effect.released
		expect(effect.visible and not view.is_action_playing(), "Shield numbers linger after controls are available")

	view.hand_buttons[0].pressed.emit()
	view.cells[10].pressed.emit()
	effect = view.stat_gain_effect
	expect(effect != null and effect.armor_gains.size() == 2 and effect.armor_gains.all(func(gain): return gain.amount == 2),
		"Column armor collects one gain for each affected piece")
	if effect != null:
		await effect.contact
		expect(effect.has_node("ArmorAmount7") and effect.has_node("ArmorAmount10") and not effect.has_node("ArmorAmount6"),
			"Column armor renders simultaneously only on its two targets")
		await effect.released

	view.hand_buttons[0].pressed.emit()
	view.cells[6].pressed.emit()
	effect = view.stat_gain_effect
	expect(effect != null and effect.armor_gains.size() == 1 and effect.restored.size() == 1,
		"A mixed card uses one animation and one input lock")
	if effect != null:
		await effect.contact
		var armor := effect.get_node("ArmorAmount6") as Control
		var health := effect.get_node("HealAmount6") as Control
		expect(armor.get_child(0).text == "护甲 +1" and health.get_child(0).text == "生命 +2"
			and armor.position != health.position, "The mixed numbers appear together with separate positions")
		await effect.released
	view.reduce_movement = true
	view.hand_buttons[0].pressed.emit()
	view.cells[10].pressed.emit()
	effect = view.stat_gain_effect
	expect(effect != null and effect.reduced and effect.landed and effect.has_node("ArmorAmount10")
		and not effect.has_node("HealAmount10"), "Reduced motion shows armor immediately and skips zero healing")
	if effect != null:
		await effect.released
	view.queue_free()
	await process_frame

	battle = fixture()
	battle.relic_ids = ["uphill_kneepad"]
	battle.draw_count = 0
	view = ChessView.new()
	root.add_child(view)
	view.setup(battle, null)
	await process_frame
	await process_frame
	old_armor = int(battle.board[10].armor)
	var mana: int = battle.mana[Chess.PLAYER]
	view.cells[10].pressed.emit()
	view.cells[7].pressed.emit()
	var movement := view.movement_effect
	expect(movement != null and view.stat_gain_effect == null and movement.settled_unit.armor == old_armor
		and battle.board[7].armor == old_armor + 1 and battle.mana[Chess.PLAYER] == mana and not battle.can_move_piece(),
		"The move settles once while the moving badge keeps its previous armor")
	if movement != null:
		await movement.finished
	effect = view.stat_gain_effect
	expect(effect != null and effect.armor_gains[0].square == 7
		and view.cells[7].get_node("Armor").get_child(0).text == str(old_armor),
		"The shield starts at the new square after the mover has landed")
	if effect != null:
		await effect.contact
		expect(effect.has_node("ArmorAmount7") and not effect.has_node("ArmorAmount10")
			and view.cells[7].get_node("Armor").get_child(0).text == str(old_armor + 1),
			"The new square displays the one-point gain and the final badge together")
		await effect.released
	view.queue_free()
	await process_frame

	battle = fixture()
	battle.hands[Chess.PLAYER] = ["eve", "eve"]
	battle.mana[Chess.PLAYER] = 10
	expect(battle.play(0, 6) and battle.take_armor_gains().is_empty(), "A partner's original armor is not an armor gain")
	battle.relic_ids = ["third_stitch"]
	battle.deployments = 2
	expect(battle.play(0, 7) and battle.take_armor_gains().map(func(gain): return [gain.square, gain.amount]) == [[7, 2]]
		and battle.take_armor_gains().is_empty(), "A deployment relic shows only the extra armor once")

func check_hover_details() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	await process_frame
	game.sound.set_volume(0, false)
	game.run.save_path = "user://test-hover-details.json"
	game._start_new(false)
	await process_frame
	var cell: String = game.run.actor("hero").position
	game.run.data.tiles[cell].enemies = ["boar"]
	game._open_current_encounter(false)
	await process_frame
	await click(game.modal_layer.find_child("ConfirmCardDeck", true, false))
	await await_gate(game)
	var view = game.ui.find_child("ChessBattle", true, false)
	expect(view != null, "Hover fixture reaches the chess board")
	if view == null:
		game.queue_free()
		await process_frame
		return
	view._hover_tile(10)
	await process_frame
	await process_frame
	var text := _detail_text(view)
	expect(view.hover_detail.visible and view.hover_detail.size.y > 90, "Hovering the commander opens a sized detail popup")
	expect(view.hover_detail_body.find_child("ElementIcon", true, false) == null
		and "攻 4" in text and "血 13/13" in text, "The commander detail shows combat stats without elements")
	var move_map = view.hover_detail_body.find_child("MoveRange", true, false)
	var attack_map = view.hover_detail_body.find_child("AttackRange", true, false)
	expect(move_map != null and attack_map != null and move_map.targets.size() == 8 and attack_map.targets == move_map.targets,
		"Both commander diagrams cover all eight neighboring squares even at the back edge")
	expect("移动 · " not in text and "横竖斜" not in text and "近战" in text and "会受反伤" in text,
		"Commander popup uses the diagrams without repeated prose and labels melee retaliation")
	expect(root.get_visible_rect().encloses(view.hover_detail.get_global_rect()), "The popup stays inside the viewport")

	var lorne: Dictionary = game.combat._piece(game.combat.definition("lorne"), Chess.PLAYER)
	game.combat.board[7] = lorne
	view.render()
	view._show_unit_detail(7)
	await process_frame
	await process_frame
	move_map = view.hover_detail_body.find_child("MoveRange", true, false)
	attack_map = view.hover_detail_body.find_child("AttackRange", true, false)
	expect(move_map.targets.size() == 8 and attack_map.targets.size() == 12
		and Vector2i(0, -2) in attack_map.targets and Vector2i(1, 1) in attack_map.targets
		and "免反伤" in _detail_text(view), "The courier's native diagonal and straight ranged attack reach appears")
	var old_blocker: Dictionary = game.combat.board[4]
	game.combat.board[4] = game.combat._piece(game.combat.definition("oathguard"), Chess.PLAYER)
	expect(not game.combat.moves(7).has(1) and Vector2i(0, -2) in attack_map.targets,
		"An occupied path constrains legal targets without shortening the illustrated range")
	game.combat.board[4] = old_blocker
	lorne.diagonal = false
	lorne.ready_move = 2
	lorne.ready_diagonal = true
	lorne.sight = 1
	view.render()
	await process_frame
	move_map = view.hover_detail_body.find_child("MoveRange", true, false)
	attack_map = view.hover_detail_body.find_child("AttackRange", true, false)
	expect(Vector2i(2, 0) in move_map.targets and Vector2i(1, 1) in move_map.targets
		and Vector2i(3, 0) in attack_map.targets and Vector2i(1, 1) not in attack_map.targets,
		"An open detail refreshes temporary movement, movement-only diagonals and extended sight")
	lorne.erase("ready_diagonal")
	lorne.bend_move = true
	view.render()
	await process_frame
	move_map = view.hover_detail_body.find_child("MoveRange", true, false)
	expect(move_map.bends.size() == 4 and Vector2i(1, 1) not in move_map.targets
		and "限己方半场" in _detail_text(view), "A conditional bend has its own marker and half-board label")
	lorne.slow_until = game.combat.round_number
	view.render()
	await process_frame
	move_map = view.hover_detail_body.find_child("MoveRange", true, false)
	attack_map = view.hover_detail_body.find_child("AttackRange", true, false)
	expect(move_map.targets.size() == 4 and move_map.bends.is_empty() and Vector2i(0, -3) in attack_map.targets
		and "减速中" in _detail_text(view), "Slow shortens walking and suppresses bends while leaving attack reach intact")
	game.combat.board[7] = {}
	view.render()
	game.combat.revealed_enemy = ["pike"]
	view._hover_tile(1)
	await process_frame
	await process_frame
	text = _detail_text(view)
	expect("敌方主战者" in text and "已知敌方手牌" in text and "护沿短戟" in text,
		"Enemy commander popup shows its side and known enemy cards")
	view._unhover_tile(1)
	view._hover_tile(7)
	await process_frame
	expect(not view.hover_detail.visible, "Leaving a piece or hovering an empty square closes the popup")
	game.combat.hands[Chess.PLAYER] = ["pike"]
	view.render()
	await process_frame
	view._hover_card(0)
	await process_frame
	await process_frame
	text = _detail_text(view)
	expect(view.hover_detail.visible and "技能说明" in text and "护沿短戟" in text, "Hand card popup shows the card's skill text")
	expect("攻击 + 1" in text and "直线射程 2 格" in text, "Hand weapon popup summarizes its stats")
	expect("费用 2 · 法力不足" in text, "Unaffordable cards can still be inspected")
	game.combat.mana_capacity[Chess.PLAYER] = 2
	game.combat.mana[Chess.PLAYER] = 2
	expect(game.combat.play(0, 10), "Pike equips the commander for the equipment check")
	view.render()
	await process_frame
	view._hover_tile(10)
	await process_frame
	await process_frame
	text = _detail_text(view)
	expect("当前装备" in text and "护沿短戟" in text, "Equipped popup lists the carried weapon")
	move_map = view.hover_detail_body.find_child("MoveRange", true, false)
	attack_map = view.hover_detail_body.find_child("AttackRange", true, false)
	expect(Vector2i(0, 2) not in move_map.targets and Vector2i(0, 2) in attack_map.targets
		and Vector2i(1, 1) in attack_map.targets, "The equipped pike extends straight attacks while preserving adjacent diagonals")
	var tile := view.cells[10] as Button
	var rack := tile.get_node("PieceFace/EquipmentSlots")
	var occupied := rack.get_node("weapon") as Control
	var empty := rack.get_node("armor") as Control
	expect((empty.get_child(0) as Label).text == "防具", "The board labels the armor equipment slot 防具")
	await move_mouse(occupied.get_global_rect().get_center())
	text = _detail_text(view)
	expect("近战武器 · 已装备" in text and "护沿短戟" in text and "攻击 +1" in text and "移动与攻击" not in text,
		"Moving over the weapon slot shows only that equipment and its effects")
	await move_mouse(empty.get_global_rect().get_center())
	text = _detail_text(view)
	expect("防具" in text and "空槽" in text and "护沿短戟" not in text, "Moving across slots switches to the empty armor tooltip")
	var identity := tile.get_node("PieceFace/Identity") as Control
	await move_mouse(identity.get_global_rect().get_center())
	expect("移动与攻击" in _detail_text(view), "Moving back to the portrait restores the unit tooltip")

	game.combat.hands[Chess.PLAYER] = ["blade"]
	game.combat.mana[Chess.PLAYER] = 2
	view.render()
	await click(view.hand_buttons[0])
	occupied = tile.get_node("PieceFace/EquipmentSlots/weapon") as Control
	var point := occupied.get_global_rect().get_center()
	await move_mouse(point)
	expect("点击替换" in _detail_text(view), "An occupied target explains where its old card goes")
	var attack := int(tile.get_node("Attack").get_child(0).text)
	await click(tile, (point - tile.global_position) / tile.size)
	if view.equipment_effect != null:
		await view.equipment_effect.contact
	await process_frame
	await process_frame
	await process_frame
	expect(view.hand_ids == ["pike"] and tile.get_node("Attack").get_child(0).text == str(attack + 1),
		"Clicking through a slot replaces the weapon, puts the old card in the hand, and updates the attack badge")
	expect("巡路短刃" in _detail_text(view) and "护沿短戟" not in _detail_text(view),
		"A pointer held over the swapped slot sees the new weapon immediately")
	await move_mouse(view.cells[7].get_global_rect().get_center())
	expect(not view.hover_detail.visible, "Leaving the piece closes its equipment tooltip")
	game.combat.turn = Chess.PLAYER
	game.combat.hands[Chess.PLAYER] = ["eve"]
	view.render()
	await process_frame
	view._hover_card(0)
	await process_frame
	await process_frame
	text = _detail_text(view)
	expect("落位时治疗" in text and "角色天赋" not in text, "Partner tooltip shows its innate healing")
	expect("移动 · " in text and "攻击 · 远程" in text and "免反伤" in text,
		"Partner card popup identifies Ivy as ranged and explains retaliation immunity")
	view._unhover_card(0)
	expect(not view.hover_detail.visible, "Leaving the hand card closes the popup")
	game.queue_free()
	await process_frame

func execute() -> void:
	check_card_marks()
	check_mana()
	check_expanded_cards()
	check_enemy_turn_budget()
	check_rules()
	check_equipment_replacement()
	check_persistent_armor()
	await check_equipment_feedback()
	check_weapon_compatibility()
	check_ranged_balance()
	check_retaliation()
	check_fatigue()
	check_enemy_strategy()
	check_companion_recruitment()
	check_battle_income()
	await check_attack_feedback()
	await check_strike_edges()
	await check_final_strikes()
	await check_spell_feedback()
	await check_mobility_spells()
	await check_target_arrow()
	await check_healing_feedback()
	await check_armor_feedback()
	check_movement_routes()
	await check_enemy_movement()
	await check_editor_draft()
	await check_editor_scroll()
	await check_ui()
	await check_hand_layout()
	await check_mana_display()
	await check_card_history()
	await check_deck_draw()
	await check_board_badges()
	await check_hover_details()
	print("CHESS BATTLE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

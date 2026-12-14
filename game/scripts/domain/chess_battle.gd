extends RefCounted

const Cards = preload("res://scripts/domain/card_catalog.gd")
const Catalog = preload("res://scripts/domain/catalog.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Nodes = preload("res://scripts/domain/map_nodes.gd")
const RelicRules = preload("res://scripts/domain/chess_relics.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
const COLS = 3
const ROWS = 4
const PLAYER = 0
const ENEMY = 1
const MANA_LIMIT = 10
const ENEMY_DECK_SIZE = 12
const COMMANDER_DEFEAT_SCORE = 1000000
const ENEMY_SUPPORT_COSTS = {
	"dock_crab": 3, "tide_scout": 3, "moss_doctor": 3, "cliff_runner": 2,
	"coal_beetle": 3, "brass_clerk": 3, "star_reader": 3, "cloud_hound": 3,
	"boar": 2, "archer": 3, "spider": 2, "lurker": 2, "furnace": 2, "canal": 2,
	"swarm": 2, "apothecary": 3, "hunter_elite": 3, "furnace_elite": 3, "lamp_boss": 3,
}
const ENEMY_DECK_SPECIALTIES = {
	"mooring": ["brace", "ice_spell", "ward"],
	"orchid": ["ice_spell", "mend_spell", "bandage_card"],
	"forge": ["ember_spell", "ember_spell", "blade"],
	"eclipse": ["ice_spell", "ember_spell", "ice_spell"],
	"guard": ["ward", "brace"],
	"charge": ["pike", "ember_spell"],
	"slow": ["ice_spell", "ward"],
	"support": ["ice_spell", "mend_spell"],
	"assault": ["ember_spell", "ember_spell"],
	"heal": ["mend_spell", "bandage_card"],
	"madness": ["ember_spell", "pike"],
}

var run: RefCounted
var pending: Dictionary
var position: String
var board: Array[Dictionary] = []
var commanders: Array[Dictionary] = []
var hands: Array = [[], []]
var piles: Array = [[], []]
var fatigue: Array[int] = [0, 0]
var draw_count := 0
var round_number := 1
var mana: Array[int] = [1, 1]
var mana_capacity: Array[int] = [1, 1]
var turn := PLAYER
var turns_started: Array[int] = [0, 0]
var board_action_used: Array[bool] = [false, false]
var enemy_turn_started := false
var last_enemy_action := {}
var played_cards: Array[Dictionary] = []
var battle_history: Array[Dictionary] = []
var history_action := {}
var last_attack := {}
var last_movement := {}
var last_healing := {}
var last_armor_gains: Array[Dictionary] = []
var difficulty := 0
var exploration := 0
var outcome := ""
var final_battle := false
var log_lines: Array[String] = []
var enemy_types: Array = []
var participants: Array[String] = ["hero"]
var initial_hero_hp := 0
var initial_board_hp_max := 0
var uid_serial := 0
var relic_ids: Array = []
var relic_used: Dictionary = {}
var equipment_played: Dictionary = {}
var prep := ""
var public_preview := false
var revealed_enemy: Array = []
var deployments := 0
var action_kind := ""
var previous_action := ""
var player_actions := 0
var armor_spell_played := false
var enemy_losses := 0
var ally_losses := 0

func relic_name(id: String) -> String:
	return Relics.DATA[id].name

func _relic(event: String, context: Dictionary = {}) -> void:
	RelicRules.fire(self, event, context)

func _begin_history(kind: String, side: int) -> void:
	if not public_preview:
		history_action = {"kind": kind, "side": side, "relics": []}

func _finish_history(details: Dictionary) -> void:
	if public_preview:
		return
	history_action.merge(details)
	battle_history.append(history_action)
	history_action = {}

func record_relic(id: String, before: Array[Dictionary]) -> void:
	var trigger := {"title": relic_name(id), "text": RelicRules.effect(id)}
	if history_action.is_empty():
		battle_history.append({"kind": "effect", "side": PLAYER, "title": trigger.title, "text": trigger.text,
			"effects": _card_effects(-1, before, _card_board_snapshot(), "", "", -1)})
	else:
		history_action.relics.append(trigger)

func begin(expedition: RefCounted, encounter: Dictionary, deck: Array) -> Dictionary:
	if expedition.data.status != "exploring" or not Cards.valid_deck(deck, expedition.data.actors, true, expedition.data):
		var message := "出战至少需要 %d 张牌。" % Cards.MIN_DECK_SIZE if deck.size() < Cards.MIN_DECK_SIZE else "这套牌组无法出战。"
		return {"ok": false, "message": message}
	var cell: String = encounter.get("position", "")
	var hero: Dictionary = expedition.actor("hero")
	if not expedition.data.tiles.has(cell) or hero.position != cell or hero.hp <= 0:
		return {"ok": false, "message": "旅人需要在遭遇地点，且能行动。"}
	var npc: String = encounter.get("npc", "")
	var types: Array = Journey.battle_enemies(expedition.data, encounter).duplicate()
	if not npc.is_empty():
		var opponent: Dictionary = expedition.actor(npc)
		if opponent.is_empty() or opponent.hp <= 0 or opponent.position != cell:
			return {"ok": false, "message": "对手无法出战。"}
		types = ["npc:" + npc]
	if types.is_empty():
		return {"ok": false, "message": "这里没有敌人。"}
	run = expedition
	relic_ids = run.passive_relic_ids()
	prep = run.prepared_relic if run.prepared_relic in run.preparation_options() else ""
	position = cell
	pending = encounter.duplicate(true)
	enemy_types = types
	final_battle = "war_god" in types
	var source := "journey:battle:%d" % int(pending.journey_step) if pending.has("journey_step") else "battle:%s:%s" % [cell, npc]
	var elite: bool = is_elite_encounter(run, cell, pending)
	exploration = run.exploration_percent()
	difficulty = difficulty_tier(exploration, elite, final_battle)
	if not run.data.battle_offers.has(source):
		run.data.battle_offers[source] = run.relic_offer(source, Relics.DATA.keys(), 1.0 if elite else 0.30)
	pending.merge({"battle_uid": source, "reward_tier": "elite" if elite else "ordinary",
		"relic_offer": run.data.battle_offers[source]}, true)
	run.data.pending_battle = pending.duplicate(true)
	var inventory_before: Dictionary = run.data.relic_inventory.duplicate()
	var commander := commander_definition(run)
	if prep == "bitter_exchange_vial" and int(commander.hp) + int("life_seed" in relic_ids) <= 2:
		return {"ok": false, "message": "主战者生命不足，不能携带苦酿换息瓶。"}
	var revision_before: int = int(run.data.item_revision)
	if not prep.is_empty():
		run.consume_prepared_relic(prep)
	var saved: Dictionary = run.save_game()
	if not saved.ok:
		run.data.relic_inventory = inventory_before
		run.data.item_revision = revision_before
		run.prepared_relic = prep
		return saved

	for square in COLS * ROWS:
		board.append({})
	var boss_type: String = "war_god" if final_battle else str(types[0])
	board[10] = _piece(commander, PLAYER, true)
	board[1] = _piece(enemy_definition(run, boss_type, true, difficulty), ENEMY, true)
	commanders.assign([board[10], board[1]])
	initial_hero_hp = int(hero.hp)
	initial_board_hp_max = int(board[10].hp_max)
	var roller := RandomNumberGenerator.new()
	roller.seed = hash("%d:card-battle:%s:%d" % [int(run.data.seed), source, int(run.data.battles)])
	piles[PLAYER] = deck.duplicate()
	_shuffle(piles[PLAYER], roller)
	if int(run.data.battles) == 0:
		_ensure_opening_attack()
	piles[ENEMY] = _enemy_deck(types, boss_type, roller)
	var before_opening := _card_board_snapshot()
	before_opening[10].armor = commander.armor
	_draw(PLAYER, Cards.OPENING_HAND)
	_draw(ENEMY, Cards.OPENING_HAND)
	_relic("opening")
	RelicRules.prepare(self, prep)
	# Reveal after all public opening effects have been applied.
	run.data.status = "battle"
	run.data.battles += 1
	run.note("战棋对战开始。")
	turn = ENEMY if pending.get("ambush", false) else PLAYER
	if turn == PLAYER:
		_start_turn(PLAYER)
	_record_armor_gains(before_opening, _card_board_snapshot())
	return {"ok": true}

func _shuffle(pile: Array, roller: RandomNumberGenerator) -> void:
	for i in range(pile.size() - 1, 0, -1):
		var j := roller.randi_range(0, i)
		var entry: Variant = pile[i]
		pile[i] = pile[j]
		pile[j] = entry

static func is_elite_encounter(expedition: RefCounted, cell: String, encounter: Dictionary = {}) -> bool:
	if encounter.has("journey_step"):
		return Journey.current(expedition.data).get("kind") == "elite"
	return expedition.node_at(cell).get("kind") == "elite" or encounter.get("reward_tier") == "elite" \
		or Nodes.is_elite(expedition.data.tiles.get(cell, {}).get("enemies", []))

static func difficulty_tier(progress: int, elite: bool, finale: bool) -> int:
	if finale:
		return 4
	return mini(4, floori(progress / 20.0) + int(elite))

static func difficulty_name(tier: int) -> String:
	return ["入门", "初阶", "进阶", "险峻", "极险"][clampi(tier, 0, 4)]

func _ensure_opening_attack() -> void:
	var deck: Array = piles[PLAYER]
	for i in deck.size():
		var card := definition(deck[i])
		var commander_weapon := Cards.equipment_slot(card) == "weapon" and Cards.weapon_fits(card, commanders[PLAYER])
		if card.cost <= mana[PLAYER] and (card.has("damage") or commander_weapon):
			if i >= Cards.OPENING_HAND:
				var replaced: String = deck[Cards.OPENING_HAND - 1]
				deck[Cards.OPENING_HAND - 1] = deck[i]
				deck[i] = replaced
			return

func _enemy_deck(types: Array, lead: String, roller: RandomNumberGenerator) -> Array:
	var support: Array[String] = []
	for id in types + ["boar", "archer", "spider", "apothecary", "swarm"]:
		if id != lead and id not in support:
			support.append(id)
	var deck: Array = []
	for id in support.slice(0, difficulty):
		deck.append("foe:" + id)
	var leader: Dictionary = run.actor(lead.trim_prefix("npc:")) if lead.begins_with("npc:") else Catalog.ENEMIES[lead]
	var ranged_leader := Cards.is_ranged(leader)
	deck.append_array(["staff" if ranged_leader else "blade", "brace", "ward", "mend_spell"])
	var specialty: String = leader.get("skill", "")
	if lead.begins_with("npc:"):
		specialty = "charge" if ranged_leader else "guard"
	for id in ENEMY_DECK_SPECIALTIES.get(specialty, ["blade", "brace"]):
		deck.append("staff" if ranged_leader and id in ["blade", "pike"] else id)
	var filler := ["pike", "ward", "ember_spell", "brace", "ice_spell", "mend_spell",
		"blade", "pike", "ember_spell", "ice_spell", "ward", "mend_spell", "brace"]
	for candidate in filler:
		var id: String = "staff" if ranged_leader and candidate in ["blade", "pike"] else candidate
		if deck.size() == ENEMY_DECK_SIZE:
			break
		if deck.count(id) < 2:
			deck.append(id)
	_shuffle(deck, roller)
	return deck

static func commander_definition(expedition: RefCounted) -> Dictionary:
	var hero: Dictionary = expedition.actor("hero")
	var profile: Dictionary = expedition.data.get("traveler",{})
	var stats := preload("res://scripts/domain/traveler.gd").stats(profile)
	return {"name": hero.name, "portrait": "hero", "coat": profile.get("coat",0),
		"attack": stats.x, "hp": stats.y, "armor": stats.z, "move": 1, "range": 1,
		"attack_delivery": "melee", "diagonal": true, "trait": "横竖斜走一格。"}

static func enemy_definition(expedition: RefCounted, id: String, leader: bool = false, tier: int = -1) -> Dictionary:
	var npc := id.begins_with("npc:")
	var actor_id := id.trim_prefix("npc:")
	var source: Dictionary = expedition.actor(actor_id) if npc else expedition.war_god_stats() if id == "war_god" else Catalog.ENEMIES[id]
	var ranged := Cards.is_ranged(source)
	if tier < 0:
		var cell: String = expedition.actor("hero").position
		tier = difficulty_tier(expedition.exploration_percent(), is_elite_encounter(expedition, cell), id == "war_god")
	var base_hp := int(source.hp_max) if npc else int(source.hp)
	var hp := maxi(4, roundi(float(base_hp) / (13.0 if leader else 19.0)))
	var attack := maxi(2, roundi(float(source.attack) / 7.0))
	var armor := 1 if leader or not ranged else 0
	var reach := 2 if ranged else 1
	if leader:
		if id == "war_god":
			hp += 3
		else:
			hp = 8 + tier * 2 + int(hp >= 6)
			attack = clampi(attack, 2, 3) + floori(tier / 2.0)
			armor = 1 + int(tier >= 3)
			if tier == 0:
				reach = 1
	else:
		hp = clampi(hp, 3, 6) + floori(tier / 2.0)
		attack = clampi(attack, 2, 4)
	var healing := int(source.get("remedy", 2 if id in ["apothecary", "doctor_su"] else 0))
	var pace := int(source.get("pace", 1))
	armor += int(source.get("shell", 0))
	var movement := "横竖斜走一格。" if leader else "横竖走一格。"
	if pace > 1:
		movement = "横竖最多走两格。" + ("也能斜走一格。" if leader else "")
	if reach == 2:
		movement += "可沿无阻挡的直线攻击两格。"
	if healing > 0 and not leader:
		movement += "落位时治疗相邻友方。"
	var piece := {"name": source.name, "kind": "partner", "cost": 2, "portrait": actor_id if npc else "",
		"enemy_art": "" if npc else id,
		"story_portrait": {"war_god": "stamper", "laoguan": "laoguan", "doctor_su": "doctor_su", "councillor_wen": "councillor_wen"}.get(id, ""),
		"attack_delivery": source.get("attack_delivery", "melee"),
		"attack_projectile": "arrow" if id == "archer" or Cards.is_archer(source) else "energy",
		"attack": attack, "hp": hp, "armor": armor, "move": pace, "range": reach, "heal": healing,
		"diagonal": leader, "trait": movement}
	Cards.balance_ranged(piece, leader)
	if not leader:
		piece.cost = ENEMY_SUPPORT_COSTS.get(id, piece.cost)
	return piece

func definition(id: String) -> Dictionary:
	if id.begins_with("temp:"):
		return Cards.definition(id.trim_prefix("temp:"))
	return enemy_definition(run, id.trim_prefix("foe:"), false, difficulty) if id.begins_with("foe:") else Cards.owned_definition(id, run.data)

func _piece(entry: Dictionary, side: int, leader: bool = false) -> Dictionary:
	var piece := entry.duplicate()
	uid_serial += 1
	piece.merge({"side": side, "leader": leader, "weapon": "", "gear": {}, "uid": uid_serial}, true)
	if side == PLAYER:
		piece.hp += int("life_seed" in relic_ids)
		if "lamp_badge" in relic_ids:
			piece.armor += roundi(float(piece.hp) * 0.12)
	piece.hp_max = piece.hp
	return piece

func attack_power(piece: Dictionary) -> int:
	return maxi(0, int(piece.attack) + int(_weapon(piece).get("attack", 0)))

func _weapon(piece: Dictionary) -> Dictionary:
	return equipment_at(piece, "weapon")

func equipment_at(piece: Dictionary, slot: String) -> Dictionary:
	var item: Dictionary = piece.get("gear", {}).get(slot, {})
	if item.is_empty() and slot == "weapon":
		return Cards.ACTIONS.get(piece.get("weapon", ""), {})
	return item

func _attack_range(piece: Dictionary) -> int:
	return mini(3, maxi(int(piece.get("range", piece.get("move", 1))), int(_weapon(piece).get("range", 0))) + int(piece.get("sight", 0)))

func _open_line(from: int, target: int, reach: int) -> bool:
	return _line_problem(from, target, reach).is_empty()

func _line_problem(from: int, target: int, reach: int) -> String:
	var length := _distance(from, target)
	if from % COLS != target % COLS and _row(from) != _row(target):
		return "需要横竖直线"
	if length == 0 or length > reach:
		return "超出射程"
	var step := int(float(target - from) / length)
	for offset in range(1, length):
		if not board[from + step * offset].is_empty():
			return "路径被棋子挡住"
	return ""

func _spell_source(side: int, target: int, reach: int) -> int:
	var source := -1
	var closest := reach + 1
	for from in board.size():
		var distance := _distance(from, target)
		if distance < closest and _can_cast_from(side, from, target, reach):
			source = from
			closest = distance
	return source

func _can_cast_from(side: int, from: int, target: int, reach: int) -> bool:
	return from >= 0 and from < board.size() and board[from].get("side", -1) == side and _open_line(from, target, reach)

func _is_slowed(piece: Dictionary) -> bool:
	return int(piece.get("slow_until", 0)) >= round_number

func _walking_range(piece: Dictionary) -> int:
	return 1 if _is_slowed(piece) else maxi(int(piece.get("move", 1)), int(piece.get("ready_move", 0)))

func reach_pattern(piece: Dictionary) -> Dictionary:
	var diagonal: bool = piece.get("diagonal", false)
	var slowed := _is_slowed(piece)
	return {
		"move": _walking_range(piece), "attack": _attack_range(piece),
		"move_diagonal": diagonal or piece.get("ready_diagonal", false), "attack_diagonal": diagonal,
		"slowed": slowed, "bend": not slowed and piece.get("bend_move", false)
	}

static func offset_in_range(dx: int, dy: int, reach: int, diagonal: bool) -> bool:
	if dx == 0 or dy == 0:
		return dx + dy > 0 and dx + dy <= reach
	return diagonal and dx == 1 and dy == 1

func moves(from: int) -> Dictionary:
	var options := {}
	if from < 0 or from >= board.size() or board[from].is_empty():
		return options
	var actor: Dictionary = board[from]
	var pattern := reach_pattern(actor)
	for target in board.size():
		var other: Dictionary = board[target]
		if target == from or other.get("side", -1) == actor.side:
			continue
		var dx := absi(from % COLS - target % COLS)
		var dy := absi(_row(from) - _row(target))
		var length := dx + dy
		var straight := dx == 0 or dy == 0
		var strike := not other.is_empty()
		var bend: bool = not strike and pattern.bend and dx == 1 and dy == 1 and ((_row(target) >= 2) == (actor.side == PLAYER)) \
			and (board[_row(from) * COLS + target % COLS].is_empty() or board[_row(target) * COLS + from % COLS].is_empty())
		var reach: int = pattern.attack if strike else pattern.move
		var diagonal: bool = pattern.attack_diagonal if strike else pattern.move_diagonal
		if not bend and not offset_in_range(dx, dy, reach, diagonal):
			continue
		if straight and length > 1:
			var step := floori(float(target - from) / length)
			var blocked := false
			for offset in range(1, length):
				if not board[from + step * offset].is_empty():
					blocked = true
					break
			if blocked:
				continue
		options[target] = "attack" if strike else "move"
	return options

func _relocation_targets(side: int, from: int, pattern: String) -> Array[int]:
	var targets: Array[int] = []
	if from < 0 or from >= board.size() or board[from].get("side", -1) != side:
		return targets
	var reach := 1 if _is_slowed(board[from]) else 2
	for target in board.size():
		if not board[target].is_empty():
			continue
		if pattern == "straight" and _open_line(from, target, reach):
			targets.append(target)
		elif pattern == "diagonal" and absi(_row(from) - _row(target)) == 1 and absi(from % COLS - target % COLS) == 1:
			targets.append(target)
	return targets

func targeting_problem(from: int, target: int, card: Dictionary) -> String:
	var unit: Dictionary = board[target]
	if card.has("damage"):
		if unit.is_empty() or unit.side == PLAYER:
			return "请选择敌方棋子"
		return _line_problem(from, target, card.get("cast_range", 2))
	if card.has("relocate"):
		if not unit.is_empty():
			return "落点必须为空格"
		if card.relocate == "diagonal":
			return "只能斜移一格"
		return _line_problem(from, target, 1 if _is_slowed(board[from]) else 2)
	if not card.is_empty():
		if unit.get("side", -1) != PLAYER:
			return "请选择友方棋子"
		if card.get("cup", false):
			return "请选择友方伙伴"
		return "生命已满"
	if not unit.is_empty():
		return "格子已占用"
	var reason := _line_problem(from, target, _walking_range(board[from]))
	return reason if reason == "路径被棋子挡住" else "超出走棋范围"

func card_targets(side: int, index: int, from: int = -1) -> Array[int]:
	var targets: Array[int] = []
	if index < 0 or index >= hands[side].size():
		return targets
	var card := definition(hands[side][index])
	if card.is_empty() or card.cost > mana[side]:
		return targets
	if card.has("relocate"):
		if from != -1:
			return _relocation_targets(side, from, card.relocate)
		for square in board.size():
			if not _relocation_targets(side, square, card.relocate).is_empty():
				targets.append(square)
		return targets
	for square in board.size():
		var piece: Dictionary = board[square]
		if card.kind == "partner":
			if piece.is_empty() and ((_row(square) >= 2) == (side == PLAYER)):
				targets.append(square)
		elif card.has("damage"):
			if piece.is_empty() or piece.side == side:
				continue
			var reach: int = card.get("cast_range", 2)
			var reachable := _can_cast_from(side, from, square, reach) if from != -1 else _spell_source(side, square, reach) >= 0
			if reachable:
				targets.append(square)
		elif piece.get("side", -1) == side:
			if not Cards.equipment_slot(card).is_empty() and Cards.weapon_fits(card, piece):
				targets.append(square)
			elif Cards.is_armor_spell(card) and (not card.get("cup", false) or not piece.leader):
				targets.append(square)
			elif card.kind == "spell" and not Cards.is_armor_spell(card) and card.has("heal") and piece.hp < piece.hp_max:
				targets.append(square)
	return targets

func can_act(side: int = PLAYER) -> bool:
	return turn == side and outcome.is_empty()

func can_move_piece(side: int = PLAYER) -> bool:
	return can_act(side) and not board_action_used[side]

func take_attack() -> Dictionary:
	var attack := last_attack
	last_attack = {}
	return attack

func take_movement() -> Dictionary:
	var movement := last_movement
	last_movement = {}
	return movement

func take_healing() -> Dictionary:
	var healing := last_healing
	last_healing = {}
	return healing

func take_armor_gains() -> Array[Dictionary]:
	var gains := last_armor_gains
	last_armor_gains = []
	return gains

func move(from: int, target: int, side: int = PLAYER) -> bool:
	if not can_move_piece(side) or not moves(from).has(target) or board[from].side != side:
		return false
	last_attack = {}
	last_healing = {}
	var kind := "move" if board[target].is_empty() else "attack"
	_begin_history(kind, side)
	var before: Array[Dictionary] = [] if public_preview else _card_board_snapshot()
	last_movement = _movement_event(from, target) if kind == "move" else {}
	_move_piece(from, target)
	board_action_used[side] = true
	_complete_action(side, kind)
	if not public_preview:
		var after := _card_board_snapshot()
		_record_armor_gains(before, after)
		var hit := last_attack.duplicate(true)
		if not hit.is_empty():
			hit.occupied = board[target].get("uid", -1) == hit.attacker.uid
		_finish_history({"target": target, "attack": hit, "movement": last_movement.duplicate(true),
			"effects": _secondary_effects(before, after, hit, last_movement)})
	return true

func play(index: int, target: int, side: int = PLAYER, from: int = -1) -> bool:
	if not can_act(side) or target not in card_targets(side, index, from):
		return false
	var card := definition(hands[side][index])
	var relocating := card.has("relocate")
	var source_required := Cards.requires_spell_source(card)
	if from == -1 and (relocating or (side == PLAYER and source_required)):
		return false
	if from != -1 and not source_required:
		return false
	_begin_history("card", side)
	last_attack = {}
	last_movement = _movement_event(from, target, card) if relocating else {}
	var before := _card_board_snapshot()
	var slot := Cards.equipment_slot(card)
	var replaced: String = equipment_at(board[target], slot).get("name", "") if not slot.is_empty() else ""
	_play_card(side, index, target, from)
	_complete_action(side, "damage_spell" if card.has("damage") else card.kind)
	var after := _card_board_snapshot()
	last_healing = _healing_event(card, index, target, before, after)
	var effects := _card_effects(target, before, after, slot, replaced, from if relocating else -1)
	var play := {"side": side, "round": round_number, "card": card.duplicate(true),
		"target": target, "slot": slot, "effects": effects}
	played_cards.append(play)
	if not public_preview:
		_record_armor_gains(before, after, target if card.kind == "partner" else -1, int(card.get("armor", 0)))
		var hit := last_attack.duplicate(true)
		var movement := last_movement.duplicate(true)
		if not hit.is_empty() or not movement.is_empty():
			effects = _secondary_effects(before, after, hit, movement)
		_finish_history({"card": play.card, "target": target, "attack": hit, "movement": movement, "effects": effects})
	return true

func _secondary_effects(before: Array[Dictionary], after: Array[Dictionary], hit: Dictionary,
		movement: Dictionary) -> Array[Dictionary]:
	# Take the direct hit or move out of the comparison. The remaining changes are its follow-on effects.
	if not hit.is_empty():
		_apply_hit_snapshot(before, hit.target, hit)
		if not hit.retaliation.is_empty():
			_apply_hit_snapshot(before, hit.from, hit.retaliation)
		if hit.get("slowed", false):
			before[hit.target].slow = after[hit.target].slow
		if hit.get("occupied", false):
			before[hit.target] = before[hit.from]
			before[hit.from] = {}
	if not movement.is_empty():
		before[movement.target] = before[movement.from]
		before[movement.from] = {}
	return _card_effects(-1, before, after, "", "", -1)

func _apply_hit_snapshot(board_before: Array[Dictionary], square: int, hit: Dictionary) -> void:
	if hit.lethal:
		board_before[square] = {}
	else:
		board_before[square].hp = hit.hp
		board_before[square].armor = hit.armor

func _healing_event(card: Dictionary, index: int, target: int, before: Array[Dictionary], after: Array[Dictionary]) -> Dictionary:
	if not Cards.is_healing_card(card):
		return {}
	var equipment := not Cards.equipment_slot(card).is_empty()
	var restored: Array[Dictionary] = []
	for square in board.size():
		if before[square].is_empty() or after[square].is_empty():
			continue
		var previous_health := int(before[square].hp)
		if equipment and square == target:
			# Equipping a different life bonus shifts current life before any actual recovery.
			var bonus_change := int(after[square].hp_max) - int(before[square].hp_max)
			if bonus_change != 0:
				previous_health = clampi(previous_health + bonus_change - int(before[square].gear_health_debt),
					1, int(after[square].hp_max))
		var amount := int(after[square].hp) - previous_health
		if amount > 0:
			restored.append({"square": square, "name": after[square].name, "amount": amount})
	if restored.is_empty():
		return {}
	return {"restored": restored, "card": card.name, "card_index": index, "target": target}

func _record_armor_gains(before: Array[Dictionary], after: Array[Dictionary], deployed_square: int = -1,
		starting_armor: int = 0) -> void:
	var previous := {}
	for unit in before:
		if not unit.is_empty():
			previous[unit.uid] = int(unit.armor)
	last_armor_gains = []
	for square in after.size():
		var unit := after[square]
		if unit.is_empty():
			continue
		var old: int = previous.get(unit.uid, starting_armor if square == deployed_square else int(unit.armor))
		var gain := int(unit.armor) - old
		if gain > 0:
			last_armor_gains.append({"square": square, "name": unit.name, "before": old, "amount": gain})

func _movement_event(from: int, target: int, card: Dictionary = {}) -> Dictionary:
	var unit: Dictionary = board[from]
	var dx := absi(from % COLS - target % COLS)
	var dy := absi(_row(from) - _row(target))
	var via := -1
	# A legal diagonal destination without diagonal movement requires the relic's open corner.
	if card.is_empty() and dx == 1 and dy == 1 and not (unit.get("diagonal", false) or unit.get("ready_diagonal", false)):
		var horizontal := _row(from) * COLS + target % COLS
		via = horizontal if board[horizontal].is_empty() else _row(target) * COLS + from % COLS
	return {"from": from, "target": target, "via": via, "distance": maxi(dx, dy),
		"mover": unit.duplicate(true), "pattern": card.get("relocate", ""), "spell": card.get("name", "")}

func _card_board_snapshot() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for unit in board:
		snapshot.append({} if unit.is_empty() else {"uid": unit.uid, "name": unit.name, "hp": unit.hp, "hp_max": unit.hp_max,
			"armor": unit.armor, "attack": attack_power(unit), "slow": int(unit.get("slow_until", 0)),
			"gear_health_debt": int(unit.get("gear_health_debt", 0))})
	return snapshot

func _card_effects(target: int, before: Array[Dictionary], after: Array[Dictionary], slot: String, replaced: String, from: int) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for square in board.size():
		if square == from:
			continue
		var relocated := square == target and from >= 0
		var old := before[from] if relocated else before[square]
		var current := after[square]
		if square != target and old == current:
			continue
		var name: String = current.get("name", old.get("name", square_name(square)))
		var changes: Array[String] = []
		if relocated:
			changes.append("移动到%s" % square_name(square))
		if old.is_empty():
			changes.append("部署到%s" % square_name(square))
		elif current.is_empty():
			changes.append("倒下")
		else:
			for stat in [["hp", "生命"], ["armor", "护甲"], ["attack", "攻击"], ["hp_max", "生命上限"]]:
				var delta := int(current[stat[0]]) - int(old[stat[0]])
				if delta != 0:
					changes.append("%s %+d" % [stat[1], delta])
			if int(current.slow) > int(old.slow):
				changes.append("减速")
		if square == target and not replaced.is_empty():
			changes.append("「%s」回到手牌" % replaced)
		if changes.is_empty():
			changes.append("已装备" if not slot.is_empty() else "选定目标")
		var result := {"square": square, "name": name, "summary": " · ".join(changes)}
		if square == target:
			results.push_front(result)
		else:
			results.append(result)
	return results

func end_turn() -> bool:
	if not can_act():
		return false
	last_attack = {}
	last_movement = {}
	last_healing = {}
	var before: Array[Dictionary] = [] if public_preview else _card_board_snapshot()
	_relic("turn_end")
	if not public_preview:
		_record_armor_gains(before, _card_board_snapshot())
	turn = ENEMY
	last_enemy_action = {}
	return true

func _complete_action(side: int, kind: String) -> void:
	if side == PLAYER:
		action_kind = kind
		player_actions += 1
		_relic("action_end")
		previous_action = kind
	_check_outcome()

func enemy_turn(hold_for_display: bool = false) -> void:
	while can_act(ENEMY):
		_enemy_step()
		if hold_for_display:
			return

func _enemy_step() -> void:
	last_attack = {}
	last_movement = {}
	last_healing = {}
	last_armor_gains = []
	if not enemy_turn_started:
		enemy_turn_started = true
		_start_turn_with_armor_feedback(ENEMY)
		if not can_act(ENEMY) or not last_armor_gains.is_empty():
			return
	var action := _choose_enemy_action()
	if action.has("from"):
		var unit: Dictionary = board[action.from]
		var target: Dictionary = board[action.target]
		var message := "%s 移动到%s" % [unit.name, square_name(action.target)] if target.is_empty() else "%s 攻击 %s" % [unit.name, target.name]
		last_enemy_action = {"message": message, "from": action.from, "target": action.target}
		move(action.from, action.target, ENEMY)
	elif action.has("card_index"):
		var card: Dictionary = action.card
		last_enemy_action = {"message": "打出「%s」" % card.name, "target": action.target, "card": card}
		play(action.card_index, action.target, ENEMY, action.get("source", -1))
	else:
		enemy_turn_started = false
		_start_turn_with_armor_feedback(PLAYER)

func _enemy_tempo(option: Dictionary) -> int:
	if option.has("from") and board[option.target].is_empty():
		var hero_square: int = board.find(commanders[PLAYER])
		return 3 * (_distance(option.from, hero_square) - _distance(option.target, hero_square))
	if option.has("card") and Cards.is_armor_spell(option.card) and board[option.target].armor >= 3:
		return -5
	return 0

func _choose_enemy_action() -> Dictionary:
	var options: Array[Dictionary] = []
	if can_move_piece(ENEMY):
		for square in board.size():
			if board[square].get("side", -1) == ENEMY:
				for target in moves(square):
					options.append({"from": square, "target": target})
	var seen_cards := {}
	for index in hands[ENEMY].size():
		var id: String = hands[ENEMY][index]
		if seen_cards.has(id):
			continue
		seen_cards[id] = true
		var card := definition(id)
		for target in card_targets(ENEMY, index):
			if card.has("relocate"):
				for destination in card_targets(ENEMY, index, target):
					options.append({"card_index": index, "id": id, "card": card, "source": target, "target": destination})
			else:
				options.append({"card_index": index, "id": id, "card": card, "target": target})

	var best := {}
	var best_reply_score := -COMMANDER_DEFEAT_SCORE - 1
	var best_position_score := -COMMANDER_DEFEAT_SCORE - 1
	var next_player_round := turns_started[PLAYER] > 0
	var player_draws_fatigue: bool = next_player_round and piles[PLAYER].is_empty()
	var current_score := _position_score()
	for option in options:
		var preview := _copy_public_position()
		if option.has("from"):
			preview._move_piece(option.from, option.target)
		else:
			preview._apply_card(ENEMY, option.id, option.card, option.target, option.get("source", -1))
			# Keep the enemy from cycling between sidegrades for no board benefit.
			var slot := Cards.equipment_slot(option.card)
			if not slot.is_empty() and not equipment_at(board[option.target], slot).is_empty() \
					and preview._position_score() <= current_score:
				continue
		if preview.commanders[PLAYER].hp <= 0:
			return option
		if preview.commanders[ENEMY].hp <= 0:
			continue
		if next_player_round:
			preview.round_number += 1
			if player_draws_fatigue:
				preview._fatigue(PLAYER)

		var tempo := _enemy_tempo(option)
		var position_score: int = preview._position_score() + tempo
		# The opponent can only lower this score. Skip a branch once it cannot beat best.
		var minimum_reply_score := best_reply_score + (0 if position_score > best_position_score else 1)
		if position_score < minimum_reply_score:
			continue
		var reply_score: int = preview._score_player_reply(position_score - tempo, minimum_reply_score - tempo) + tempo
		if reply_score > best_reply_score or (reply_score == best_reply_score and position_score > best_position_score):
			best = option
			best_reply_score = reply_score
			best_position_score = position_score
	return best

func _copy_public_position() -> RefCounted:
	# The preview owns its board and has no expedition, hand, or deck data.
	var preview: RefCounted = get_script().new()
	preview.board = board.duplicate(true)
	for commander in commanders:
		preview.commanders.append(preview.board[board.find(commander)])
	preview.fatigue = fatigue.duplicate()
	preview.final_battle = final_battle
	preview.uid_serial = uid_serial
	preview.public_preview = true
	preview.relic_ids = relic_ids.duplicate()
	preview.relic_used = relic_used.duplicate(true)
	preview.equipment_played = equipment_played.duplicate()
	preview.prep = prep
	preview.round_number = round_number
	preview.turns_started = turns_started.duplicate()
	preview.player_actions = player_actions
	preview.previous_action = previous_action
	preview.ally_losses = ally_losses
	preview.enemy_losses = enemy_losses
	preview.deployments = deployments
	return preview

func _score_player_reply(position_score: int, minimum_score: int) -> int:
	if position_score == COMMANDER_DEFEAT_SCORE:
		return position_score
	# An unknown card play may leave the board intact. Evaluate the visible moves and attacks.
	var worst := position_score
	for square in board.size():
		if board[square].get("side", -1) != PLAYER:
			continue
		for target in moves(square):
			var reply := _copy_public_position()
			reply._move_piece(square, target)
			worst = mini(worst, reply._position_score())
			if worst == -COMMANDER_DEFEAT_SCORE or worst < minimum_score:
				return worst
	return worst

func _position_score() -> int:
	if commanders[PLAYER].hp <= 0:
		return COMMANDER_DEFEAT_SCORE
	if commanders[ENEMY].hp <= 0:
		return -COMMANDER_DEFEAT_SCORE
	var leader_squares := [board.find(commanders[PLAYER]), board.find(commanders[ENEMY])]
	var score := 0
	for square in board.size():
		var piece: Dictionary = board[square]
		if piece.is_empty():
			continue
		var opponent: int = leader_squares[1 - int(piece.side)]
		var distance_to_attack := maxi(0, _distance(square, opponent) - _attack_range(piece))
		var value := attack_power(piece) * 2 + (2 if square % COLS == 1 else 0)
		if piece.leader:
			value += int(piece.hp) * 6 + mini(int(piece.armor), 6) * 3 - distance_to_attack
		else:
			value += 12 + int(piece.hp) * 2 + mini(int(piece.armor), 6) * 2 - distance_to_attack * 2
		score += value if piece.side == ENEMY else -value
	return score

func _start_turn(side: int) -> void:
	turn = side
	board_action_used[side] = false
	turns_started[side] += 1
	if turns_started[side] > 1:
		_grow_mana(side)
		if side == PLAYER:
			round_number += 1
		_draw(side)
	if not _check_outcome() and side == PLAYER:
		_relic("turn_start")

func _start_turn_with_armor_feedback(side: int) -> void:
	var before: Array[Dictionary] = [] if public_preview else _card_board_snapshot()
	_start_turn(side)
	if not public_preview:
		_record_armor_gains(before, _card_board_snapshot())

func _grow_mana(side: int) -> void:
	mana_capacity[side] = mini(MANA_LIMIT, mana_capacity[side] + 1)
	mana[side] = mana_capacity[side]

func _draw(side: int, count: int = 1) -> void:
	var drawn := 0
	for i in count:
		if not piles[side].is_empty():
			hands[side].append(piles[side].pop_front())
			drawn += 1
		else:
			_fatigue(side)
			if commanders[side].hp <= 0:
				break
	if side == ENEMY and count == 1 and drawn > 0:
		_relic("enemy_draw", {"card": hands[side][-1]})
	if side == PLAYER:
		draw_count += drawn
		if drawn > 0:
			_log("开局抽 %d 张牌。" % drawn if count > 1 else "抽到「%s」。" % definition(hands[side][-1]).name)

func _fatigue(side: int) -> void:
	_begin_history("effect", side)
	var before: Array[Dictionary] = [] if public_preview else _card_board_snapshot()
	fatigue[side] += 1
	var ctx := {"amount": fatigue[side]}
	if side == PLAYER:
		_relic("fatigue", ctx)
	var damage := int(ctx.amount)
	_log("%s牌库已空，所有在场棋子各受 %d 点疲劳伤害。" % ["己方" if side == PLAYER else "敌方", damage])
	for square in board.size():
		var piece: Dictionary = board[square]
		if piece.get("side", -1) == side:
			_damage(piece, damage)
			if piece.hp <= 0:
				_remove_piece(square, {})

	if side == PLAYER and commanders[PLAYER].hp > 0:
		_relic("after_fatigue")
	if not public_preview:
		_finish_history({"title": "疲劳", "text": "%s牌库已空，每枚在场棋子承受 %d 点疲劳伤害。" % [
			"我方" if side == PLAYER else "敌方", damage], "effects": _card_effects(-1, before, _card_board_snapshot(), "", "", -1)})

func _remove_piece(square: int, context: Dictionary) -> void:
	var piece: Dictionary = board[square]
	board[square] = {}
	_log("%s倒下。" % piece.name)
	if piece.leader:
		return
	if piece.side == PLAYER:
		ally_losses += 1
		_relic("loss", {"victim": piece})
	elif not context.is_empty():
		enemy_losses += 1
		_relic("kill", context)

func _damage(piece: Dictionary, damage: int, pierce: int = 0) -> int:
	var absorbed := mini(int(piece.armor), maxi(0, damage - pierce))
	piece.armor -= absorbed
	# Spend equipment armor first so a later swap removes only unspent gear armor.
	var remaining := absorbed
	for slot in Gear.SLOTS:
		if remaining == 0:
			break
		var item: Dictionary = piece.get("gear", {}).get(slot, {})
		var used := mini(remaining, int(item.get("armor_remaining", 0)))
		if used > 0:
			item.armor_remaining -= used
			remaining -= used
	piece.hp = maxi(0, int(piece.hp) - (damage - absorbed))
	return absorbed

func _move_piece(from: int, target: int) -> void:
	var piece: Dictionary = board[from]
	var opponent: Dictionary = board[target]
	var context := _attack_context(from, target)
	if not opponent.is_empty():
		_exchange_hits(from, target, context)
		if piece.hp <= 0 or opponent.hp > 0:
			return
		_log("%s占据%s。" % [piece.name, square_name(target)])
	else:
		_log("%s走到%s。" % [piece.name, square_name(target)])
		piece.erase("ready_move")
		piece.erase("ready_diagonal")
		piece.erase("bend_move")
	board[from] = {}
	board[target] = piece
	if piece.side == PLAYER:
		_relic("move" if opponent.is_empty() else "occupy", context)
	elif not piece.leader and _row(from) < 2 and _row(target) >= 2:
		_relic("enemy_advance")
	_heal_adjacent(target)

func _attack_context(from: int, target: int) -> Dictionary:
	var unit: Dictionary = board[from]
	var victim: Dictionary = board[target]
	return {"unit": unit, "victim": victim, "from": from, "square": target, "kind": "attack",
		"distance": maxi(absi(from % COLS - target % COLS), absi(_row(from) - _row(target))),
		"armor_before": victim.get("armor", 0), "bonus": 0, "pierce": 0, "block": 0}

func _exchange_hits(from: int, target: int, strike: Dictionary) -> void:
	var attacker: Dictionary = strike.unit
	var defender: Dictionary = strike.victim
	if not public_preview:
		last_attack = _attack_presentation(from, target, strike.distance)
	if attacker.side == PLAYER:
		_relic("attack", strike)
	attacker.erase("sight")
	var damage := _hit_damage(attack_power(attacker), strike)
	var counter := {}
	if not Cards.is_ranged(attacker):
		counter = _attack_context(target, from)
		var armor_counter := int(equipment_at(defender, "armor").get("counter_bonus", 0)) if damage > 0 else 0
		var retaliation := _hit_damage(attack_power(defender) + armor_counter, counter)
		# Apply both hits before either side can trigger healing or removal.
		_apply_hit(damage, strike)
		_apply_hit(retaliation, counter)
		_finish_hit(strike)
		_finish_hit(counter)
	else:
		_apply_hit(damage, strike)
		_finish_hit(strike)
	if not public_preview:
		last_attack.merge(_hit_result(strike))
		last_attack.retaliation = {} if counter.is_empty() else _hit_result(counter)

func _attack_presentation(from: int, target: int, distance: int) -> Dictionary:
	return {"from": from, "target": target, "attacker": board[from].duplicate(true),
		"defender": board[target].duplicate(true), "distance": distance, "retaliation": {}}

func _hit_damage(base: int, context: Dictionary) -> int:
	if context.victim.side == PLAYER:
		_relic("incoming", context)
	var armor_block := int(equipment_at(context.victim, "armor").get("damage_reduction", 0))
	return maxi(0, base + mini(2, int(context.bonus)) - int(context.block) - armor_block)

func _apply_hit(damage: int, context: Dictionary) -> void:
	var victim: Dictionary = context.victim
	var old_hp: int = victim.hp
	var absorbed := _damage(victim, damage, int(context.pierce))
	context.damage = damage
	context.hp_loss = old_hp - int(victim.hp)
	context.armor_loss = absorbed
	context.hp_after = victim.hp
	context.armor_after = victim.armor
	_log("%s受到%d 点伤害%s。" % [victim.name, damage,
		"（护甲吸收 %d）" % absorbed if absorbed > 0 else ""])

func _finish_hit(context: Dictionary) -> void:
	var victim: Dictionary = context.victim
	if victim.side == PLAYER and victim.hp > 0:
		_relic("survive", context)
	if victim.side == ENEMY:
		_relic("hit", context)
	if victim.hp <= 0:
		_remove_piece(context.square, context)

func _hit_result(context: Dictionary) -> Dictionary:
	return {"damage": context.damage, "hp_loss": context.hp_loss, "armor_loss": context.armor_loss,
		"hp": context.hp_after, "armor": context.armor_after, "lethal": context.hp_after <= 0}

func _deal_hit(base: int, context: Dictionary) -> void:
	_apply_hit(_hit_damage(base, context), context)
	_finish_hit(context)

func _play_card(side: int, index: int, target: int, from: int) -> void:
	var id: String = hands[side].pop_at(index)
	if side == ENEMY:
		revealed_enemy.erase(id)
	var card := definition(id)
	var slot := Cards.equipment_slot(card)
	var previous_id := ""
	var previous: Dictionary = {}
	if not slot.is_empty():
		var piece: Dictionary = board[target]
		previous = equipment_at(piece, slot)
		previous_id = previous.get("card_id", piece.get("weapon", "") if slot == "weapon" else "")
	mana[side] -= int(card.cost)
	if not previous_id.is_empty():
		hands[side].append(previous_id)
		if side == ENEMY:
			revealed_enemy.append(previous_id)
	_apply_card(side, id, card, target, from)
	if not previous_id.is_empty():
		_log("「%s」已回到%s手牌。" % [previous.name, "敌方" if side == ENEMY else "己方"])
	if side == PLAYER and card.kind == "partner" and run.actor(id).get("joined", false) and id not in participants:
		participants.append(id)

func _apply_card(side: int, id: String, card: Dictionary, target: int, from: int = -1) -> void:
	var piece := board[target]
	match card.kind:
		"partner":
			board[target] = _piece(card, side)
			_log("%s部署到%s。" % [card.name, square_name(target)])
			if side == PLAYER:
				deployments += 1
				_relic("deploy", {"unit": board[target], "square": target})
				RelicRules.prepared_deploy(self, board[target])
			_heal_adjacent(target)
		"spell":
			if Cards.is_armor_spell(card):
				_cast_armor_spell(side, id, card, target)
			elif card.has("damage"):
				if not public_preview:
					var source := from if from >= 0 else _spell_source(side, target, card.get("cast_range", 2))
					last_attack = _attack_presentation(source, target, _distance(source, target))
					last_attack.spell = card.name
				var context := {"unit": {}, "victim": piece, "square": target, "kind": "spell",
					"id": id, "bonus": 0, "pierce": 0, "block": 0,
					"armor_before": piece.armor}
				if side == PLAYER:
					_relic("spell", context)
				_deal_hit(int(card.damage), context)
				var slowed: bool = card.get("slow", false) and piece.hp > 0
				if slowed:
					piece.slow_until = round_number + int(side == ENEMY and turns_started[PLAYER] > 0)
				if not public_preview:
					last_attack.merge(_hit_result(context))
					last_attack.slowed = slowed
			elif card.has("heal"):
				_heal(piece, int(card.heal), "spell")
			elif card.has("relocate"):
				_move_piece(from, target)
		"weapon", "armor", "accessory":
			_equip_card(side, id, card, target)

func _cast_armor_spell(side: int, id: String, card: Dictionary, target: int) -> void:
	for square in board.size():
		if square != target and not (card.get("column", false) and square % COLS == target % COLS) \
				and not (card.get("row", false) and _row(square) == _row(target)):
			continue
		var ally: Dictionary = board[square]
		if ally.get("side", -1) == side:
			ally.armor += int(card.armor)
			_heal(ally, int(card.get("heal", 0)), "armor_spell")
	if card.get("cup", false):
		var leader: Dictionary = commanders[side]
		if _neighbors(target, board.find(leader)):
			_heal(leader, 1, "armor_spell")
	_log("打出「%s」。" % card.name)
	if side == PLAYER:
		armor_spell_played = true
		_relic("armor_spell", {"unit": board[target], "square": target, "id": id})

func _equip_card(side: int, id: String, card: Dictionary, target: int) -> void:
	var piece := board[target]
	var slot := Cards.equipment_slot(card)
	var previous := equipment_at(piece, slot)
	var self_damage := int(card.get("self_damage", 0))
	if self_damage > 0:
		piece.hp -= self_damage
		_log("「%s」使%s失去 %d 点生命。" % [card.name, piece.name, self_damage])
		if piece.hp <= 0:
			_remove_piece(target, {})
			return
	var item := card.duplicate()
	item.card_id = id
	var first_equip := not equipment_played.has(id)
	equipment_played[id] = true
	item.armor_remaining = int(card.get("armor", 0)) + (int(card.get("equip_guard", 0)) if first_equip else 0)
	piece.armor = maxi(0, int(piece.armor) - int(previous.get("armor_remaining", 0))) + item.armor_remaining
	var hp_change := int(card.get("hp_bonus", 0)) - int(previous.get("hp_bonus", 0))
	if hp_change != 0:
		piece.hp_max += hp_change
		# Leaving the wearer at one life must not generate life on the next swap.
		var health := int(piece.hp) + hp_change - int(piece.get("gear_health_debt", 0))
		piece.gear_health_debt = maxi(0, 1 - health)
		piece.hp = clampi(health, 1, int(piece.hp_max))
	piece.gear[slot] = item
	if slot == "weapon":
		piece.weapon = id
	if first_equip:
		_heal(piece, int(card.get("heal", 0)), "gear")
	_log("%s装备%s。" % [piece.name, card.name])
	if side == PLAYER:
		_relic("equip", {"unit": piece, "square": target, "slot": slot, "id": id, "icon": card.get("icon", "")})

func _neighbors(a: int, b: int) -> bool:
	return a >= 0 and b >= 0 and maxi(absi(a % COLS - b % COLS), absi(_row(a) - _row(b))) == 1

func _heal(piece: Dictionary, amount: int, source: String) -> void:
	if amount <= 0 or piece.is_empty() or piece.hp <= 0 or piece.hp >= piece.hp_max:
		return
	var old := int(piece.hp)
	var context := {"unit": piece, "source": source, "amount": amount, "old_hp": old}
	if piece.side == PLAYER and source != "relic":
		_relic("heal", context)
	piece.hp = mini(int(piece.hp_max), old + int(context.amount))
	_log("%s回复 %d 点生命。" % [piece.name, int(piece.hp) - old])
	if piece.side == PLAYER and source != "relic":
		_relic("healed", context)

func _heal_adjacent(square: int) -> void:
	var piece: Dictionary = board[square]
	var healing := int(piece.get("heal", 0))
	if healing == 0:
		return
	var patient: Dictionary = {}
	var missing := 0
	for target in board.size():
		var other: Dictionary = board[target]
		if target == square or other.get("side", -1) != piece.side or maxi(absi(square % COLS - target % COLS), absi(_row(square) - _row(target))) != 1:
			continue
		if other.hp_max - other.hp > missing:
			missing = other.hp_max - other.hp
			patient = other
	_heal(patient, healing, "talent")

func _check_outcome() -> bool:
	if commanders[PLAYER].hp <= 0:
		_finish("defeat")
	elif commanders[ENEMY].hp <= 0:
		_finish("victory")
	return not outcome.is_empty()

func can_retreat() -> bool:
	return outcome.is_empty() and turn == PLAYER \
		and (not pending.has("journey_step") or Journey.current(run.data).get("kind") != "boss")

func retreat() -> bool:
	if not can_retreat():
		return false
	_finish("retreat")
	return true

func _finish(result: String) -> void:
	if not outcome.is_empty():
		return
	outcome = result
	var hero: Dictionary = run.actor("hero")
	var health_change := int(commanders[PLAYER].hp) - int(commanders[PLAYER].hp_max)
	var scaled := floori(float(health_change * hero.hp_max) / maxi(1, initial_board_hp_max))
	var on_journey := pending.has("journey_step")
	if on_journey and not final_battle and scaled < 0:
		scaled = -Journey.scale(run.data, -scaled)
	hero.hp = 0 if result == "defeat" else clampi(initial_hero_hp + scaled, 1, int(hero.hp_max))
	if result == "victory" and commanders[PLAYER].hp < commanders[PLAYER].hp_max:
		run.data.relic_effect_flags["last_battle_wounded_victory"] = true
	else:
		run.data.relic_effect_flags.erase("last_battle_wounded_victory")
	var npc: String = pending.get("npc", "")
	if result == "victory":
		if npc.is_empty():
			if not on_journey:
				run.data.tiles[position].enemies = []
				if not final_battle:
					run.data.peace[position] = true
		else:
			run.actor(npc).hp = 0
			run.data.flags["duel_won_" + npc] = true
		_grant_victory(npc)
	elif result == "retreat":
		hero.hp = maxi(1, int(hero.hp) - ceili(hero.hp_max * 0.10))
		run.retreat_party(pending.get("origin", position))
	run.data.pending_battle = {}
	if result != "victory" or final_battle:
		run.data.erase("pending_arrival")
	run.data.status = "failed" if result == "defeat" else "won" if result == "victory" and final_battle and not on_journey else "exploring"
	if result == "victory" and not on_journey:
		run.open_battle_shop()
	if result == "defeat":
		run.data.flags["failure_reason"] = "己方主战者倒下，远征在这里中断了。"
	for key in run.data.item_effect_counts.keys():
		if str(key).begins_with("uphill_ready:"):
			run.data.item_effect_counts.erase(key)
	run.note("击倒敌方主战者。" if result == "victory" else "己方主战者倒下。" if result == "defeat" else "远征队撤退。")
	if on_journey:
		Journey.current(run.data).battle_result = result
		var message := Journey.battle_resolution(run, result, commanders[ENEMY].name)
		if result == "victory" and not str(run.data.pending_victory.relic).is_empty():
			message += " 你获得了遗器「%s」。" % Relics.DATA[run.data.pending_victory.relic].name
		Journey.settle(run, message)
	var saved: Dictionary = run.save_game()
	if not saved.ok:
		run.note("战斗已结算，存档写入失败：" + str(saved.message))
	run.changed.emit()

func _grant_victory(npc: String) -> void:
	var on_journey := pending.has("journey_step")
	var key: String = pending.battle_uid if on_journey else position + ":" + npc
	var relic := ""
	var coins := 0
	var duplicate := false
	var first_reward: bool = not run.data.rewards.has(key)
	if first_reward:
		run.data.rewards[key] = true
		var base_coins := Nodes.battle_coins(int(run.data.seed), key if on_journey else position,
			Nodes.is_elite(enemy_types), final_battle)
		if on_journey and not final_battle:
			base_coins = Journey.scale(run.data, base_coins)
		coins = run.reward_coins("battle", base_coins)
		var bonus := {"amount": 0, "elite": pending.reward_tier == "elite"}
		_relic("victory", bonus)
		coins += int(bonus.amount)
		run.data.lamp_coins += coins
		duplicate = run.data.relic_seen.has(pending.relic_offer)
		relic = run.claim_relic_reward(pending.battle_uid, pending.relic_offer, "hero", position)
		_relic("loot", {"elite": pending.reward_tier == "elite", "relic": relic})
		run.data.item_revision += 1
	for id in participants:
		if not run.data.knowledge.has(id):
			run.data.knowledge[id] = {}
		if not run.data.knowledge[id].has("victories"):
			run.data.knowledge[id].victories = []
		if position not in run.data.knowledge[id].victories:
			run.data.knowledge[id].victories.append(position)
	run.data.pending_victory = {"enemies": enemy_types.size(), "opponent": commanders[ENEMY].name, "members": participants,
		"revived": [], "relic": relic, "relic_duplicate": duplicate, "coins": coins}
	if on_journey and first_reward:
		run.data.pending_victory.card_offers = run.victory_card_offers(key)

static func _row(square: int) -> int:
	return floori(float(square) / COLS)

static func _distance(a: int, b: int) -> int:
	return absi(a % COLS - b % COLS) + absi(_row(a) - _row(b))

static func square_name(square: int) -> String:
	return ("%s%s" % [["左路", "中路", "右路"][square % COLS], "后排" if _row(square) in [0, 3] else "前排"])

func _log(message: String) -> void:
	log_lines.append(message)
	if log_lines.size() > 8:
		log_lines.pop_front()

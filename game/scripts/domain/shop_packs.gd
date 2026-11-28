extends RefCounted

const Cards = preload("res://scripts/domain/card_catalog.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Economy = preload("res://scripts/domain/journey_economy.gd")
const CARD_COUNT = 5
const RELIC_COUNT = 3
const RELIC_PRICE = Economy.RELIC_PACK
const RELIC_CHANCE = 0.25
const TITLES = {"card": "行旅卡包", "relic": "遗器包"}

static func initialize(data: Dictionary) -> void:
	data.merge({"card_copies": {}, "packs_bought": 0, "pack_serial": 0})

static func grant_spell(data: Dictionary, id: String) -> bool:
	if not Cards.is_collectible_spell(id) or int(data.card_copies.get(id, 0)) >= Cards.limit(id):
		return false
	data.card_copies[id] = int(data.card_copies.get(id, 0)) + 1
	if id in Cards.UNLOCKABLE_SPELLS and id not in data.spell_collection:
		data.spell_collection.append(id)
	return true

static func restore_collection(data: Dictionary, deck: Array, legacy: bool) -> void:
	initialize(data)
	if legacy:
		for id in Cards.BASIC_SPELLS + Cards.COLLECTION_CARDS.keys() + data.spell_collection:
			data.card_copies[id] = 1
	for id in deck:
		if Cards.is_collectible_spell(id):
			data.card_copies[id] = maxi(int(data.card_copies.get(id, 0)), deck.count(id))

static func _roller(data: Dictionary, cell: String, round_number: int, purpose: String) -> RandomNumberGenerator:
	var roller := RandomNumberGenerator.new()
	roller.seed = hash("%d:%s:%d:%d:%s" % [int(data.seed), Journey.shop_key(data, cell),
		int(data.battles), round_number, purpose])
	return roller

static func relic_pool(data: Dictionary) -> Array:
	return Relics.DATA.keys().filter(func(id):
		return Relics.available_in_route(id, data.has("journey")) and relic_can_be_claimed(data, id))

static func relic_can_be_claimed(data: Dictionary, id: String) -> bool:
	return Relics.is_active(id) and (Relics.DATA[id].type == "C" or int(data.relic_inventory.get(id, 0)) == 0)

static func relic_price(id: String) -> int:
	var relic: Dictionary = Relics.DATA[id]
	var consumable: bool = relic.type == "C"
	if not Relics.is_active(id):
		return 5 if consumable else 10 # Retired relics can only sell for 2 or 4.
	return Economy.relic_price(id, consumable)

static func card_price(data: Dictionary) -> int:
	var price := Economy.FIRST_CARD_PACK if int(data.packs_bought) == 0 else Economy.CARD_PACK
	if int(data.relic_inventory.get("bargaining_counter", 0)) > 0:
		price -= 2
	if data.relic_effect_flags.has("chess_pack_discount"):
		price = maxi(Economy.PACK_DISCOUNT_FLOOR, floori(price / 2.0))
	return price

static func stock(data: Dictionary, cell: String, round_number: int) -> Dictionary:
	var pool := relic_pool(data)
	var roller := _roller(data, cell, round_number, "single-relics")
	var singles := {}
	for type in ["C", "P"]:
		var group := pool.filter(func(id): return Relics.DATA[id].type == type)
		if not group.is_empty():
			singles[group[roller.randi_range(0, group.size() - 1)]] = 1
	var remaining := pool.filter(func(id): return not singles.has(id))
	while singles.size() < 2 and not remaining.is_empty():
		singles[remaining.pop_at(roller.randi_range(0, remaining.size() - 1))] = 1
	return {"cell": cell, "stock": {}, "relic_stock": singles, "refresh_count": round_number,
		"card_pack": true, "relic_pack": not pool.is_empty() and
		_roller(data, cell, round_number, "relic-pack-stock").randf() < RELIC_CHANCE}

static func relic_entries(data: Dictionary, shop: Dictionary) -> Array:
	var pool := relic_pool(data)
	var roller := _roller(data, shop.cell, int(shop.refresh_count), "relic-pack")
	var result := []
	var passives := pool.filter(func(id): return Relics.DATA[id].type == "P")
	for index in mini(2, passives.size()):
		var id: String = passives.pop_at(roller.randi_range(0, passives.size() - 1))
		result.append(id)
		pool.erase(id)
	var consumables := pool.filter(func(id): return Relics.DATA[id].type == "C")
	if not consumables.is_empty():
		var id: String = consumables[roller.randi_range(0, consumables.size() - 1)]
		result.append(id)
		pool.erase(id)
	while result.size() < RELIC_COUNT and not pool.is_empty():
		result.append(pool.pop_at(roller.randi_range(0, pool.size() - 1)))
	return result

static func card_entries(data: Dictionary, shop: Dictionary) -> Array[Dictionary]:
	var roller := _roller(data, shop.cell, int(shop.refresh_count), "card-pack")
	var pool := Cards.collectible_spells()
	var ordinary := pool.filter(func(id): return int(Cards.definition(id).cost) <= 4)
	var finale := pool.filter(func(id): return int(Cards.definition(id).cost) >= 5)
	var entries: Array[Dictionary] = []
	for i in 3:
		entries.append({"spell": ordinary.pop_at(roller.randi_range(0, ordinary.size() - 1))})
	var terrain: String = data.tiles[shop.cell].terrain
	var gear := Gear.roll_definition(terrain, roller)
	entries.append({"gear": gear, "quality": Gear.roll_quality(roller)})
	if roller.randf() < 0.35:
		var other := Gear.roll_definition(terrain, roller,
			Gear.SLOTS.filter(func(slot): return slot != Gear.DATA[gear].slot))
		var quality := maxi(1, Gear.QUALITIES.find(Gear.roll_quality(roller)))
		entries.append({"gear": other, "quality": Gear.QUALITIES[quality]})
	else:
		entries.append({"spell": finale[roller.randi_range(0, finale.size() - 1)]})

	var owned_gear := {}
	for instance in data.gear_instances.values():
		if instance.owner.kind == "actor" and data.actors[instance.owner.id].joined:
			owned_gear[instance.definition_id] = true
	if entries.all(func(entry):
			return owned_gear.has(entry.gear) if entry.has("gear") else data.card_copies.has(entry.spell)):
		var missing := pool.filter(func(id): return not data.card_copies.has(id))
		if not missing.is_empty():
			entries[4] = {"spell": missing[roller.randi_range(0, missing.size() - 1)]}
		else:
			missing = Gear.DATA.keys().filter(func(id): return not Gear.ARMOR_ALIASES.has(id) and not owned_gear.has(id))
			if not missing.is_empty():
				entries[3] = {"gear": missing[roller.randi_range(0, missing.size() - 1)], "quality": Gear.roll_quality(roller)}
	return entries

static func valid(data: Dictionary) -> bool:
	if (not data.get("card_copies") is Dictionary or not _whole(data.get("packs_bought"))
			or not _whole(data.get("pack_serial")) or data.packs_bought > data.pack_serial):
		return false
	for id in data.card_copies:
		var count: Variant = data.card_copies[id]
		if not Cards.is_collectible_spell(id) or not _whole(count, 1) or count > Cards.limit(id):
			return false
	if not data.has("pending_pack"):
		return true
	var receipt: Variant = data.pending_pack
	if (not receipt is Dictionary or not data.has("battle_shop") or not _whole(receipt.get("id"), 1)
			or receipt.id != data.pack_serial or receipt.get("type") not in ["card", "relic"]
			or data.battle_shop.get(receipt.type + "_pack") != false
			or not receipt.get("opened") is bool or not receipt.get("entries") is Array):
		return false
	if receipt.type == "relic":
		return (receipt.entries.size() >= 1 and receipt.entries.size() <= RELIC_COUNT
			and receipt.entries.all(func(id): return id is String and Relics.is_active(id) and receipt.entries.count(id) == 1)
			and (receipt.get("selected") == "" or (receipt.opened and receipt.get("selected") in receipt.entries)))

	if (receipt.entries.size() != CARD_COUNT or not receipt.get("revealed") is Array
			or not receipt.revealed.all(func(index): return _whole(index) and index < CARD_COUNT and receipt.revealed.count(index) == 1)
			or (not receipt.opened and not receipt.revealed.is_empty())):
		return false
	var used := {}
	for index in CARD_COUNT:
		var entry: Variant = receipt.entries[index]
		if (not entry is Dictionary or not entry.get("id") is String or used.has(entry.id)
				or not entry.get("refund") is bool or not entry.get("added") is bool
				or (entry.added and (entry.refund or receipt.revealed.size() != CARD_COUNT))):
			return false
		used[entry.id] = true
		if entry.id.begins_with("gear:"):
			var gear: Dictionary = data.gear_instances.get(entry.id.trim_prefix("gear:"), {})
			if index < 3 or not gear.get("pack_bound", false) or gear.owner.kind != "actor" or entry.refund:
				return false
		elif (index == 3 or not Cards.is_collectible_spell(entry.id)
				or not _whole(entry.get("before")) or not data.card_copies.has(entry.id)
				or entry.refund != (entry.before == Cards.limit(entry.id))
				or int(data.card_copies[entry.id]) < int(entry.before) + int(not entry.refund)):
			return false
	return true

static func normalize_receipt(data: Dictionary) -> void:
	var receipt: Dictionary = data.get("pending_pack", {})
	if receipt.is_empty():
		return
	receipt.id = int(receipt.id)
	if receipt.type == "card":
		receipt.revealed = receipt.revealed.map(func(index): return int(index))
		for entry in receipt.entries:
			if entry.has("before"):
				entry.before = int(entry.before)

static func _whole(value: Variant, minimum: int = 0) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= minimum \
		and floor(float(value)) == float(value)

class_name Expedition
extends RefCounted
## Authoritative state: renderers never own or regenerate resources.
const Catalog = preload("res://scripts/domain/catalog.gd")
const Hex = preload("res://scripts/domain/hex_map.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
const Nodes = preload("res://scripts/domain/map_nodes.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const Items = preload("res://scripts/domain/expedition_items.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Packs = preload("res://scripts/domain/shop_packs.gd")
const SAVE_VERSION = 18
const LEGACY_MAP_RADIUS = 8
const REMOVED_WEATHER_CARDS = ["rain", "sun", "fog_spell"]
const REMOVED_SUPPLIES = ["salve", "ether"]
const LEGACY_STEPS_PER_DAY = 5
signal changed
var data: Dictionary = {}
var rng = RandomNumberGenerator.new()
var save_path = "user://expedition.json"
var relic_sites: Dictionary = {}
var prepared_relic := ""
const SPELL_RELICS = {"banked_ember_box": "ember_spell", "rime_thimble": "ice_spell",
	"herbal_case": "mend_spell"}
var location_names: Dictionary = {}

func new_run(seed_value: int, profession: String, use_journey: bool = false, map_id: String = Journey.DEFAULT_MAP) -> void:
	assert(Catalog.PROFESSIONS.has(profession))
	prepared_relic = ""
	var generated = Hex.generate(seed_value)
	rng.seed = seed_value ^ 0x5eed123
	data = {"version": SAVE_VERSION, "seed": seed_value, "profession": profession, "day": 1, "steps_today": 0, "tiles": generated.tiles, "start": generated.start, "boss": generated.boss, "peace": {}, "chapter": 0, "actors": {}, "explored": {}, "visited": {}, "flags": {}, "knowledge": {}, "story": {}, "rewards": {}, "choices": [], "status": "exploring", "log": [], "battles": 0, "transaction": 0, "pending_battle": {}}
	var hero_def = Catalog.PROFESSIONS[profession].duplicate(true)
	hero_def["title"] = "无名客"
	hero_def["name"] = "无名客"
	hero_def["portrait"] = "hero"
	hero_def["skill"] = "gravity"
	hero_def["attack_delivery"] = "ranged"
	hero_def["ultimate"] = "gravity_drift"
	data.actors["hero"] = _actor("hero", hero_def, generated.start, true)
	Items.initialize(data)
	data.actors.hero.inventory.trail_food = 2
	for id in Gear.LEGACY_PRICES:
		data.actors.hero.equipment[Gear.DATA[id].slot] = Items.add_gear(data, id, "common", "actor", "hero")
	Items.add_gear(data, "frontier_guard_weapon", "common", "actor", "hero")
	data.starter_loadout = true
	data.spell_collection = Cards.STARTER_SPELLS.duplicate()
	Packs.restore_collection(data, starter_card_deck(), false)
	for id in Catalog.COMPANIONS:
		var location = ""
		for k in data.tiles:
			if data.tiles[k].npc == id:
				location = k
		data.actors[id] = _actor(id, Catalog.COMPANIONS[id], location, false)
		data.story[id] = {"relation": "unmet", "result": "E0", "met": false}
	_initialize_relics()
	_initialize_nodes(true, generated.opening_route, generated.opening_supply)
	Items.stock(data, false)
	reveal(generated.start)
	if use_journey:
		Journey.begin(self, map_id)
	note("砂港没有天亮。你背起拒收回执，沿灯路去钟心。")

func collect_atlas_mark(chapter: int, index: int) -> bool:
	return Journey.collect_atlas_mark(self, chapter, index)

func migrate_to_journey() -> Dictionary:
	if data.has("journey"):
		return success()
	if data.has("pending_pack"):
		return fail("请先完成已购卡包或遗器包。")
	var archive: String = save_path + ".legacy-map.bak"
	if FileAccess.file_exists(save_path) and not FileAccess.file_exists(archive):
		if DirAccess.copy_absolute(save_path, archive) != OK:
			return fail("无法备份旧地图存档，请检查存档目录后重试。")
	var previous := data.duplicate(true)
	Journey.begin(self)
	var saved := save_game()
	if not saved.ok:
		data = previous
	return saved

func _actor(id: String, definition: Dictionary, position: String, joined: bool) -> Dictionary:
	var result = definition.duplicate(true)
	result.merge({"id": id, "position": position, "joined": joined, "hp_max": definition.hp, "mp_max": definition.mp, "energy": 0, "inventory": {}, "equipment": {"weapon": "", "armor": "", "accessory": ""}, "shield": 0, "slow": 0, "guard": false}, true)
	return result

func actor(id: String) -> Dictionary:
	return data.get("actors", {}).get(id, {})

func joined_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in data.actors:
		if data.actors[id].joined:
			ids.append(id)
	return ids

func same_cell(position: String, healthy: bool = false) -> Array[String]:
	var ids: Array[String] = []
	for id in joined_ids():
		if actor(id).position == position and (not healthy or actor(id).hp > 0):
			ids.append(id)
	return ids

func _relocate_party(destination: String) -> void:
	for id in joined_ids():
		actor(id).position = destination

func retreat_party(destination: String) -> void:
	_relocate_party(destination)
	data.route_records.clear()

func stat(id: String, field: String) -> int:
	var a = actor(id)
	var value = int(a.get(field, 0))
	for uid in a.equipment.values():
		if not uid.is_empty():
			value += Gear.bonus(data.gear_instances[uid], field)
	return value

func gear_owned(kind: String, id: String) -> Array:
	var result: Array = []
	for uid in data.gear_instances:
		if data.gear_instances[uid].owner == {"kind": kind, "id": id}:
			result.append(uid)
	return result

func equipped_definition(id: String, slot: String) -> String:
	var uid: String = actor(id).equipment.get(slot, "")
	return str(data.gear_instances.get(uid, {}).get("definition_id", ""))

func set_count(id: String, set_id: String) -> int:
	var count = 0
	for slot in Gear.SLOTS:
		var definition = Gear.DATA.get(equipped_definition(id, slot), {})
		if definition.get("set_id") == set_id:
			count += 1
	return count

func gear_trade(id: String, uid: String, buying: bool, voucher: String = "") -> Dictionary:
	var check = _shop_access(id)
	if not check.ok:
		return check
	if buying:
		return fail("商店的装备牌由行旅卡包获得。")
	if data.has("pending_pack"):
		return fail("请先完成已购卡包或遗器包。")
	var a = actor(id)
	var instance = data.gear_instances.get(uid, {})
	if instance.get("owner") != {"kind": "actor", "id": id} or instance.get("pack_bound", false):
		return fail("这件装备当前无法交易。")
	var quote = item_quote(Gear.price(instance), "shop_sell", uid, voucher)
	if not quote.ok:
		return quote
	data.lamp_coins += quote.price
	instance.owner = {"kind": "shop", "id": a.position}
	if data.has("card_deck"):
		data.card_deck.erase("gear:" + uid)
	for slot in a.equipment:
		if a.equipment[slot] == uid:
			a.equipment[slot] = ""
	_commit_price(quote)
	return _item_result("卖出「%s」，%d 灯铢。" % [Gear.label(instance), quote.price])

func gear_transfer(id: String, target: String, uid: String) -> Dictionary:
	var a = actor(id)
	var b = actor(target)
	var instance = data.gear_instances.get(uid, {})
	if data.status != "exploring" or not data.pending_battle.is_empty() or a.is_empty() or b.is_empty() \
			or id == target or not a.joined or not b.joined or a.position != b.position or same_cell(a.position, true).is_empty():
		return fail("同一地块得有能行动的队员帮忙，才能交接装备。")
	if instance.get("owner") != {"kind": "actor", "id": id} or uid in a.equipment.values():
		return fail("只能交接自己持有且已卸下的装备。")
	instance.owner.id = target
	return _item_result("已交接「%s」。" % Gear.label(instance))

func item_quote(base: int, channel: String, _uid: String = "", voucher: String = "", _used_claims: Array = []) -> Dictionary:
	if not voucher.is_empty():
		return fail("这件遗器可在开战前携带。")
	var price := floori(base * 0.4) if channel == "shop_sell" else base
	return {"ok": true, "price": price, "claims": [], "voucher": ""}

func _commit_price(quote: Dictionary) -> void:
	for key in quote.claims:
		data.item_effect_counts[key] = 1
	if not quote.voucher.is_empty():
		_remove_relic(quote.voucher)

func _item_result(message: String) -> Dictionary:
	data.item_revision += 1
	data.route_records.clear()
	note(message)
	changed.emit()
	return {"ok": true, "message": message}

func commit_item_operation(operation_id: String, revision: int, action: Callable) -> Dictionary:
	if operation_id.is_empty():
		return fail("这次操作没能确认，请重新试一次。")
	var previous = data.last_item_operation
	if previous.get("id") == operation_id:
		return previous.result.duplicate(true)
	if revision != int(data.item_revision):
		return fail("物品或价格已变化，请重新确认。")
	var result: Dictionary = action.call()
	if result.ok:
		data.last_item_operation = {"id": operation_id, "result": result.duplicate(true)}
	return result

func reveal(position: String) -> void:
	data.visited[position] = true
	_reveal_sight(position)

func _reveal_sight(position: String) -> void:
	data.explored[position] = true
	for k in Hex.neighbors(position, data.tiles):
		data.explored[k] = true
		if has_relic("telescope"):
			for outer in Hex.neighbors(k, data.tiles):
				data.explored[outer] = true

func _initialize_relics() -> void:
	relic_sites = Relics.exploration_sites(data.tiles, int(data.seed))

func _initialize_nodes(rebalance: bool = false, opening_route: Array = [], opening_supply: String = "") -> void:
	data.merge({"lamp_coins": Nodes.STARTING_COINS})
	if not data.has("nodes"):
		data.nodes = Nodes.generate(data.tiles, int(data.seed), relic_sites, data.rewards, {}, opening_supply)
	Nodes.replace_retired_nodes(data)
	Nodes.merge_supplies(data)
	if not opening_route.is_empty():
		Nodes.place_opening_battles(data, opening_route)
	if rebalance:
		Nodes.raise_elite_share(data)
	location_names.clear()
	var by_title: Dictionary = {}
	var cells = data.nodes.keys()
	cells.sort()
	for cell in cells:
		var tile = data.tiles[cell]
		var title: String = "退件所" if tile.site == "start" else Nodes.story(node_at(cell)).get("location", Catalog.terrain_name(tile.base_terrain))
		if not by_title.has(title):
			by_title[title] = []
		by_title[title].append(cell)
	for title in by_title:
		var matches: Array = by_title[title]
		for index in matches.size():
			location_names[matches[index]] = title if matches.size() == 1 else "%s %d" % [title, index + 1]

func node_at(cell: String) -> Dictionary:
	return data.nodes.get(cell, {})

func location_name(cell: String) -> String:
	if cell == data.boss and boss_known():
		return "盖章人"
	return location_names.get(cell, Catalog.terrain_name(data.tiles[cell].terrain))

func _node_access(id: String) -> Dictionary:
	var check = _map_action(id)
	if not check.ok:
		return check
	var tile = data.tiles[actor(id).position]
	if not tile.enemies.is_empty():
		return fail("这里还有危险，先清掉敌人。")
	return success()

func shop_refresh_cost(cell: String) -> int:
	return int(shop_at(cell).get("refresh_count", 0)) + 1

func shop_at(cell: String) -> Dictionary:
	var shop: Dictionary = data.get("battle_shop", {})
	return shop if shop.get("cell") == cell else {}

func _shop_access(id: String) -> Dictionary:
	var trader := actor(id)
	var journey_shop := Journey.shop_active(data)
	if trader.is_empty() or not trader.joined or trader.hp <= 0 or data.status not in ["exploring", "won"] \
			or shop_at(trader.position).is_empty() \
			or (not journey_shop and (not data.has("pending_victory") or not data.tiles[trader.position].enemies.is_empty())):
		return fail("商店当前不可用。")
	return success()

func open_battle_shop() -> void:
	if not data.has("battle_shop") and (Journey.shop_active(data) or (not data.has("journey") and data.has("pending_victory"))):
		Items.open_battle_shop(data, actor("hero").position)

func close_battle_shop() -> void:
	if not data.has("battle_shop"):
		return
	for uid in gear_owned("shop", data.battle_shop.cell):
		data.gear_instances.erase(uid)
	data.erase("battle_shop")
	data.erase("pending_pack")

func refresh_shop(id: String) -> Dictionary:
	var check := _shop_access(id)
	if not check.ok:
		return check
	if data.has("pending_pack"):
		return fail("请先完成已购卡包或遗器包。")
	var cell: String = actor(id).position
	var cost := shop_refresh_cost(cell)
	if int(data.lamp_coins) < cost:
		return fail("灯铢不足，刷新需要 %d 灯铢。" % cost)
	data.lamp_coins -= cost
	Items.refresh_shop(data, cell, gear_owned("shop", cell), cost)
	return _item_result("货物已刷新，花费 %d 灯铢。" % cost)

func shop_quote(base: int, buying: bool, amount: int = 1, uid: String = "", voucher: String = "") -> Dictionary:
	if amount < 1:
		return fail("请选择有效的交易数量。")
	var channel := "shop_buy" if buying else "shop_sell"
	var quote := item_quote(base, channel, uid, voucher)
	if not quote.ok:
		return quote
	var next_price: int = item_quote(base, channel, uid, "", quote.claims).price
	quote.unit_price = quote.price
	quote.additional_unit_price = next_price
	quote.price += next_price * (amount - 1)
	return quote

func trade(id: String, item: String, buying: bool, voucher: String = "", amount: int = 1) -> Dictionary:
	var check = _shop_access(id)
	if not check.ok:
		return check
	if data.has("pending_pack"):
		return fail("请先完成已购卡包或遗器包。")
	var trader = actor(id)
	var node := shop_at(trader.position)
	if Gear.DATA.has(item):
		return fail("请选择具体装备。")
	var is_relic = Relics.DATA.has(item)
	if (is_relic and buying and not Relics.is_active(item)) or (not is_relic and not Nodes.PRICES.has(item)):
		return fail("商摊无法交易这种物品。")
	if buying and not is_relic:
		return fail("商店当前出售卡包和遗器。")
	var stock: Dictionary = node.relic_stock if is_relic else node.stock
	var inventory: Dictionary = data.relic_inventory if is_relic else trader.inventory
	var owned: int = int(inventory.get(item, 0))
	var base := Packs.relic_price(item) if is_relic else int(Nodes.PRICES[item])
	var quote := shop_quote(base, buying, amount, "", voucher)
	if not quote.ok:
		return quote
	if buying:
		if Relics.DATA[item].type == "P" and (owned > 0 or amount != 1):
			return fail("已经持有这件常驻遗器。")
		if int(stock.get(item, 0)) < amount:
			return fail("库存不足。")
		if data.lamp_coins < quote.price:
			return fail("灯铢不足。")
		stock.erase(item)
		data.lamp_coins -= quote.price
		if is_relic:
			grant_relic(item, id, trader.position, "", "", amount)
		else:
			inventory[item] = owned + amount
	else:
		if owned < amount:
			return fail("可出售的数量不足。")
		if is_relic:
			_remove_relic(item, amount)
		else:
			inventory[item] = owned - amount
		data.lamp_coins += quote.price
	_commit_price(quote)
	var name: String = Relics.DATA[item].name if is_relic else Catalog.item_name(item)
	if amount > 1:
		name += " ×%d" % amount
	return _item_result("%s「%s」，%d 灯铢。" % ["买入" if buying else "卖出", name, quote.price])

func reward_coins(_source: String, base: int) -> int:
	return base

func has_relic(id: String) -> bool:
	return int(data.relic_inventory.get(id, 0)) > 0 and Relics.is_active(id) and Relics.DATA[id].type == "P"

func passive_relic_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in data.relic_inventory:
		if has_relic(id):
			ids.append(id)
	ids.sort()
	return ids

func relic_intro() -> Dictionary:
	return data.relic_intros[0] if not data.relic_intros.is_empty() else {}

func relic_offer(source: String, candidates: Array, chance: float) -> String:
	var active = candidates.filter(Relics.is_active)
	var pool = active.filter(func(id): return not data.relic_seen.has(id))
	if pool.is_empty():
		pool = active
	if pool.is_empty():
		return ""
	pool.sort()
	var roller = RandomNumberGenerator.new()
	roller.seed = hash("relic:4:%d:%s" % [int(data.seed), source])
	if chance < 1.0 and roller.randf() >= chance:
		return ""
	return pool[roller.randi_range(0, pool.size() - 1)]

func roll_relic(source: String, candidates: Array, chance: float, finder: String, position: String) -> String:
	if data.relic_claims.has(source):
		return ""
	return claim_relic_reward(source, relic_offer(source, candidates, chance), finder, position)

func claim_relic_reward(source: String, relic: String, finder: String, position: String) -> String:
	if data.relic_claims.has(source):
		return ""
	var delivered = relic if grant_relic(relic, finder, position) else ""
	data.relic_claims[source] = {"success": not delivered.is_empty(), "relic_id": delivered, "delivered": true}
	return delivered

func grant_relic(id: String, finder: String, position: String, npc: String = "", lead: String = "", amount: int = 1) -> bool:
	if not Relics.is_active(id):
		return false
	var first = not data.relic_seen.has(id)
	var unlocks_sight := not data.has("journey") and id == "telescope" and not has_relic(id)
	data.relic_seen[id] = true
	data.relic_inventory[id] = int(data.relic_inventory.get(id, 0)) + amount
	data.item_revision += 1
	var new_sight: Array = _refresh_relic_sight() if unlocks_sight else []
	if first:
		var spell: String = SPELL_RELICS.get(id, "")
		if not spell.is_empty():
			unlock_spell(spell)
		data.relic_intros.append({"id": id, "finder": finder, "position": position, "npc": npc, "lead": lead, "stage": 0, "new_sight": new_sight})
	note("远征队获得遗器「%s」。" % Relics.DATA[id].name)
	return true

func _refresh_relic_sight() -> Array:
	var previous = data.explored.duplicate()
	for member in joined_ids():
		if actor(member).hp > 0:
			_reveal_sight(actor(member).position)
	return data.explored.keys().filter(func(cell): return not previous.has(cell))

func _remove_relic(id: String, amount: int = 1) -> void:
	data.relic_inventory[id] -= amount
	if data.relic_inventory[id] == 0:
		data.relic_inventory.erase(id)
		if id == "uphill_kneepad":
			for key in data.item_effect_counts.keys():
				if str(key).begins_with("uphill_ready:"):
					data.item_effect_counts.erase(key)

func join_companion(id: String, recruiter_id: String = "") -> Dictionary:
	if not data.actors.has(id) or id == "hero":
		return fail("没有这位伙伴。")
	var a = actor(id)
	if a.hp <= 0:
		return fail("对方伤得很重。到他身边救治后，再跟他交谈。")
	var local_crew = same_cell(a.position, true)
	if local_crew.is_empty() or (not recruiter_id.is_empty() and recruiter_id not in local_crew):
		return fail("走到同一地块才能交谈。")
	if a.joined:
		return fail("已经同行。")
	a.joined = true
	if has_relic("telescope"):
		_reveal_sight(a.position)
	data.story[id].relation = "joined"
	data.story[id].met = true
	note("%s 加入远征队。" % a.name)
	var source = "recruit:" + id
	var gift := ""
	for relic in Relics.DATA:
		if Relics.is_active(relic) and Relics.DATA[relic].source == source:
			gift = claim_relic_reward(source, relic, id, a.position)
			break
	return {"ok": true, "relic": gift}

func recruit_shop_offers(cell: String) -> Array:
	if shop_at(cell).is_empty():
		return []
	var stock: Array = ["grit", "lorne", "eve"]
	if data.has("journey") or int(data.battles) != 1:
		var roster := Catalog.COMPANIONS.keys()
		var priority := {}
		var seed_key: String = data.journey.seed if data.has("journey") else str(data.seed)
		for id in roster:
			priority[id] = hash("recruits:%s:%s" % [seed_key, id])
		roster.sort_custom(func(a, b): return a < b if priority[a] == priority[b] else priority[a] < priority[b])
		var offset := int(data.journey.step) * 3 if data.has("journey") else (int(data.battles) - 2) * 3
		stock = []
		for i in roster.size():
			var id: String = roster[posmod(offset + i, roster.size())]
			if not actor(id).joined and actor(id).hp > 0:
				stock.append(id)
				if stock.size() == 3:
					break
	var local: String = data.tiles[cell].npc
	if not local.is_empty() and local not in stock:
		stock.push_front(local)
	return stock.filter(func(id): return not actor(id).joined and actor(id).hp > 0)

func recruit_shop_price(cell: String) -> int:
	var introductory := data.has("journey") or int(data.battles) == 1
	return 6 if not shop_at(cell).is_empty() and introductory and joined_ids().size() == 1 else Cards.RECRUIT_PRICE

func recruit_quote(id: String) -> Dictionary:
	var check := _shop_access("hero")
	if not check.ok:
		return check
	if data.has("pending_pack"):
		return fail("请先完成已购卡包或遗器包。")
	var cell: String = actor("hero").position
	if id not in recruit_shop_offers(cell):
		return fail("这位伙伴当前不在战后招募名单里。")
	if data.has("pending_story_rewards"):
		return fail("请先领取本次奖励。")
	var price := recruit_shop_price(cell)
	if data.lamp_coins < price:
		return fail("还差 %d 灯铢。" % (price - int(data.lamp_coins)))
	return {"ok": true, "price": price}

func recruit_companion(id: String) -> Dictionary:
	var quote := recruit_quote(id)
	if not quote.ok:
		return quote
	var previous := data.duplicate(true)
	data.lamp_coins -= quote.price
	actor(id).position = actor("hero").position
	var result := join_companion(id, "hero")
	if not result.ok:
		data = previous
		return result
	var added_card := add_companion_card(id)
	if not result.relic.is_empty():
		data.pending_story_rewards = {"source": "招募 · " + actor(id).name,
			"items": [{"kind": "relic", "id": result.relic, "count": 1}]}
	var saved := _save_companion_purchase(previous)
	if saved.ok:
		saved.message = "%s已入队。" % actor(id).name
		if added_card:
			saved.message += "伙伴牌已加入卡组。"
	return saved

func add_companion_card(id: String) -> bool:
	var deck := card_deck()
	var added := id not in deck
	if added:
		deck.append(id)
	data.card_deck = deck
	return added

func _save_companion_purchase(previous: Dictionary) -> Dictionary:
	data.item_revision += 1
	var saved := save_game()
	if not saved.ok:
		data = previous
		return saved
	changed.emit()
	return saved

func transfer(from_id: String, to_id: String, item: String, amount: int) -> Dictionary:
	if data.status != "exploring":
		return fail("战斗期间不能整理地图背包。")
	var source = actor(from_id)
	var target = actor(to_id)
	if source.is_empty() or target.is_empty() or not source.joined or not target.joined or source.position != target.position:
		return fail("只能在同一地块交接物品。")
	if same_cell(source.position, true).is_empty():
		return fail("同一地块得有能行动的队员帮忙，才能整理物品。")
	if amount <= 0 or int(source.inventory.get(item, 0)) < amount:
		return fail("持有数量不足。")
	if item in source.equipment.values():
		return fail("请先卸下装备。")
	source.inventory[item] -= amount
	target.inventory[item] = int(target.inventory.get(item, 0)) + amount
	data.item_revision += 1
	note("%s 将 %s ×%d 交给 %s。" % [source.name, Catalog.item_name(item), amount, target.name])
	changed.emit()
	return success()

func equip(id: String, uid: String) -> Dictionary:
	var check = _map_action(id)
	if not check.ok:
		return check
	var a = actor(id)
	var item = data.gear_instances.get(uid, {})
	if item.get("owner") != {"kind": "actor", "id": id}:
		return fail("该角色不持有此装备。")
	var slot: String = Gear.DATA[item.definition_id].slot
	a.equipment[slot] = "" if a.equipment[slot] == uid else uid
	return _item_result("已更新装备。")

func check_global_failure() -> bool:
	for id in joined_ids():
		if actor(id).hp > 0:
			return false
	data.status = "failed"
	data.flags["failure_reason"] = "全体重伤，已没有可行动的救援者。"
	return true

func war_god_stats() -> Dictionary:
	var result = Catalog.ENEMIES.war_god.duplicate(true)
	var calm = mini(12, data.peace.size())
	result.hp -= calm * 3
	result.attack -= calm
	return result

func boss_known() -> bool:
	return int(data.chapter) >= 4

func exploration_percent() -> int:
	if data.has("journey"):
		return 100 if data.status == "won" else floori(100.0 * int(data.journey.step) / (data.journey.route.size() - 1))
	return floori(100.0 * data.explored.size() / maxi(1, data.tiles.size()))

func _map_action(id: String) -> Dictionary:
	if data.is_empty() or data.status != "exploring" or not data.pending_battle.is_empty():
		return fail("当前不能执行探索行动。")
	var a = actor(id)
	if a.is_empty() or not a.joined or a.hp <= 0:
		return fail("该角色无法行动。")
	return success()

func card_deck() -> Array:
	return data.card_deck.duplicate() if data.has("card_deck") else starter_card_deck()

func starter_card_deck() -> Array:
	return _convert_gear_cards(Cards.DEFAULT_DECK if data.get("starter_loadout", false) else Cards.LEGACY_DECK)

func _convert_gear_cards(deck: Array) -> Array:
	const DEFINITIONS = {"blade": ["trail_blade"], "pike": ["frontier_guard_weapon"],
		"coat": ["padded_coat", "lamp_charm"], "charm": ["lamp_charm"]}
	var result: Array = []
	var used: Array = []
	var carried := gear_owned("actor", "hero")
	carried.sort_custom(func(a, b): return int(a) < int(b))
	for card in deck:
		if not DEFINITIONS.has(card):
			result.append(card)
			continue
		var found := false
		for definition in DEFINITIONS[card]:
			for uid in carried:
				if data.gear_instances[uid].definition_id == definition and uid not in used:
					used.append(uid)
					result.append("gear:" + uid)
					found = true
					break
			if found:
				break
	return result

func _replace_old_support_cards() -> void:
	var deck: Array = data.card_deck
	var slots := deck.size()
	data.card_deck = deck.filter(func(card): return not Cards.SUPPORT.has(card))
	if slots == data.card_deck.size():
		return
	for card in _convert_gear_cards(Cards.LEGACY_DECK):
		if data.card_deck.size() == slots:
			break
		if data.card_deck.count(card) < Cards.limit(card):
			data.card_deck.append(card)

func unlock_spell(id: String) -> bool:
	if id not in Cards.UNLOCKABLE_SPELLS or id in data.spell_collection:
		return false
	data.spell_collection.append(id)
	if data.has("card_copies"):
		data.card_copies[id] = maxi(1, int(data.card_copies.get(id, 0)))
	note("牌库解锁「%s」。" % Cards.ACTIONS[id].name)
	return true

func pack_preview(cell: String) -> String:
	var shop := shop_at(cell)
	if not has_relic("market_window") or not shop.get("card_pack", false):
		return ""
	var names := PackedStringArray()
	for entry in Packs.card_entries(data, shop):
		names.append(Gear.display_name(entry.gear) if entry.has("gear") else Cards.definition(entry.spell).name)
	return "\n市窗木框预览：%s" % "、".join(names)

func buy_pack(id: String, type: String) -> Dictionary:
	var check := _shop_access(id)
	if not check.ok:
		return check
	if data.has("pending_pack"):
		return fail("请先完成已购卡包或遗器包。")
	var shop := shop_at(actor(id).position)
	if not Packs.TITLES.has(type) or not shop.get(type + "_pack", false):
		return fail("这一轮没有可买的包。")
	var price := Packs.card_price(data) if type == "card" else Packs.RELIC_PRICE
	if data.lamp_coins < price:
		return fail("灯铢不足。")
	var previous := data.duplicate(true)
	var entries: Array = Packs.relic_entries(data, shop) if type == "relic" else _deliver_card_pack(shop)
	if entries.is_empty():
		return fail("当前没有可获得的遗器。")
	data.lamp_coins -= price
	shop[type + "_pack"] = false
	if type == "card":
		data.packs_bought += 1
		data.relic_effect_flags.erase("chess_pack_discount")
	else:
		shop.relic_pack_sold = true
	data.pack_serial += 1
	data.pending_pack = {"id": data.pack_serial, "type": type, "entries": entries, "opened": false,
		"selected": "", "revealed": []}
	return _save_pack(previous, "购入「%s」，花费 %d 灯铢。" % [Packs.TITLES[type], price])

func _deliver_card_pack(shop: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for choice in Packs.card_entries(data, shop):
		if choice.has("gear"):
			var uid := Items.add_gear(data, choice.gear, choice.quality, "actor", "hero")
			data.gear_instances[uid].pack_bound = true
			entries.append({"id": "gear:" + uid, "refund": false, "added": false})
		else:
			var id: String = choice.spell
			var before := int(data.card_copies.get(id, 0))
			var refund := not Packs.grant_spell(data, id)
			entries.append({"id": id, "before": before, "refund": refund, "added": false})
	return entries

func _pack_receipt(number: int, type: String = "") -> Dictionary:
	var receipt: Dictionary = data.get("pending_pack", {})
	return receipt if receipt.get("id") == number and (type.is_empty() or receipt.type == type) else {}

func open_pack(number: int) -> Dictionary:
	var receipt := _pack_receipt(number)
	if receipt.is_empty():
		return fail("这一包已经处理完毕。")
	if receipt.opened:
		return success()
	var previous := data.duplicate(true)
	receipt.opened = true
	return _save_pack(previous)

func reveal_pack_cards(number: int, indices: Array) -> Dictionary:
	var receipt := _pack_receipt(number, "card")
	if receipt.is_empty() or not receipt.opened \
			or not indices.all(func(index): return index is int and index >= 0 and index < Packs.CARD_COUNT):
		return fail("当前无法翻开这些卡牌。")
	if indices.all(func(index): return index in receipt.revealed):
		return success()
	var previous := data.duplicate(true)
	for index in indices:
		if index not in receipt.revealed:
			receipt.revealed.append(index)
	if receipt.revealed.size() == Packs.CARD_COUNT:
		data.lamp_coins += receipt.entries.filter(func(entry): return entry.refund).size()
	return _save_pack(previous)

func add_pack_card(number: int, index: int) -> Dictionary:
	var receipt := _pack_receipt(number, "card")
	if receipt.is_empty() or receipt.revealed.size() != Packs.CARD_COUNT or index < 0 or index >= Packs.CARD_COUNT:
		return fail("请先翻开这一包的卡牌。")
	var entry: Dictionary = receipt.entries[index]
	if entry.added:
		return success()
	if entry.refund:
		return fail("这张重复牌已折为灯铢。")
	var deck := card_deck() + [entry.id]
	if not Cards.valid_deck(deck, data.actors, false, data):
		return fail("卡组中已放入可用的所有份数。")
	var previous := data.duplicate(true)
	entry.added = true
	data.card_deck = deck
	return _save_pack(previous, "已将「%s」加入卡组。" % Cards.owned_definition(entry.id, data).name)

func select_pack_relic(number: int, id: String) -> Dictionary:
	var receipt := _pack_receipt(number, "relic")
	if receipt.is_empty() or not receipt.opened or id not in receipt.entries:
		return fail("请选择包内的一件遗器。")
	if receipt.selected == id:
		return success()
	var previous := data.duplicate(true)
	receipt.selected = id
	return _save_pack(previous)

func finish_pack(number: int) -> Dictionary:
	var receipt := _pack_receipt(number)
	if receipt.is_empty():
		return fail("这一包已经处理完毕。")
	var previous := data.duplicate(true)
	var message := "行旅卡包已结算。"
	if receipt.type == "card":
		if receipt.revealed.size() != Packs.CARD_COUNT:
			return fail("请先翻开五张卡。")
	else:
		var id: String = receipt.selected
		if not receipt.opened or id.is_empty() or id not in Packs.relic_pool(data):
			return fail("请选择可获得的遗器。")
		grant_relic(id, "hero", actor("hero").position)
		if Relics.DATA[id].type == "P":
			data.battle_shop.relic_stock.erase(id)
		message = "已获得「%s」。" % Relics.DATA[id].name
	data.erase("pending_pack")
	return _save_pack(previous, message)

func _save_pack(previous: Dictionary, message: String = "") -> Dictionary:
	data.item_revision += 1
	if not message.is_empty():
		note(message)
	var saved := save_game()
	if not saved.ok:
		data = previous
		return saved
	changed.emit()
	return {"ok": true, "message": message}

func preparation_options() -> Array[String]:
	var result: Array[String] = []
	for id in Relics.ChessRelics.PREPARATIONS:
		if int(data.relic_inventory.get(id, 0)) > 0:
			result.append(id)
	return result

func consume_prepared_relic(id: String) -> void:
	if not id.is_empty() and int(data.relic_inventory.get(id, 0)) > 0:
		_remove_relic(id)
		data.item_revision += 1
	prepared_relic = ""

func save_card_deck(deck: Array) -> Dictionary:
	if data.status != "exploring" or not Cards.valid_deck(deck, data.actors, false, data):
		return fail("这套牌组无法保存。")
	var previous: Variant = data.get("card_deck")
	data.card_deck = deck.duplicate()
	var saved := save_game()
	if not saved.ok:
		if previous == null:
			data.erase("card_deck")
		else:
			data.card_deck = previous
	return saved

func victory_card_offers(battle_id: String) -> Array[String]:
	var pool := Cards.collectible_spells().filter(func(id): return Cards.limit(id, data) < Cards.limit(id))
	var roller := RandomNumberGenerator.new()
	roller.seed = hash("%d:victory-cards:%s" % [int(data.seed), battle_id])
	var offers: Array[String] = []
	while not pool.is_empty() and offers.size() < Cards.VICTORY_OFFER_SIZE:
		offers.append(pool.pop_at(roller.randi_range(0, pool.size() - 1)))
	return offers

func victory_card_pending() -> bool:
	var receipt: Dictionary = data.get("pending_victory", {})
	return not receipt.get("card_offers", []).is_empty() and not receipt.has("card_reward")

func resolve_victory_card(id: String) -> Dictionary:
	if not victory_card_pending() or data.status not in ["exploring", "won"]:
		return fail("这场战斗的卡牌奖励已经结算。")
	var receipt: Dictionary = data.pending_victory
	var deck := card_deck()
	var previous := data.duplicate(true)
	if not id.is_empty():
		if id not in receipt.card_offers or not Packs.grant_spell(data, id):
			return fail("请选择本场战斗提供的卡牌。")
		deck.append(id)
		if not Cards.valid_deck(deck, data.actors, false, data):
			data = previous
			return fail("这张卡牌现在无法加入卡组。")
	if not id.is_empty():
		data.card_deck = deck
	receipt.card_reward = id
	var saved := save_game()
	if not saved.ok:
		data = previous
	return saved

func save_game(path: String = "") -> Dictionary:
	if path.is_empty():
		path = save_path
	if data.is_empty() or data.status == "battle":
		return fail("现在还不能存档，等当前操作结束后再试。")
	data.rng_state = str(rng.state)
	data.transaction += 1
	var temporary = path + ".tmp"
	var file = FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return fail("无法写入存档。")
	file.store_string(JSON.stringify(data))
	file.close()
	# Preserve a last known-good backup; replacement is on the same volume.
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	var error = DirAccess.rename_absolute(temporary, path)
	if error != OK:
		return fail("没能更新存档，旧存档还在。")
	return success()

func load_game(path: String = "") -> Dictionary:
	if path.is_empty():
		path = save_path
	if not FileAccess.file_exists(path):
		return fail("还没有远征存档。")
	var json = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return fail("存档损坏了，原来的文件还在。")
	var loaded: Dictionary = json.data
	if not _whole_number(loaded.get("version", -1)) or int(loaded.version) not in [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, SAVE_VERSION] or not loaded.has_all(["actors", "tiles", "rng_state", "day", "explored", "status"]):
		return fail("存档版本不兼容，或者进度记录不完整。")
	if int(loaded.version) >= 4 and (not loaded.get("relic_seen") is Dictionary or not loaded.get("nodes") is Dictionary):
		return fail("遗器发现记录无效。")
	if int(loaded.version) < 6 and loaded.get("card_deck") is Array and loaded.actors is Dictionary:
		loaded.card_deck = Cards.migrate_deck(loaded.card_deck, loaded.actors)
	if int(loaded.version) < 11:
		_remove_battle_weather(loaded)
	if int(loaded.version) < 16:
		_migrate_enhancements(loaded)
	# A seven-stop whale route cannot safely map to the new boss/ending checkpoints.
	# Leave its file untouched so it remains playable with the previous version.
	if loaded.get("journey") is Dictionary and loaded.journey.get("route") is Array and loaded.journey.route.size() == 7:
		return fail("这是旧版七段旅途存档。请开启《明日欠收》新旅途；旧文件尚未改动，可用旧版本继续。")
	var invalid = _validate_save(loaded)
	if invalid != "":
		return fail("存档内容无效：" + invalid + "。旧文件没有被覆盖。")
	if int(loaded.version) == 3:
		if not loaded.has("nodes"):
			var sites = Relics.exploration_sites(loaded.tiles, int(loaded.seed))
			loaded.nodes = Nodes.generate(loaded.tiles, int(loaded.seed), sites, loaded.rewards, loaded.get("relic_checks", {}))
			loaded.merge({"lamp_coins": Nodes.STARTING_COINS})
		Items.migrate(loaded)
	if int(loaded.version) < 5:
		_migrate_travel(loaded)
	if loaded.has("journey") and not Journey.valid(loaded):
		return fail("途中抉择记录无效，原来的存档还在。")
	if not Items.validate(loaded):
		return fail("存档中的装备或遗器记录无效。")
	var old_shop := int(loaded.version) < 17
	if old_shop:
		for field in ["card_copies", "packs_bought", "pack_serial", "pending_pack"]:
			loaded.erase(field)
	elif not Packs.valid(loaded):
		return fail("存档中的卡牌收藏或开包记录无效。")
	else:
		Packs.normalize_receipt(loaded)
	if int(loaded.version) >= 8 and loaded.has("card_deck") and not Cards.valid_deck(loaded.card_deck, loaded.actors, false, loaded, int(loaded.version) < 9):
		return fail("存档中的卡组记录无效。")
	Nodes.replace_legacy_clues(loaded.nodes, loaded.tiles, int(loaded.seed))
	loaded.erase("leads")
	if int(loaded.version) < 6 and not str(loaded.pending_battle.get("npc", "")).is_empty():
		loaded.pending_battle = {}
	var rebalance := int(loaded.version) < 7
	var old_cards := int(loaded.version) < 8
	var old_support := int(loaded.version) < 9
	if int(loaded.version) < 10:
		Nodes.replace_shop_nodes(loaded)
		_remove_old_supplies(loaded)
	var old_attunement: Variant = loaded.get("relic_attunement")
	var restore_relic_sight: bool = old_attunement is Array and not old_attunement.has("telescope")
	loaded.erase("relic_attunement")
	loaded.erase("weather")
	if int(loaded.version) < 15:
		_migrate_story(loaded)
	loaded.version = SAVE_VERSION
	data = loaded
	data.merge({"spell_collection": []})
	prepared_relic = ""
	if old_cards:
		for relic in SPELL_RELICS:
			if data.relic_seen.has(relic):
				unlock_spell(SPELL_RELICS[relic])
		if not gear_owned("actor", "hero").any(func(uid): return data.gear_instances[uid].definition_id == "frontier_guard_weapon"):
			Items.add_gear(data, "frontier_guard_weapon", "common", "actor", "hero")
		if data.has("card_deck"):
			data.card_deck = _convert_gear_cards(data.card_deck)
	if old_support:
		for spell in Cards.LEGACY_STARTER_SPELLS:
			if spell not in data.spell_collection:
				data.spell_collection.append(spell)
		if data.has("card_deck"):
			_replace_old_support_cards()
	if old_shop:
		Packs.restore_collection(data, card_deck(), true)
		if data.relic_effect_flags.erase("chess_spell_discount"):
			data.relic_effect_flags.chess_pack_discount = true
		if data.has("battle_shop"):
			var shop: Dictionary = data.battle_shop
			Items.refresh_shop(data, shop.cell, gear_owned("shop", shop.cell), int(shop.refresh_count))
	_remove_legacy_map_effects()
	for index in data.log.size():
		var line: Variant = data.log[index]
		if line is String and line.begins_with("第 ") and (line.ends_with(" 天，雨。") or line.ends_with(" 天，晴。")):
			data.log[index] = line.trim_suffix("，雨。").trim_suffix("，晴。") + "。"
	for id in data.actors:
		actor(id).erase("element")
		actor(id).attack_delivery = "ranged" if id == "hero" else Catalog.COMPANIONS[id].attack_delivery
	if not data.has("visited"):
		_restore_legacy_visits()
	if not data.has("choices"):
		data.choices = []
	_initialize_relics()
	_initialize_nodes(rebalance)
	if restore_relic_sight and has_relic("telescope"):
		_refresh_relic_sight()
	if data.has("pending_victory"):
		open_battle_shop()
	rng.state = int(data.rng_state)
	changed.emit()
	return success()

func _migrate_story(loaded: Dictionary) -> void:
	if loaded.get("traveler") is Dictionary:
		loaded.traveler = preload("res://scripts/domain/traveler.gd").normalize(loaded.traveler)
		loaded.actors.hero.name = loaded.traveler.alias
	else:
		loaded.erase("traveler")
		loaded.actors.hero.name = "无名客"
	loaded.flags.erase("hero_identity_revealed")
	for id in Catalog.COMPANIONS:
		loaded.actors[id].name = Catalog.COMPANIONS[id].name
		loaded.actors[id].title = Catalog.COMPANIONS[id].title
		if loaded.story.has(id):
			loaded.story[id].erase("personal_choice")
			loaded.story[id].erase("codex_past_read")
	var receipt: Dictionary = loaded.get("pending_story_rewards", {})
	if receipt.get("kind") == "starter_deck" or receipt.get("source") == "村庄":
		receipt.kind = "starter_deck"
		receipt.source = "阿墨"
	var victory: Dictionary = loaded.get("pending_victory", {})
	if victory.has("opponent") and (loaded.status == "won" or Journey.current(loaded).get("kind") == "boss"):
		victory.opponent = Catalog.ENEMIES.war_god.name
	for entry in loaded.get("journey", {}).get("history", []):
		if entry.settled:
			entry.text = "最后一枚印章停下了。" if entry.kind == "boss" and loaded.status == "won" else "已结算。"

func _remove_battle_weather(loaded: Dictionary) -> void:
	if loaded.get("card_deck") is Array:
		loaded.card_deck = loaded.card_deck.filter(func(id): return id not in REMOVED_WEATHER_CARDS)
	if loaded.get("spell_collection") is Array:
		loaded.spell_collection.erase("fog_spell")
	_remove_relic_records(loaded, Relics.REMOVED_WEATHER_RELICS)

func _migrate_enhancements(loaded: Dictionary) -> void:
	if loaded.actors is Dictionary:
		for person in loaded.actors.values():
			if person is Dictionary:
				person.erase("breakthrough")
	if loaded.get("gear_instances") is Dictionary:
		for instance in loaded.gear_instances.values():
			if instance is Dictionary:
				instance.erase("enhance_level")
				instance.erase("upgrade_paid")
	if loaded.get("relic_effect_flags") is Dictionary:
		loaded.relic_effect_flags.erase("chess_workshop_credit")
		if loaded.relic_effect_flags.get("life_seed_applied") == true and loaded.get("relic_inventory") is Dictionary \
				and not loaded.relic_inventory.has("life_seed"):
			loaded.relic_inventory.life_seed = 1
		loaded.relic_effect_flags.erase("life_seed_applied")
	_remove_relic_records(loaded, ["workshop_gauge"])

func _remove_relic_records(loaded: Dictionary, removed: Array) -> void:
	for field in ["relics", "relic_seen", "relic_inventory"]:
		if loaded.get(field) is Dictionary:
			for id in removed:
				loaded[field].erase(id)
	if loaded.get("relic_intros") is Array:
		loaded.relic_intros = loaded.relic_intros.filter(func(entry): return not entry is Dictionary or entry.get("id") not in removed)
	var shops: Array = [loaded.get("battle_shop")]
	if loaded.get("nodes") is Dictionary:
		shops.append_array(loaded.nodes.values())
	for shop in shops:
		if shop is Dictionary and shop.get("relic_stock") is Dictionary:
			for id in removed:
				shop.relic_stock.erase(id)
	for field in ["relic_checks", "battle_offers"]:
		if loaded.get(field) is Dictionary:
			for key in loaded[field]:
				if loaded[field][key] in removed:
					loaded[field][key] = ""
	if loaded.get("relic_claims") is Dictionary:
		for key in loaded.relic_claims:
			var claim = loaded.relic_claims[key]
			if claim is Dictionary and claim.get("relic_id") in removed:
				loaded.relic_claims[key] = {"success": false, "relic_id": "", "delivered": true}
	if loaded.get("pending_battle") is Dictionary and loaded.pending_battle.get("relic_offer") in removed:
		loaded.pending_battle.relic_offer = ""
	if loaded.get("pending_victory") is Dictionary and loaded.pending_victory.get("relic") in removed:
		loaded.pending_victory.relic = ""
	var receipt = loaded.get("pending_story_rewards")
	if receipt is Dictionary and receipt.get("items") is Array:
		var items: Array = receipt.items.filter(func(item):
			return not item is Dictionary or item.get("kind") != "relic" or item.get("id") not in removed)
		if items.size() != receipt.items.size():
			receipt.items = items
			if items.is_empty() and receipt.get("kind") != "starter_deck":
				loaded.erase("pending_story_rewards")

func _remove_old_supplies(loaded: Dictionary) -> void:
	for person in loaded.actors.values():
		for id in REMOVED_SUPPLIES:
			person.inventory.erase(id)
	for cell in loaded.nodes:
		var tile: Dictionary = loaded.tiles[cell]
		if tile.resource in REMOVED_SUPPLIES:
			tile.resource = "trail_food"
		var node: Dictionary = loaded.nodes[cell]
		if node.get("item") in REMOVED_SUPPLIES:
			node.item = "trail_food"
	if loaded.has("pending_story_rewards"):
		var receipt: Dictionary = loaded.pending_story_rewards
		receipt.items = receipt.items.filter(func(item): return item.kind != "item" or item.id not in REMOVED_SUPPLIES)
		if receipt.items.is_empty() and receipt.get("kind") != "starter_deck":
			loaded.erase("pending_story_rewards")
	if loaded.has("pending_victory"):
		loaded.pending_victory.erase("salve_receiver")

static func _valid_supply_item(id: Variant, version: int) -> bool:
	return id == "trail_food" or (version < 10 and id in REMOVED_SUPPLIES)

func _migrate_travel(loaded: Dictionary) -> void:
	loaded.version = 5
	loaded.steps_today = 0
	for member in loaded.actors.values():
		for key in ["ap", "ap_max", "ap_initialized_day"]:
			member.erase(key)
	var position: String = loaded.pending_battle.get("position", loaded.actors.hero.position)
	for member in loaded.actors.values():
		member.erase("squad_id")
		if member.joined:
			member.position = position
	loaded.pending_battle.erase("movers")
	if loaded.has("pending_arrival"):
		if loaded.pending_arrival.cell == position:
			loaded.pending_arrival.actor = "hero"
		else:
			loaded.erase("pending_arrival")
	for key in ["last_move_windows", "next_move_uid", "last_day_settled", "squad_colors", "next_squad_id"]:
		loaded.erase(key)
	if loaded.get("route_records") is Dictionary:
		loaded.route_records.clear()
	for node in loaded.nodes.values():
		var stock = node.get("relic_stock")
		if stock is Dictionary:
			for id in stock.keys():
				if Relics.DATA.has(id) and not Relics.is_active(id):
					stock.erase(id)
	# Remove the old movement-based preparation. Future charges come from entering mountains.
	if loaded.get("item_effect_counts") is Dictionary:
		for key in loaded.item_effect_counts.keys():
			if str(key).begins_with("uphill_ready:"):
				loaded.item_effect_counts.erase(key)

func _remove_legacy_map_effects() -> void:
	# Saves made before field effects moved into battle may contain a burned forest.
	for tile in data.tiles.values():
		if tile.terrain == "scorched":
			tile.terrain = tile.base_terrain
		tile.erase("burning")
		tile.erase("fuel")
		tile.erase("wet_until")
	data.flags.erase("player_ignitions")
	for facts in data.knowledge.values():
		if facts is Dictionary:
			facts.erase("ignitions")

func _restore_legacy_visits() -> void:
	# Previous saves stored sight, but no route history. Recover only evidence of arrival.
	data.visited = {data.start: true}
	for id in joined_ids():
		data.visited[actor(id).position] = true
	for position in data.explored:
		var tile = data.tiles[position]
		if (tile.hidden and tile.discovered_enemy) or data.story.get(tile.npc, {}).get("met", false):
			data.visited[position] = true
	if not data.pending_battle.is_empty():
		data.visited[data.pending_battle.origin] = true
		data.visited[data.pending_battle.position] = true
	for position in data.visited:
		data.explored[position] = true

func _validate_save(loaded: Dictionary) -> String:
	if not loaded.has_all(["flags", "story", "knowledge", "rewards", "log", "pending_battle", "start", "boss", "peace", "chapter", "profession", "explored", "transaction", "battles"]):
		return "进度记录不完整"
	for key in ["actors", "tiles", "flags", "story", "knowledge", "rewards", "pending_battle", "explored", "peace"]:
		if not loaded[key] is Dictionary:
			return "进度记录格式有误"
	var radius := Catalog.RADIUS if loaded.tiles.size() == Hex.cell_count(Catalog.RADIUS) else LEGACY_MAP_RADIUS
	if loaded.tiles.size() != Hex.cell_count(radius) or not loaded.tiles.has(loaded.start) or not loaded.tiles.has(loaded.boss):
		return "地图不完整"
	if loaded.status not in ["exploring", "won", "failed"] or not Catalog.PROFESSIONS.has(loaded.profession):
		return "状态或职业无效"
	if not _whole_number(loaded.chapter) or loaded.chapter < 0 or loaded.chapter > 4:
		return "剧情进度无效"
	if not loaded.log is Array or not _whole_number(loaded.day) or int(loaded.day) < 1 or not str(loaded.rng_state).is_valid_int():
		return "日期或随机状态无效"
	if int(loaded.version) >= 5 and (not _whole_number(loaded.get("steps_today")) or loaded.steps_today < 0 or loaded.steps_today >= LEGACY_STEPS_PER_DAY):
		return "当日步数无效"
	var spells: Variant = loaded.get("spell_collection", [])
	if not spells is Array or spells.any(func(spell): return spell not in Cards.UNLOCKABLE_SPELLS) or spells.any(func(spell): return spells.count(spell) > 1):
		return "法术牌谱无效"
	if not loaded.get("starter_loadout", false) is bool:
		return "初始卡组记录无效"
	if loaded.has("card_deck") and not (loaded.card_deck is Array
			and (int(loaded.version) >= 8 or Cards.valid_deck(loaded.card_deck, loaded.actors, false, {}, true))):
		return "卡组记录无效"
	if loaded.has("choices") and not loaded.choices is Array:
		return "选择记录无效"
	if loaded.has("lamp_coins") and (not _whole_number(loaded.lamp_coins) or loaded.lamp_coins < 0):
		return "灯铢记录无效"
	if not loaded.get("relics", {}) is Dictionary or not loaded.get("relic_checks", {}) is Dictionary or not loaded.get("relic_intros", []) is Array:
		return "遗器记录无效"
	if loaded.has("pending_story_rewards"):
		var receipt = loaded.pending_story_rewards
		if not receipt is Dictionary or not receipt.get("source") is String \
				or not receipt.get("items") is Array \
				or (receipt.items.is_empty() and receipt.get("kind") != "starter_deck"):
			return "剧情奖励记录无效"
		for item in receipt.items:
			if not item is Dictionary or not item.get("id") is String \
					or not _whole_number(item.get("count")) or item.count <= 0:
				return "剧情奖励记录无效"
			match item.get("kind"):
				"item":
					if not Catalog.ITEMS.has(item.id) and (int(loaded.version) >= 10 or item.id not in REMOVED_SUPPLIES):
						return "剧情奖励道具无效"
				"relic":
					if not Relics.DATA.has(item.id):
						return "剧情奖励遗器无效"
				"gear":
					if not loaded.get("gear_instances") is Dictionary or not loaded.gear_instances.has(item.id):
						return "剧情奖励装备无效"
				"coins":
					if item.id != "lamp_coin":
						return "剧情奖励灯铢无效"
				_:
					return "剧情奖励记录无效"
	if loaded.has("pending_victory"):
		var result = loaded.pending_victory
		if not result is Dictionary or not result.has_all(["enemies", "members", "revived", "relic"]) \
				or not _whole_number(result.enemies) or result.enemies < 1 or not result.members is Array or result.members.is_empty() \
				or not result.revived is Array or not result.relic is String:
			return "胜利结算无效"
		if not result.members.all(func(id): return loaded.actors.has(id)) or not result.revived.all(func(id): return id in result.members) \
				or (result.relic != "" and not loaded.get("relic_seen", loaded.get("relics", {})).has(result.relic)):
			return "胜利结算无效"
		if result.has("coins") and (not _whole_number(result.coins) or result.coins < 0):
			return "胜利报酬无效"
		var offers: Variant = result.get("card_offers", [])
		if (not offers is Array or offers.size() > Cards.VICTORY_OFFER_SIZE
				or not offers.all(func(id): return id is String and offers.count(id) == 1 and Cards.is_victory_card(id, loaded))):
			return "战后卡牌候选无效"
		if result.has("card_reward"):
			var card: Variant = result.card_reward
			if offers.is_empty() or not card is String or (not card.is_empty() and card not in offers):
				return "战后卡牌领取记录无效"
	for id in loaded.get("relics", {}):
		if not Relics.DATA.has(id) or loaded.relics[id] != true:
			return "未知遗器"
	for entry in loaded.get("relic_intros", []):
		if not entry is Dictionary or not entry.has_all(["id", "finder", "position", "npc", "lead", "stage", "new_sight"]):
			return "遗器剧情无效"
		if not loaded.get("relic_seen", loaded.get("relics", {})).has(entry.id) or not loaded.actors.has(entry.finder) or not loaded.tiles.has(entry.position) \
				or not entry.npc is String or not entry.lead is String or not _whole_number(entry.stage) \
				or int(entry.stage) not in [0, 1] or not entry.new_sight is Array:
			return "遗器剧情无效"
		for cell in entry.new_sight:
			if not loaded.explored.has(cell) or not loaded.tiles.has(cell):
				return "遗器视野记录无效"
	for k in loaded.explored:
		if not loaded.tiles.has(k):
			return "探索记录越界"
	if loaded.has("visited"):
		if not loaded.visited is Dictionary:
			return "到访记录无效"
		for k in loaded.visited:
			if not loaded.explored.has(k):
				return "到访记录越界"
	if loaded.has("pending_arrival"):
		var arrival = loaded.pending_arrival
		if not arrival is Dictionary or not arrival.get("actor") is String or not arrival.get("cell") is String \
				or not loaded.actors.has(arrival.actor) or not loaded.get("visited", {}).has(arrival.cell):
			return "到达剧情记录无效"
	var coordinate = RegEx.new()
	coordinate.compile("^-?[0-9]+,-?[0-9]+$")
	for k in loaded.tiles:
		if coordinate.search(k) == null or Hex.key(Hex.coord(k)) != k or Hex.distance(Hex.coord(k), Vector2i.ZERO) > radius:
			return "六边形坐标无效"
		var tile = loaded.tiles[k]
		if not tile is Dictionary or not tile.has_all(["terrain", "base_terrain", "enemies", "site", "npc", "resource", "quantity", "height", "hidden", "discovered_enemy"]):
			return "地块记录不完整"
		var legacy_forest = tile.terrain == "scorched" and tile.base_terrain == "forest"
		if (not Catalog.TERRAIN.has(tile.terrain) and not legacy_forest) or not Catalog.TERRAIN.has(tile.base_terrain) or not tile.enemies is Array:
			return "地形或遭遇无效"
		if tile.terrain == "lake" and (tile.site != "" or tile.npc != "" or not tile.enemies.is_empty() or tile.quantity > 0 or loaded.get("visited", {}).has(k)):
			return "湖面包含陆地事件"
		for enemy in tile.enemies:
			if not Catalog.ENEMIES.has(enemy):
				return "未知敌人"
	if loaded.has("nodes") and not _valid_nodes(loaded):
		return "节点记录无效"
	if loaded.actors.size() != Catalog.COMPANIONS.size() + 1:
		return "角色数量无效"
	for id in ["hero"] + Catalog.COMPANIONS.keys():
		if not loaded.actors.has(id) or not loaded.actors[id] is Dictionary:
			return "角色缺失"
		var a = loaded.actors[id]
		if not a.has_all(["id", "name", "color", "attack", "defense", "speed", "shield", "slow", "guard", "position", "joined", "hp", "hp_max", "mp", "mp_max", "energy", "equipment", "inventory", "skill", "ultimate"]):
			return "角色记录不完整"
		if a.id != id or not a.name is String or not a.color is String or not a.joined is bool:
			return "角色标识无效"
		if not Hex.is_land(loaded.tiles, a.position) or not a.inventory is Dictionary or not a.equipment is Dictionary:
			return "角色位置或背包无效"
		if int(loaded.version) >= 5 and a.joined and a.position != loaded.actors.hero.position:
			return "队员与旅人不在同一地块"
		if not Catalog.SAVE_SKILL_IDS.has(a.skill) or not Catalog.SAVE_SKILL_IDS.has(a.ultimate):
			return "角色技能无效"
		for resource in ["hp", "mp"]:
			if not _whole_number(a[resource]) or not _whole_number(a[resource + "_max"]) or a[resource + "_max"] <= 0 or a[resource] < 0 or a[resource] > a[resource + "_max"]:
				return "队员的生命或魔力超出正常范围"
		for field in ["energy", "attack", "defense", "speed", "shield", "slow"]:
			if not _whole_number(a[field]) or a[field] < 0 or (field == "speed" and a[field] == 0) or (field == "energy" and a[field] > 100):
				return "角色数值无效"
		if not a.equipment.has_all(["weapon", "armor", "accessory"]):
			return "装备栏缺失"
		for item in a.inventory:
			if not _whole_number(a.inventory[item]) or a.inventory[item] < 0:
				return "物品数量无效"
		for slot in a.equipment:
			var item = a.equipment[slot]
			if int(loaded.version) == 3 and item != "" and (not Gear.DATA.has(item) or Gear.DATA[item].slot != slot or a.inventory.get(item, 0) < 1):
				return "装备持有状态无效"
		if id != "hero":
			if not loaded.story.has(id) or not loaded.story[id] is Dictionary or not loaded.story[id].has_all(["met", "relation", "result"]):
				return "故事状态缺失"
			if not loaded.story[id].get("codex_first_meeting", "") is String or not loaded.story[id].get("codex_past_read", false) is bool:
				return "角色图鉴记录无效"
			if loaded.story[id].has("personal_choice"):
				var choice = loaded.story[id].personal_choice
				var god_choice = id in ["seasons", "earth_god", "sky_god"] and choice in ["god_a", "god_b"]
				if choice not in ["personal_a", "personal_b", "war_a", "war_b", "war2_a", "war2_b", "journey_a", "journey_b"] and not god_choice:
					return "个人抉择记录无效"
	if not loaded.pending_battle.is_empty():
		var pending = loaded.pending_battle
		if not pending.has_all(["position", "origin", "ambush", "npc"]) or not loaded.tiles.has(pending.position) or not loaded.tiles.has(pending.origin):
			return "遭遇检查点无效"
		if pending.has("surprise") and not pending.surprise is bool:
			return "遭遇检查点无效"
	return ""

func _valid_nodes(loaded: Dictionary) -> bool:
	if not loaded.nodes is Dictionary or not loaded.has("lamp_coins"):
		return false
	for cell in loaded.tiles:
		if Hex.is_land(loaded.tiles, cell) != loaded.nodes.has(cell):
			return false
	for cell in loaded.nodes:
		var node = loaded.nodes[cell]
		if not loaded.tiles.has(cell) or not node is Dictionary or not node.has_all(["kind", "event", "result"]):
			return false
		if not node.kind is String or not node.event is String or not node.result is String:
			return false
		if node.kind == "clue":
			if int(loaded.version) >= 6:
				return false
			var biome: String = loaded.tiles[cell].base_terrain
			if node.event not in [biome + "_clue_1", biome + "_clue_2"] or node.result not in ["", "record"] or node.has("investigated"):
				return false
			continue
		if node.kind in Nodes.RETIRED_KINDS:
			if int(loaded.version) >= 6 or node.event not in Nodes.legacy_event_ids(node.kind, loaded.tiles[cell].base_terrain):
				return false
		elif node.kind == "rest":
			if int(loaded.version) >= 10 or Nodes.story(node).is_empty():
				return false
		elif node.kind == "trade":
			if int(loaded.version) >= 10 or node.event not in Nodes.legacy_event_ids("trade", loaded.tiles[cell].base_terrain):
				return false
		elif not Nodes.LABELS.has(node.kind) or (node.kind != "story" and Nodes.story(node).is_empty()):
			return false
		if node.kind == "supply" and int(loaded.version) >= 7:
			if not _whole_number(node.get("coins")) or node.coins < 1 or node.coins > 3 or node.result not in ["", "collect"]:
				return false
			if node.has("item") and (not _valid_supply_item(node.item, int(loaded.version)) or node.has("gear_definition")):
				return false
			if node.has("gear_definition") and (not Gear.DATA.has(node.gear_definition) or node.get("gear_quality") not in Gear.QUALITIES):
				return false
		if node.has("investigated") and (node.kind != "haunt" or not node.investigated is bool):
			return false
		if node.kind == "trade":
			if not node.get("stock") is Dictionary:
				return false
			for item in node.stock:
				if (not Nodes.PRICES.has(item) and item not in REMOVED_SUPPLIES) or (int(loaded.version) >= 4 and Gear.DATA.has(item)) \
						or not _whole_number(node.stock[item]) or node.stock[item] < 0:
					return false
		if node.kind in ["rest", "cache"] and not _valid_supply_item(node.get("item"), int(loaded.version)) and not Gear.DATA.has(node.get("item")):
			return false
		if node.kind in ["choice", "battle", "elite"] and (not _whole_number(node.get("coins")) or node.coins <= 0):
			return false
	return true

static func _whole_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value))

func note(message: String) -> void:
	data.log.append(message)
	if data.log.size() > 100:
		data.log.pop_front()

static func success() -> Dictionary:
	return {"ok": true}

static func fail(message: String) -> Dictionary:
	return {"ok": false, "message": message}

extends RefCounted

const Cards = preload("res://scripts/domain/card_catalog.gd")

# Event, conditions, operation, argument, charges per battle, player-facing effect.
const RULES = {
	"telescope": ["enemy_draw", "", "reveal", "", 1, "敌方第一次自然抽牌时，公开抽到的牌。"],
	"ranged_sight": ["equip", "weapon,partner", "sight", 1, 1, "首次给伙伴装备武器后，它下一次横竖普通攻击射程 +1，最高 3 格。"],
	"lamp_badge": ["entry", "", "entry", "", 0, "己方棋子首次登场时，获得其生命上限 12% 的护甲，四舍五入。"],
	"herbal_case": ["heal", "spell_heal", "amount", 1, 1, "每场首次用治疗法术实际回血时，治疗量 +1。"],
	"life_seed": ["growth", "", "entry", "", 0, "启用后，本次远征所有己方棋子的战棋生命上限 +1。重复启用不叠加。"],
	"opening_flint": ["attack", "own_front_from", "bonus", 1, 1, "第一次从己方前排发起的普通攻击伤害 +1。"],
	"patient_knot": ["action_end", "patient", "leader_armor", 2, 1, "前两次行动均未普攻或施放伤害法术，第二次行动后主战者获得 2 甲。"],
	"dry_ink_seal": ["spell", "", "bonus", 1, 2, "本场前两张伤害法术各 +1 伤害。"],
	"untouched_edge": ["equip", "weapon", "edge", 1, 1, "第一次装备武器时，装备者下一次普通攻击伤害 +1。"],
	"closing_weight": ["attack", "weak_enemy", "bonus", 1, 1, "首次普通攻击生命不超过 2 的敌方伙伴时，伤害 +1。"],
	"shield_borer": ["attack", "armored", "pierce", 1, 1, "首次普通攻击有护甲的敌棋时，1 点伤害直接扣生命。"],
	"cadence_beads": ["spell", "previous_attack", "bonus", 1, 2, "上一手是普通攻击时，本次伤害法术 +1。每场最多两次。"],
	"lone_watch_token": ["incoming", "alone", "block", 2, 1, "首次有独占一列的己方伙伴受击时，伤害 −2。"],
	"measured_spoon": ["opening", "only_partners", "search", "action", 1, "如果三张起手全是伙伴，从牌库额外抽取第一张非伙伴牌。"],
	"aftersong_shell": ["kill", "spell", "generate", "mend_spell", 1, "首次用伤害法术击倒敌方伙伴后，生成「回春」。"],
	"third_stitch": ["deploy", "third", "armor", 2, 1, "第三个部署的伙伴登场时获得 2 甲。"],
	"witness_ribbon": ["occupy", "", "occupy_armor", "", 1, "首次击倒敌人并占格后，攻击者获得 1 甲，若占领敌后排则获得 2 甲。"],
	"mended_buckle": ["survive", "broken_armor", "armor_victim", 1, 1, "首次有伙伴的护甲被打空且它存活时，为其补 1 甲。"],
	"guard_candle_cap": ["deploy", "near_leader", "leader_armor", 2, 1, "首次将伙伴部署在主战者相邻格时，主战者获得 2 甲。"],
	"broken_ring": ["turn_start", "ally_lost", "draw", 1, 1, "首次有己方伙伴倒下后，下一个己方回合额外抽 1 张，牌库空时不抽。"],
	"surplus_cotton": ["armor_spell", "full", "armor", 1, 1, "首次给满血棋子打出提供护甲的法术时，选中的棋子额外获得 1 甲。"],
	"dented_whistle": ["enemy_advance", "", "leader_armor", 1, 1, "首次有敌方伙伴进入己方半场时，己方主战者获得 1 甲。"],
	"shield_lining": ["incoming", "armored,attack", "block", 1, 1, "首次受到打在护甲上的普通攻击时，伤害 −1。"],
	"quiet_abacus": ["fatigue", "", "fatigue_block", 1, 1, "首次疲劳的伤害 −1，疲劳计数照常增长。"],
	"relay_sash": ["move", "two_steps,partner", "relay", "", 1, "第一个走两格的伙伴标记自己；随后部署在它邻格的伙伴获得 1 甲。"],
	"return_seam": ["loss", "", "leader_heal", 2, 1, "首次失去己方伙伴时，受伤的主战者回复 2 点生命。"],
	"fallen_standard_tassel": ["loss", "", "partner_armor", 1, 1, "首次失去己方伙伴时，其他存活伙伴各获得 1 甲。"],
	"narrow_margin": ["turn_end", "hand_empty", "draw", 1, 1, "己方回合结束时若手牌打空，且牌库有牌，抽 1 张。"],
	"impact_pad": ["equip", "armor", "neighbor_armor", 1, 1, "首次为友棋装备防具时，给其相邻的一枚友棋 1 点护甲。"],
	"familiar_knock": ["incoming", "armed_enemy", "block", 2, 1, "首次受到已装备武器的敌棋普通攻击时，伤害 −2。"],
	"tender_gauze": ["heal", "talent_heal", "amount", 1, 1, "首次由伙伴天赋实际治疗时，治疗量 +1。"],
	"unburdened_clasp": ["deploy", "edge", "diagonal", "", 1, "首枚部署在边路的伙伴，下一次移动可斜走到相邻空格。"],
	"last_drop_cup": ["healed", "saved", "armor", 1, 1, "首次将生命不超过 2 的友方治到至少 3 点时，为其加 1 甲。"],
	"banked_ember_box": ["opening", "", "generate", "ember_spell", 1, "开场生成一张「余烬」。"],
	"rime_thimble": ["opening", "", "generate", "ice_spell", 1, "开场生成一张「冰针」。首次获得时也永久解锁该牌。"],
	"survey_tally": ["loot", "", "survey", "", 1, "持有期间累计赢过一场普通战和一场精英战后，解锁「冰针」。"],
	"market_window": ["shop", "", "entry", "", 0, "持有时，商店每轮库存额外展示第二本未解锁的法术牌谱。每轮仍只能买一本。"],
	"caution_compass": ["opening", "ambush", "leader_armor", 2, 1, "被伏击、由敌方先手时，主战者开局获得 2 甲。"],
	"honest_ledger": ["victory", "ordinary", "daily_coin", 2, 1, "每天第一场普通战胜利后多得 2 灯铢。"],
	"terrain_caliper": ["move", "cross_columns,partner", "armor", 2, 1, "首次有伙伴从一侧边路横跨到另一侧边路时，为其加 2 甲。"],
	"uphill_kneepad": ["move", "from_back,own_front", "armor", 1, 1, "第一枚由己方后排走到己方前排的棋子获得 1 甲。"],
	"milestone_waterbag": ["opening", "wounded_victory", "generate", "mend_spell", 1, "若上场战斗主战者带伤获胜，这场开局生成一张「回春」。"],
	"bargaining_counter": ["shop", "", "entry", "", 0, "商店法术牌谱减价 2 灯铢。"],
	"workshop_gauge": ["loot", "elite", "workshop", "", 1, "带着未满阶伙伴赢得精英战后，下次伙伴突破抵 2 灯铢，不累积。"],
	"fair_weight_seal": ["victory", "guarded_victory", "amount", 1, 1, "用过提供护甲的法术且主战者带甲获胜，多得 1 灯铢。"],
	"commission_carbon": ["victory", "two_kills", "amount", 2, 1, "击倒至少两枚敌方伙伴后获胜，多得 2 灯铢。"],
	"farewell_receipt": ["victory", "ally_lost", "amount", 2, 1, "有伙伴倒下后仍获胜，多得 2 灯铢。"],
	"survey_bonus_stamp": ["loot", "elite,treasure_found", "unlock_next", "", 1, "发现过寻宝遗器后，持有此遗器并赢得精英战可解锁一张新法术，每次远征一次。"],
	"first_fit_pattern": ["equip", "weapon,partner", "search", "armor_spell", 1, "首次为伙伴装备武器后，从牌库检索第一张提供护甲的法术。"],
	"price_pair_slip": ["loot", "no_relic", "discount_spell", "", 1, "胜利未掉遗器时，获得下次购买法术牌谱半价的机会，不累积。"],
	"breath_reserve": ["after_fatigue", "", "generate", "mend_spell", 1, "第一次疲劳结算后，若主战者仍在场，生成「回春」。"],
	"tracking_notch": ["hit", "attack,alive_victim", "track", "", 1, "己方第一次普通攻击为存活敌棋留下标记。下一次另一枚己方棋子攻击它时，伤害 +1。"],
	"ready_sandal_loop": ["deploy", "center_front", "ready_move", 2, 1, "首枚部署在中路前排的伙伴，下一次可横竖移动两格，路径须畅通。"],
	"closing_chime": ["hit", "leader_hit,hp_damage", "draw", 1, 1, "第一次实际打伤敌方主战者生命后，额外抽 1 张，牌库空时不抽。"],
	"sheltered_stitch": ["armor_spell", "half_hp", "heal_unit", 2, 1, "首次对生命不超过一半的棋子打出提供护甲的法术时，它也回复 2 点生命。"],
	"witness_slate": ["kill", "", "scout", "", 1, "首次击倒敌方伙伴后，公开并将己方接下来三张待抽牌中的第一张伙伴牌放到牌顶。"],
}

const PREPARATIONS = {
	"stillwater_stone": "首个己方回合结束时，主战者回复 2 点生命。",
	"clean_bandage_roll": "开场将「包扎」加入手牌。治疗友方 3 点。",
	"mint_distillate": "开局额外抽 1 张牌。",
	"balanced_broth_jar": "开场将「热汤」加入手牌。选友方回复 2 点生命并获得 1 甲。",
	"bitter_exchange_vial": "开局以主战者 2 点生命换取额外抽 2 张牌，生命不足时不可携带。",
	"unfolding_map_leaf": "开局抽完牌后，若接下来三张待抽牌里有伙伴，把第一张伙伴牌放到牌顶。",
	"cache_tracing_powder": "开场从五张进阶法术中选一张加入手牌。",
	"patient_recovery_oil": "前两个己方回合开始时，主战者各回复 1 点生命。",
	"modest_trade_coupon": "开局从牌库抽取第一张提供护甲的法术或装备牌。",
	"fitting_labor_ticket": "开场将「护沿短戟」加入手牌。",
	"folded_route_string": "首枚部署的伙伴，下一次可沿两格空路转弯移动，终点须在己方半场。",
	"passing_cup": "开场将「递饮」加入手牌。给伙伴 2 甲，若邻接主战者，主战者也回复 1 点。",
	"divided_warm_loaf": "开场将「分食」加入手牌。同排友方各回复 1 点生命并获得 1 甲。",
	"encounter_rubbing": "开场公开敌方三张起手牌。",
}


static func effect(id: String) -> String:
	return PREPARATIONS.get(id, RULES.get(id, ["", "", "", "", 0, ""])[5])

static func fire(b, event: String, context: Dictionary) -> void:
	for id in b.relic_ids:
		var rule: Array = RULES.get(id, [])
		if rule.is_empty() or (rule[0] != event and not (id == "impact_pad" and event == "equip")) or b.relic_used.get(id, 0) >= rule[4]:
			continue
		var conditions: String = rule[1]
		if not conditions.is_empty() and not Array(conditions.split(",")).all(func(tag): return _condition(b, tag, context)):
			continue
		b.relic_used[id] = int(b.relic_used.get(id, 0)) + 1
		var visible_trigger: bool = not b.public_preview and event not in ["victory", "loot"]
		var before: Array[Dictionary] = []
		if visible_trigger and b.history_action.is_empty():
			before = b._card_board_snapshot()
		if not _apply(b, rule[2], rule[3], context, id):
			b.relic_used[id] -= 1
		elif visible_trigger:
			b._log("遗器触发：" + b.relic_name(id))
			b.record_relic(id, before)
	if event == "attack":
		var attacker: Dictionary = context.unit
		var victim: Dictionary = context.victim
		context.bonus += int(attacker.get("edge", 0))
		attacker.erase("edge")
		if victim.has("tracked_by") and victim.tracked_by != attacker.uid:
			context.bonus += 1
			victim.erase("tracked_by")
	elif event == "deploy":
		for i in b.board.size():
			var ally: Dictionary = b.board[i]
			if ally.get("relay", false) and b._neighbors(i, int(context.square)):
				ally.erase("relay")
				context.unit.armor += 1
				break
	elif not b.public_preview and event == "turn_end" and b.prep == "stillwater_stone" and b.round_number == 1:
		_preparation_heal(b, 2)
	elif event == "turn_start" and b.prep == "patient_recovery_oil" and b.round_number <= 2:
		_preparation_heal(b, 1)

static func _preparation_heal(b, amount: int) -> void:
	var previous_hp: int = b.commanders[0].hp
	var before: Array[Dictionary] = []
	if not b.public_preview:
		before = b._card_board_snapshot()
	b._heal(b.commanders[0], amount, "relic")
	if not b.public_preview and b.commanders[0].hp > previous_hp:
		b.record_relic(b.prep, before)

static func _condition(b, tag: String, c: Dictionary) -> bool:
	var unit: Dictionary = c.get("unit", {})
	var victim: Dictionary = c.get("victim", {})
	var square := int(c.get("square", -1))
	var leader: Dictionary = b.commanders[0]
	match tag:
		"spell", "attack":
			return c.get("kind", "") == tag
		"weapon":
			return c.slot == "weapon"
		"armor":
			return c.slot == "armor"
		"partner":
			return not unit.get("leader", true)
		"spell_heal", "talent_heal":
			return c.source == tag.trim_suffix("_heal")
		"own_front":
			return square / 3 == 2
		"own_front_from":
			return int(c.from) / 3 == 2
		"from_back":
			return int(c.from) / 3 == 3
		"center_front":
			return square == 7
		"edge":
			return square % 3 != 1
		"third":
			return b.deployments == 3
		"patient":
			return b.player_actions == 2 and b.previous_action not in ["attack", "damage_spell"] and b.action_kind not in ["attack", "damage_spell"]
		"previous_attack":
			return b.previous_action == "attack"
		"weak_enemy":
			return not victim.leader and victim.hp <= 2
		"armored":
			return int(c.armor_before) > 0
		"broken_armor":
			return c.armor_before > 0 and victim.armor == 0 and not victim.leader
		"near_leader":
			return b._neighbors(square, b.board.find(leader))
		"full":
			return unit.hp == unit.hp_max
		"half_hp":
			return unit.hp * 2 <= unit.hp_max
		"alone":
			if victim.leader:
				return false
			for i in b.board.size():
				if i != square and i % 3 == square % 3 and b.board[i].get("side", -1) == 0:
					return false
			return true
		"armed_enemy":
			return c.kind == "attack" and not unit.get("weapon", "").is_empty()
		"two_steps":
			return c.distance == 2
		"cross_columns":
			return absi(int(c.from) % 3 - square % 3) == 2
		"ally_lost":
			return b.ally_losses > 0
		"two_kills":
			return b.enemy_losses >= 2
		"guarded_victory":
			return b.armor_spell_played and leader.armor > 0
		"hand_empty":
			return not b.public_preview and b.hands[0].is_empty()
		"only_partners":
			return not b.public_preview and b.hands[0].slice(0, Cards.OPENING_HAND).all(
				func(id): return b.definition(id).kind == "partner")
		"saved":
			return c.old_hp <= 2 and unit.hp >= 3
		"hp_damage":
			return c.hp_loss > 0
		"leader_hit":
			return victim.leader
		"alive_victim":
			return victim.hp > 0
	if b.public_preview:
		return false
	match tag:
		"ambush":
			return b.pending.get("ambush", false)
		"wounded_victory":
			return b.run.data.relic_effect_flags.get("last_battle_wounded_victory", false)
		"ordinary":
			return not c.elite
		"elite":
			return c.elite
		"no_relic":
			return c.relic.is_empty()
		"treasure_found":
			for key in b.run.data.relic_claims:
				if key.begins_with("field_cache:") and b.run.data.relic_claims[key].get("success", false):
					return true
	return false

static func _apply(b, op: String, value: Variant, c: Dictionary, id: String) -> bool:
	var unit: Dictionary = c.get("unit", {})
	var victim: Dictionary = c.get("victim", {})
	var leader: Dictionary = b.commanders[0]
	match op:
		"bonus", "pierce", "block", "amount":
			c[op] += value
		"fatigue_block":
			c.amount = maxi(0, int(c.amount) - int(value))
		"armor":
			unit.armor += value
		"armor_victim":
			victim.armor += value
		"leader_armor":
			leader.armor += value
		"occupy_armor":
			unit.armor += 2 if int(c.square) / 3 == 0 else 1
		"partner_armor":
			for ally in b.board:
				if ally.get("side", -1) == 0 and not ally.leader:
					ally.armor += value
		"neighbor_armor":
			var ally := _weakest_neighbor(b, int(c.square))
			if ally.is_empty():
				return false
			ally.armor += value
		"leader_heal", "heal_unit":
			b._heal(leader if op == "leader_heal" else unit, value, "relic")
		"sight", "edge", "ready_move":
			unit[op] = value
		"diagonal", "relay":
			unit["ready_diagonal" if op == "diagonal" else "relay"] = true
		"track":
			victim.tracked_by = unit.uid
		_:
			return false if b.public_preview else _private_effect(b, op, value, c, id)
	return true

static func _private_effect(b, op: String, value: Variant, c: Dictionary, id: String) -> bool:
	match op:
		"generate":
			_generate(b, value)
		"reveal":
			b._log("望远镜看到敌方抽到「%s」。" % b.definition(c.card).name)
			b.revealed_enemy.append(c.card)
		"draw":
			if b.piles[0].is_empty():
				return false
			b._draw(0, mini(int(value), b.piles[0].size()))
		"search":
			return _search(b, value)
		"scout":
			return _scout(b)
		"daily_coin":
			var key := "chess_ledger:" + str(b.run.data.day)
			if b.run.data.item_effect_counts.has(key):
				return false
			b.run.data.item_effect_counts[key] = 1
			c.amount += value
		"survey":
			var flag: String = "chess_survey_" + ("elite" if c.elite else "ordinary")
			var flags: Dictionary = b.run.data.relic_effect_flags
			flags[flag] = true
			if flags.has("chess_survey_elite") and flags.has("chess_survey_ordinary"):
				b.run.unlock_spell("ice_spell")
		"workshop":
			for partner in b.participants:
				if partner != "hero" and int(b.run.actor(partner).get("breakthrough", 0)) < 3:
					b.run.data.relic_effect_flags["chess_workshop_credit"] = true
					return true
			return false
		"unlock_next":
			var flags: Dictionary = b.run.data.relic_effect_flags
			if flags.has("chess_survey_bonus"):
				return false
			for spell in Cards.UNLOCKABLE_SPELLS:
				if b.run.unlock_spell(spell):
					flags["chess_survey_bonus"] = true
					return true
			return false
		"discount_spell":
			b.run.data.relic_effect_flags["chess_spell_discount"] = true
		_:
			return false
	return true

static func _weakest_neighbor(b, square: int) -> Dictionary:
	var best := {}
	var amount := -1
	for i in b.board.size():
		var ally: Dictionary = b.board[i]
		if ally.get("side", -1) != 0 or not b._neighbors(square, i):
			continue
		var missing := int(ally.hp_max - ally.hp)
		if ally.hp > 0 and missing > amount:
			best = ally
			amount = missing
	return best

static func _generate(b, card: String) -> void:
	b.hands[0].append("temp:" + card)
	b.draw_count += 1
	b._log("「%s」已加入本场手牌。" % b.definition(card).name)

static func _search(b, kind: String) -> bool:
	for i in b.piles[0].size():
		var card: String = b.piles[0][i]
		var entry: Dictionary = b.definition(card)
		var matches: bool = entry.kind == kind
		match kind:
			"action":
				matches = entry.kind != "partner"
			"armor_spell":
				matches = Cards.is_armor_spell(entry)
			"supply":
				matches = Cards.is_armor_spell(entry) or not Cards.equipment_slot(entry).is_empty()
		if matches:
			b.hands[0].append(b.piles[0].pop_at(i))
			b.draw_count += 1
			b._log("从牌库抽取「%s」。" % b.definition(card).name)
			return true
	return false

static func _scout(b) -> bool:
	for i in mini(3, b.piles[0].size()):
		var card: String = b.piles[0][i]
		if b.definition(card).kind == "partner":
			b.piles[0].push_front(b.piles[0].pop_at(i))
			b._log("「%s」移到牌库顶。" % b.definition(card).name)
			return true
	return false

static func prepare(b, id: String) -> void:
	match id:
		"clean_bandage_roll":
			_generate(b, "bandage_card")
		"mint_distillate":
			b._draw(0)
		"balanced_broth_jar":
			_generate(b, "broth_card")
		"bitter_exchange_vial":
			b.commanders[0].hp -= 2
			b._draw(0, 2)
		"unfolding_map_leaf":
			_scout(b)
		"cache_tracing_powder":
			var index := posmod(hash("%s:%s:%s" % [b.run.data.seed, b.position, b.run.data.battles]), Cards.UNLOCKABLE_SPELLS.size())
			_generate(b, Cards.UNLOCKABLE_SPELLS[index])
		"modest_trade_coupon":
			_search(b, "supply")
		"fitting_labor_ticket":
			_generate(b, "pike")
		"passing_cup":
			_generate(b, "cup_card")
		"divided_warm_loaf":
			_generate(b, "loaf_card")
		"encounter_rubbing":
			b.revealed_enemy = b.hands[1].duplicate()
			var names: Array[String] = []
			for card in b.hands[1]:
				names.append(b.definition(card).name)
			b._log("敌方起手：" + "、".join(names))

static func prepared_deploy(b, unit: Dictionary) -> void:
	if b.prep == "folded_route_string" and b.deployments == 1:
		unit.bend_move = true

extends RefCounted

const Catalog = preload("res://scripts/domain/catalog.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const OPENING_HAND = 3
const MIN_DECK_SIZE = OPENING_HAND
const VICTORY_OFFER_SIZE = 3
const STARTING_PARTNER_HP_BONUS = 2
const RECRUIT_PRICE = 8
const BREAKTHROUGH_PRICES = [8, 14, 22]
const BREAKTHROUGH_BENEFITS = ["生命上限 +2", "生命上限 +1 · 初始护甲 +1", "攻击 +1 · 解锁天赋"]
const LEGACY_DECK = ["blade", "pike", "coat", "coat", "brace", "brace", "ward", "ward",
	"ember_spell", "ember_spell", "mend_spell"]
const LEGACY_STARTER_SPELLS = ["ember_spell", "mend_spell"]
const STARTER_SPELLS = LEGACY_STARTER_SPELLS + ["tailwind_spell", "sidestep_spell"]
const STARTER_PARTNERS = ["highdrake", "oathguard", "lorne", "eve"]
const DEFAULT_DECK = ["brace"] + STARTER_SPELLS + STARTER_PARTNERS + [
	"pike", "thin_frost", "charm", "furnace_surge", "ironbark_guard",
	"firebreak", "frost_tide", "camp_spring", "thunderstrike", "deepwater_refuge", "sunforge_flare",
]
const LEGACY_STARTERS = {"highdrake": "support_vanguard", "lorne": "support_archer", "eve": "support_medic",
	"oathguard": "support_guard", "ember": "support_caster"}
const SUPPORT = {
	"support_vanguard": {"name": "远征先锋", "attack": 4, "hp": 5, "armor": 1, "move": 2, "range": 2, "trait": "横竖最多走或攻击两格，路径上的棋子会挡路。"},
	"support_archer": {"name": "远征弓手", "attack_delivery": "ranged", "attack_projectile": "arrow", "attack": 3, "hp": 4, "armor": 0, "move": 1, "range": 2, "trait": "横竖走一格，可沿无阻挡的直线攻击两格。"},
	"support_medic": {"name": "远征医师", "attack_delivery": "ranged", "attack": 2, "hp": 4, "armor": 0, "move": 1, "range": 1, "diagonal": true, "heal": 2, "trait": "横竖斜走一格，落位时治疗相邻且缺血最多的友方 2 点生命。"},
	"support_guard": {"name": "远征卫士", "attack": 2, "hp": 6, "armor": 2, "move": 1, "range": 1,
		"trait": "横竖走一格，带 2 点护甲登场。", "board_trait": "带 2 点护甲登场。"},
	"support_caster": {"name": "远征术士", "attack_delivery": "ranged", "attack": 3, "hp": 4, "armor": 0, "move": 1, "range": 1, "trait": "横竖走一格。"},
}
const PARTNERS = {
	"highdrake": {"attack": 5, "hp": 6, "armor": 1, "move": 2, "trait": "横竖最多走两格，路径上的棋子会挡路。"},
	"lorne": {"attack": 3, "hp": 5, "armor": 0, "range": 2, "trait": "横竖走一格，可沿无阻挡的直线攻击两格。"},
	"eve": {"attack": 2, "hp": 5, "armor": 0, "diagonal": true, "heal": 3, "trait": "横竖斜走一格。落位时治疗相邻、缺血最多的一名友方 3 点生命。"},
	"ember": {"attack": 4, "hp": 5, "armor": 0, "trait": "横竖走一格。"},
	"oathguard": {"attack": 3, "hp": 7, "armor": 3,
		"trait": "横竖走一格，带着 3 点护甲登场。", "board_trait": "带着 3 点护甲登场。"},
}
const PARTNER_CARDS = {
	"frost_archer": {"name": "霜林弓手", "cost": 2, "attack": 3, "hp": 5},
	"storm_caller": {"name": "引雷术士", "cost": 2},
	"wind_runner": {"name": "逐风帆手", "cost": 3},
	"stone_guard": {"name": "高地搬运工", "cost": 4},
	"ironforge": {"name": "矮人铁匠", "cost": 3},
	"granite": {"name": "山岭石匠", "cost": 2},
	"mistleaf": {"name": "湿地园丁", "cost": 2},
	"willow": {"name": "林溪钓手", "cost": 3, "diagonal": true,
		"trait": "横竖走一格，可沿无阻挡的直线攻击两格。可以斜向移动或攻击一格。"},
	"ashhorn": {"name": "沙丘提灯人", "cost": 3},
	"oathguard": {"name": "遗迹门卫", "cost": 2},
	"highdrake": {"name": "山岭酒客", "cost": 3},
	"cloudscale": {"name": "草原索具工", "cost": 2},
	"longroad": {"name": "平原向导", "cost": 3, "move": 2,
		"trait": "横竖最多走两格，可沿无阻挡的直线攻击两格。"},
	"fieldmedic": {"name": "随船医师", "cost": 3},
	"siltguard": {"name": "湿地摆渡人", "cost": 3},
	"seasons": {"name": "林地厨师", "cost": 2, "heal": 1,
		"trait": "横竖走一格，可沿无阻挡的直线攻击两格。落位时治疗相邻的最缺血友方 1 点。"},
	"earth_god": {"name": "山地木匠", "cost": 3},
	"sky_god": {"name": "沙丘瞭望员", "cost": 3, "range": 3,
		"trait": "横竖走一格，可沿无阻挡的直线攻击三格。"},
	"snowforge": {"name": "雪岭修理工", "cost": 3},
	"cen": {"name": "林地猎手", "cost": 3, "attack": 4, "hp": 6},
	"lorne": {"name": "山道送酒人", "cost": 2, "diagonal": true,
		"trait": "横竖走一格，可沿无阻挡的直线攻击两格。可以斜向移动或攻击一格。"},
	"eve": {"name": "精灵医师", "cost": 3},
	"grit": {"name": "龙族渔人", "cost": 4},
	"ember": {"name": "恶魔炉工", "cost": 3},
	"tide": {"name": "沿岸水手", "cost": 3, "armor": 2,
		"trait": "横竖走一格，可沿无阻挡的直线攻击两格。带着 2 点护甲登场。",
		"board_trait": "带着 2 点护甲登场。"},
}
const SUPPORT_COSTS = {
	"support_vanguard": 3, "support_archer": 2, "support_medic": 2, "support_guard": 2, "support_caster": 1,
}
const ACTIONS = {
	"blade": {"cost": 2, "name": "巡路短刃", "kind": "weapon", "attack_delivery": "melee", "icon": "trail_blade", "attack": 2, "trait": "仅近战棋子可装备。攻击 +2。替换下来的武器牌回到手牌。"},
	"pike": {"cost": 2, "name": "护沿短戟", "kind": "weapon", "attack_delivery": "melee", "icon": "frontier_guard_weapon", "attack": 1, "range": 2, "trait": "仅近战棋子可装备。攻击 +1，可沿无阻挡的直线攻击两格。替换下来的武器牌回到手牌。"},
	"staff": {"cost": 3, "name": "分枝诊杖", "kind": "weapon", "attack_delivery": "ranged", "icon": "grove_mender_weapon", "attack": 2, "trait": "仅远程棋子可装备。攻击 +2。替换下来的武器牌回到手牌。"},
	"brace": {"cost": 1, "name": "护身", "kind": "spell", "icon": "shield", "art": "brace", "armor": 3, "trait": "选一枚友方棋子，增加 3 点护甲。"},
	"ward": {"cost": 2, "name": "列阵", "kind": "spell", "icon": "shield", "art": "ward", "armor": 2, "column": true, "trait": "选一枚友方棋子，同列所有己方棋子各获得 2 点护甲。"},
	"ember_spell": {"cost": 1, "name": "余烬", "kind": "spell", "icon": "spell_ember", "damage": 2, "trait": "对射程内的敌棋造成 2 点伤害。射程为所选友方棋子横竖 2 格，路径须畅通。"},
	"ice_spell": {"cost": 1, "name": "冰针", "kind": "spell", "icon": "spell_ice", "damage": 1, "slow": true, "trait": "对射程内的敌棋造成 1 点伤害，并使其下回合最多移动 1 格。从所选友方棋子横竖施放，射程 2 格，路径须畅通。"},
	"mend_spell": {"cost": 1, "name": "回春", "kind": "spell", "icon": "spell_mend", "heal": 2, "trait": "选一枚受伤的友方棋子，回复 2 点生命。"},
	"bandage_card": {"cost": 1, "name": "包扎", "kind": "spell", "icon": "spell_bandage", "heal": 3, "trait": "选一枚受伤的友方棋子，回复 3 点生命。"},
	"broth_card": {"cost": 1, "name": "热汤", "kind": "spell", "icon": "balanced_broth_jar", "art": "broth_card", "armor": 1, "heal": 2, "trait": "选一枚友方棋子，回复 2 点生命并获得 1 点护甲。"},
	"cup_card": {"cost": 1, "name": "递饮", "kind": "spell", "icon": "passing_cup", "art": "cup_card", "armor": 2, "cup": true, "trait": "选一枚友方伙伴，使其获得 2 点护甲。若主战者与其相邻，主战者回复 1 点生命。"},
	"loaf_card": {"cost": 2, "name": "分食", "kind": "spell", "icon": "divided_warm_loaf", "art": "loaf_card", "armor": 1, "heal": 1, "row": true, "trait": "选一枚友方棋子，同排友方各回复 1 点生命并获得 1 点护甲。"},
	"tailwind_spell": {"cost": 2, "name": "顺风", "kind": "spell", "icon": "spell_tailwind", "relocate": "straight",
		"trait": "将所选友方棋子横竖移动最多 2 格到空格，路径须畅通。减速时最多走 1 格。可在普通走棋后施放。"},
	"sidestep_spell": {"cost": 1, "name": "斜步", "kind": "spell", "icon": "spell_sidestep", "relocate": "diagonal",
		"trait": "将所选友方棋子斜移 1 格到空格。可在普通走棋后施放。"},
}
const UNLOCKABLE_SPELLS = ["ember_spell", "ice_spell", "mend_spell", "tailwind_spell", "sidestep_spell"]
const COLLECTION_CARDS = {
	"spark_needle": {"cost": 1, "name": "跳火针", "kind": "spell", "icon": "conductive_needle", "art": "spark_needle",
		"damage": 1, "cast_range": 3, "trait": "对所选友方棋子横竖 3 格内的敌棋造成 1 点伤害，路径须畅通。"},
	"field_dressing": {"cost": 1, "name": "裹伤", "kind": "spell", "icon": "tender_gauze", "art": "field_dressing",
		"heal": 1, "armor": 1, "trait": "选一枚友方棋子，回复 1 点生命并获得 1 点护甲。"},
	"thin_frost": {"cost": 1, "name": "薄霜", "kind": "spell", "icon": "rime_thimble", "art": "thin_frost",
		"damage": 2, "slow": true, "trait": "对所选友方棋子横竖 2 格内的敌棋造成 2 点伤害，并使其下回合最多移动 1 格。路径须畅通。"},
	"windbreak": {"cost": 2, "name": "挡风列", "kind": "spell", "icon": "gale_runner_armor", "art": "windbreak",
		"row": true, "armor": 2, "trait": "选一枚友方棋子，同排友方各获得 2 点护甲。"},
	"stone_shard": {"cost": 3, "name": "岩刺", "kind": "spell", "icon": "stone_vow_weapon", "art": "stone_shard",
		"damage": 4, "trait": "对所选友方棋子横竖 2 格内的敌棋造成 4 点伤害，路径须畅通。"},
	"camp_respite": {"cost": 3, "name": "营火歇息", "kind": "spell", "icon": "shared_kettle_lid", "art": "camp_respite",
		"row": true, "heal": 3, "armor": 1, "trait": "选一枚友方棋子，同排友方各回复 3 点生命并获得 1 点护甲。"},
	"furnace_surge": {"cost": 3, "name": "炉涌", "kind": "spell", "icon": "banked_ember_box", "art": "furnace_surge",
		"damage": 5, "trait": "对所选友方棋子横竖 2 格内的敌棋造成 5 点伤害，路径须畅通。"},
	"ironbark_guard": {"cost": 4, "name": "铁木甲", "kind": "spell", "icon": "stone_vow_armor", "art": "ironbark_guard",
		"armor": 8, "trait": "选一枚友方棋子，使其获得 8 点护甲。"},
	"cliffwind": {"cost": 4, "name": "断崖长风", "kind": "spell", "icon": "crossed_wind_chimes", "art": "cliffwind",
		"damage": 5, "cast_range": 3, "trait": "对所选友方棋子横竖 3 格内的敌棋造成 5 点伤害，路径须畅通。"},
	"firebreak": {"cost": 4, "name": "封火线", "kind": "spell", "icon": "ember_warden_armor", "art": "firebreak",
		"column": true, "heal": 1, "armor": 4, "trait": "选一枚友方棋子，同列友方各回复 1 点生命并获得 4 点护甲。"},
	"frost_tide": {"cost": 4, "name": "冻潮冰锋", "kind": "spell", "icon": "rime_path_weapon", "art": "frost_tide",
		"damage": 5, "cast_range": 3, "slow": true,
		"trait": "对所选友方棋子横竖 3 格内的敌棋造成 5 点伤害，并使其下回合最多移动 1 格。路径须畅通。"},
	"dune_shelter": {"cost": 5, "name": "沙脊掩护", "kind": "spell", "icon": "dune_keeper_armor", "art": "dune_shelter",
		"row": true, "heal": 2, "armor": 4, "trait": "选一枚友方棋子，同排友方各回复 2 点生命并获得 4 点护甲。"},
	"ashfall": {"cost": 5, "name": "赤灰陨火", "kind": "spell", "icon": "ember_warden_weapon", "art": "ashfall",
		"damage": 9, "trait": "对所选友方棋子横竖 2 格内的敌棋造成 9 点伤害，路径须畅通。"},
	"camp_spring": {"cost": 6, "name": "归营泉", "kind": "spell", "icon": "stillwater_stone", "art": "camp_spring",
		"column": true, "heal": 4, "armor": 3, "trait": "选一枚友方棋子，同列友方各回复 4 点生命并获得 3 点护甲。"},
	"thunderstrike": {"cost": 6, "name": "霆击", "kind": "spell", "icon": "storm_conductor_weapon", "art": "thunderstrike",
		"damage": 10, "trait": "对所选友方棋子横竖 2 格内的敌棋造成 10 点伤害，路径须畅通。"},
	"root_wall": {"cost": 7, "name": "森垒", "kind": "spell", "icon": "rootbound_bracelet", "art": "root_wall",
		"row": true, "armor": 7, "trait": "选一枚友方棋子，同排友方各获得 7 点护甲。"},
	"winter_lock": {"cost": 6, "name": "深冬封锁", "kind": "spell", "icon": "rime_path_accessory", "art": "winter_lock",
		"damage": 9, "cast_range": 3, "slow": true,
		"trait": "对所选友方棋子横竖 3 格内的敌棋造成 9 点伤害，并使其下回合最多移动 1 格。路径须畅通。"},
	"deepwater_refuge": {"cost": 7, "name": "深泉庇护", "kind": "spell", "icon": "tide_weaver_accessory", "art": "deepwater_refuge",
		"row": true, "heal": 6, "armor": 4, "trait": "选一枚友方棋子，同排友方各回复 6 点生命并获得 4 点护甲。"},
	"sunforge_flare": {"cost": 8, "name": "日铸焰火", "kind": "spell", "icon": "ember_warden_accessory", "art": "sunforge_flare",
		"damage": 12, "cast_range": 3, "trait": "对所选友方棋子横竖 3 格内的敌棋造成 12 点伤害，路径须畅通。"},
	"lantern_vigil": {"cost": 8, "name": "长灯守夜", "kind": "spell", "icon": "guard_candle_cap", "art": "lantern_vigil",
		"column": true, "heal": 5, "armor": 7, "trait": "选一枚友方棋子，同列友方各回复 5 点生命并获得 7 点护甲。"},
}
const PREP_CARDS = ["bandage_card", "broth_card", "cup_card", "loaf_card"]
const BASIC_SPELLS = ["brace", "ward"]
const KINDS = {"all": "全部", "partner": "伙伴", "weapon": "武器", "armor": "防具", "accessory": "饰品", "spell": "法术"}
const TALENTS = {
	"diagonal": {"name": "斜行", "text": "可以斜向移动或攻击一格。", "changes": {"diagonal": true}},
	"march": {"name": "疾行", "text": "可以横竖移动两格，路径须畅通。", "changes": {"move": 2}},
	"range": {"name": "远射", "text": "可沿无阻挡的直线攻击三格。", "changes": {"range": 3}},
	"heal": {"name": "援护", "text": "落位时治疗相邻、缺血最多的一名友方 4 点生命。", "changes": {"heal": 4}},
	"guard": {"name": "坚守", "text": "入场额外获得 2 点护甲。", "changes": {}},
}

static func definition(id: String, rank: int = 0) -> Dictionary:
	if id == "coat":
		return Gear.card({"definition_id": "padded_coat", "quality": "common", "enhance_level": 0})
	if ACTIONS.has(id):
		return ACTIONS[id]
	if COLLECTION_CARDS.has(id):
		return COLLECTION_CARDS[id]
	if SUPPORT.has(id):
		var support: Dictionary = SUPPORT[id].duplicate()
		support.kind = "partner"
		support.portrait = id
		support.cost = 2
		support.hp += STARTING_PARTNER_HP_BONUS
		balance_ranged(support)
		support.cost = SUPPORT_COSTS[id]
		return support
	if not Catalog.COMPANIONS.has(id):
		return {}
	var actor: Dictionary = Catalog.COMPANIONS[id]
	var ranged := is_ranged(actor)
	var entry := {"name": actor.name, "kind": "partner", "portrait": id, "cost": 2,
		"attack_delivery": actor.get("attack_delivery", "melee"),
		"attack_projectile": "arrow" if is_archer(actor) else "energy",
		"attack": maxi(2, roundi(float(actor.attack) / 6.0)),
		"hp": maxi(4, roundi(float(actor.hp) / 16.0)), "armor": 0, "move": 1, "range": 2 if ranged else 1,
		"trait": "横竖走一格，可沿无阻挡的直线攻击两格。" if ranged else "横竖移动或攻击一格。"}
	entry.merge(PARTNERS.get(id, {}), true)
	entry.hp += STARTING_PARTNER_HP_BONUS
	balance_ranged(entry)
	entry.merge(PARTNER_CARDS.get(id, {}), true)
	if entry.move > 1:
		entry.range = maxi(entry.range, entry.move)
	if rank >= 1:
		entry.hp += 2
	if rank >= 2:
		entry.hp += 1
		entry.armor += 1
	if rank >= 3:
		var talent := breakthrough_talent(id)
		entry.attack += 1
		entry.armor += int(talent.get("armor_bonus", 0))
		entry.merge(talent.changes, true)
		entry.trait += "\n天赋 · %s。%s" % [talent.name, talent.text]
	return entry

static func is_ranged(piece: Dictionary) -> bool:
	return piece.get("attack_delivery", "melee") == "ranged"

static func attack_type(entry: Dictionary) -> String:
	return "远程" if is_ranged(entry) else "近战"

static func card_attack_type(card: Dictionary) -> String:
	return attack_type(card) if card.get("kind") == "partner" or equipment_slot(card) == "weapon" else ""

static func weapon_fits(card: Dictionary, piece: Dictionary) -> bool:
	return equipment_slot(card) != "weapon" or is_ranged(card) == is_ranged(piece)

static func requires_spell_source(card: Dictionary) -> bool:
	return card.get("kind") == "spell" and (card.has("damage") or card.has("relocate"))

static func is_healing_card(card: Dictionary) -> bool:
	return card.get("kind") != "partner" and (card.has("heal") or card.get("cup", false))

static func is_armor_spell(card: Dictionary) -> bool:
	return card.get("kind") == "spell" and int(card.get("armor", 0)) > 0

static func balance_ranged(piece: Dictionary, starts_on_board: bool = false) -> void:
	if not is_ranged(piece):
		return
	if not starts_on_board:
		piece.cost += 1
	piece.hp -= 1
	if piece.attack >= 3:
		piece.attack -= 1

static func equipment_slot(card: Dictionary) -> String:
	return "weapon" if card.get("kind") == "weapon" else card.get("slot", "")

static func is_archer(actor: Dictionary) -> bool:
	return actor.get("skill") in ["frost_arrow", "trail_shot"] or actor.get("ultimate") == "arrow_rain"

static func breakthrough_talent(id: String) -> Dictionary:
	if id in ["eve", "fieldmedic", "mistleaf"]:
		return TALENTS.heal
	if id in ["grit", "oathguard", "granite", "stone_guard", "snowforge", "siltguard", "sky_god"]:
		return {"name": TALENTS.guard.name, "text": TALENTS.guard.text, "changes": {}, "armor_bonus": 2}
	if id in ["highdrake", "ember", "cloudscale", "wind_runner"]:
		return TALENTS.diagonal
	return TALENTS.range if Catalog.COMPANIONS[id].attack_delivery == "ranged" else TALENTS.march

static func owned_definition(id: String, actors: Dictionary, state: Dictionary = {}) -> Dictionary:
	if id.begins_with("gear:"):
		var instance: Dictionary = state.get("gear_instances", {}).get(id.trim_prefix("gear:"), {})
		return {} if instance.is_empty() else Gear.card(instance)
	return definition(id, int(actors.get(id, {}).get("breakthrough", 0)))

static func collection(actors: Dictionary, state: Dictionary = {}, legacy_support: bool = false) -> Array[String]:
	var result: Array[String] = []
	if legacy_support:
		result.assign(SUPPORT.keys())
	var starter_partners: Array = STARTER_PARTNERS if state.get("starter_loadout", false) else []
	for id in Catalog.COMPANIONS:
		var actor: Variant = actors.get(id)
		if id in starter_partners or (actor is Dictionary and actor.get("joined", false)):
			result.append(id)
	if state.is_empty():
		result.append_array(["blade", "pike", "coat"])
	result.append_array(BASIC_SPELLS)
	for id in UNLOCKABLE_SPELLS:
		if id in state.get("spell_collection", []):
			result.append(id)
	for uid in state.get("gear_instances", {}):
		var owner: Dictionary = state.gear_instances[uid].owner
		if owner.kind == "actor" and actors.get(owner.id, {}).get("joined", false):
			result.append("gear:" + str(uid))
	result.append_array(COLLECTION_CARDS.keys())
	return result

static func is_victory_card(id: String, state: Dictionary) -> bool:
	if not COLLECTION_CARDS.has(id) and id not in BASIC_SPELLS and id not in state.get("spell_collection", []):
		return false
	return definition(id).get("kind") == "spell"

static func migrate_deck(deck: Array, actors: Dictionary) -> Array:
	var result := deck.duplicate()
	for i in result.size():
		var id: Variant = result[i]
		if id is String and LEGACY_STARTERS.has(id):
			var actor: Variant = actors.get(id)
			if actor is Dictionary and not actor.get("joined", false):
				result[i] = LEGACY_STARTERS[id]
	return result

static func limit(id: String) -> int:
	return 2 if id == "coat" or ACTIONS.has(id) or COLLECTION_CARDS.has(id) else 1

static func valid_deck(deck: Variant, actors: Dictionary, require_minimum: bool = false, state: Dictionary = {}, legacy_support: bool = false) -> bool:
	if not deck is Array or (require_minimum and deck.size() < MIN_DECK_SIZE):
		return false
	var available := collection(actors, state, legacy_support)
	var counts := {}
	for id in deck:
		if not id is String or id not in available:
			return false
		counts[id] = int(counts.get(id, 0)) + 1
		if counts[id] > limit(id):
			return false
	return true

static func stats(entry: Dictionary) -> String:
	return "攻 %d · 血 %d · 甲 %d" % [entry.attack, entry.hp, entry.armor]

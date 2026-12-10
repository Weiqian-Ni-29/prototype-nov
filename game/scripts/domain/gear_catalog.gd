extends RefCounted

const DATA = {
	"ember_warden_weapon": {"attack_delivery": "melee", "name": "截焰林钩", "slot": "weapon", "set_id": "ember_warden", "stats": {"attack": 4}, "story": "灯油仓的长钩。最后一车油进仓后，工人用它从里面钩住了门。", "source": "森林藏物点；林缘商人武器库存。"},
	"ember_warden_armor": {"name": "炭衬守夜衣", "slot": "armor", "set_id": "ember_warden", "stats": {"defense": 3}, "story": "炭灰洗不干净。领口的名字也一样，擦过三遍，仍认得出一个偏旁。", "source": "森林藏物点；林缘商人护甲库存。"},
	"ember_warden_accessory": {"name": "封口余炭筒", "slot": "accessory", "set_id": "ember_warden", "stats": {"speed": 8}, "story": "老石收起炉底余炭。修钟所需的那一点火，从来没有记进借光账。", "source": "森林藏物点；林缘商人饰品库存。"},
	"tide_weaver_weapon": {"attack_delivery": "ranged", "name": "分汊导流杖", "slot": "weapon", "set_id": "tide_weaver", "stats": {"attack": 4}, "story": "旧排水渠的铁叉。燕姐说，海水认得的路比官图多。", "source": "沼泽藏物点；渡口商人武器库存。"},
	"tide_weaver_armor": {"name": "浸线短披", "slot": "armor", "set_id": "tide_weaver", "stats": {"defense": 3}, "story": "披风浸过二十七夜的盐水。翻起下摆，可以看见一块干净的船票形状。", "source": "沼泽藏物点；渡口商人护甲库存。"},
	"tide_weaver_accessory": {"name": "回潮结绳", "slot": "accessory", "set_id": "tide_weaver", "stats": {"speed": 8}, "story": "每上船一人便打一个结。燕姐从不按名字数这些结。", "source": "沼泽藏物点；渡口商人饰品库存。"},
	"rime_path_weapon": {"attack_delivery": "melee", "name": "刻霜短镐", "slot": "weapon", "set_id": "rime_path", "stats": {"attack": 4}, "story": "冷库里用来敲冰的短镐。仓单写着满载，镐尖却一路碰到了墙。", "source": "山地藏物点；山道商人武器库存。"},
	"rime_path_armor": {"name": "钉纹行霜袄", "slot": "armor", "set_id": "rime_path", "stats": {"defense": 3}, "effect": "当你将受到至少持续两次行动的迟缓时，持续时间缩短一次行动，至少保留一次。每场最多两次。同一次迟缓最多缩短一次，减速幅度照旧。", "story": "领配给的人把小铁片缝进衣里。等得久了，铁比灯光更能留住一点暖。", "source": "山地藏物点；山道商人护甲库存。"},
	"rime_path_accessory": {"name": "霜纹记步扣", "slot": "accessory", "set_id": "rime_path", "stats": {"speed": 8}, "effect": "如果你打中的第一个目标在你出手前就已迟缓，你在这次行动结束后回复 2 点魔力。每场最多两次。", "story": "扣片每拨一次，就能离开队伍休息一刻。没人知道谁先把它拨了回去。", "source": "湿地藏物点；山道商人饰品库存。"},
	"storm_conductor_weapon": {"attack_delivery": "ranged", "name": "分流测杆", "slot": "weapon", "set_id": "storm_conductor", "stats": {"attack": 4}, "story": "借光钟下的测杆。停钟以前，老石不肯让学徒碰另一端。", "source": "废墟藏物点；测绘商人武器库存。"},
	"storm_conductor_armor": {"name": "断环绝缘衣", "slot": "armor", "set_id": "storm_conductor", "stats": {"defense": 3}, "story": "老石自己添的绝缘垫。报修单上没有这一笔，他怕再被问为什么。", "source": "废墟藏物点；测绘商人护甲库存。"},
	"storm_conductor_accessory": {"name": "记闪小铃", "slot": "accessory", "set_id": "storm_conductor", "stats": {"speed": 8}, "story": "小铃记下电线的闪动。三短，一长，听着像海上有人敲门。", "source": "湿地藏物点；测绘商人饰品库存。"},
	"gale_runner_weapon": {"attack_delivery": "melee", "name": "折羽引风刃", "slot": "weapon", "set_id": "gale_runner", "stats": {"attack": 4}, "story": "邮路风标磨成的薄刃。能割开封条，也能割开捆住邮袋的绳。", "source": "平原藏物点；驿路商人武器库存。"},
	"gale_runner_armor": {"name": "夹信轻斗篷", "slot": "armor", "set_id": "gale_runner", "stats": {"defense": 3}, "story": "内层夹着一封没有寄件人的信。外层的肩痕，恰好压着你的旧伤。", "source": "平原藏物点；驿路商人护甲库存。"},
	"gale_runner_accessory": {"name": "晴野路哨", "slot": "accessory", "set_id": "gale_runner", "stats": {"speed": 8}, "effect": "提高速度。", "story": "退件所的门曾认得这个哨音。后来换了锁，门里的人却没换。", "source": "平原藏物点；驿路商人饰品库存。"},
	"stone_vow_weapon": {"attack_delivery": "melee", "name": "验层短锤", "slot": "weapon", "set_id": "stone_vow", "stats": {"attack": 4}, "story": "老石用它听钟壁的裂缝。敲到一处时，他总会少报一声。", "source": "山地藏物点；矿道商人武器库存。"},
	"stone_vow_armor": {"name": "承梁铆甲", "slot": "armor", "set_id": "stone_vow", "stats": {"defense": 3}, "story": "闸门废梁打成的胸甲。内衬很软，是老关从家里带来的。", "source": "山地藏物点；矿道商人护甲库存。"},
	"stone_vow_accessory": {"name": "回响铅垂", "slot": "accessory", "set_id": "stone_vow", "stats": {"speed": 8}, "effect": "普通攻击、施放技能、使出终结技或防御后，若你行动前已有护盾且还活着，回复 2 点魔力。每场最多两次。", "story": "铅垂悬在钟心正下方。钟走得越准，它偏得越远。", "source": "山地藏物点；矿道商人饰品库存。"},
	"dune_keeper_weapon": {"attack_delivery": "ranged", "name": "刻量汲水杖", "slot": "weapon", "set_id": "dune_keeper", "stats": {"attack": 4}, "story": "取水口旧量杖。低于最后一道刻痕的水，原本留给不在册的人。", "source": "沙漠藏物点；沙路商人武器库存。"},
	"dune_keeper_armor": {"name": "双层遮砂袍", "slot": "armor", "set_id": "dune_keeper", "stats": {"defense": 3}, "story": "东岸带来的罩袍。口袋里有细砂，没有砂港的盐霜。", "source": "沙漠藏物点；沙路商人护甲库存。"},
	"dune_keeper_accessory": {"name": "划额水囊扣", "slot": "accessory", "set_id": "dune_keeper", "stats": {"speed": 8}, "story": "领水时拨一格。小满发现有人的扣片一次也没动，就把自己的杯递了过去。", "source": "沙漠藏物点；沙路商人饰品库存。"},
	"grove_mender_weapon": {"attack_delivery": "ranged", "name": "分枝诊杖", "slot": "weapon", "set_id": "grove_mender", "stats": {"attack": 4}, "effect": "你用治疗技能给自己或选中的存活队友治疗时，治疗量提高 8%。药品、额外治疗和战后恢复照旧。", "story": "苏医生值夜时倚过的诊杖。杖头挂着钥匙，病人看它比看药还久。", "source": "森林藏物点；草药商人武器库存。"},
	"grove_mender_armor": {"name": "青衬换药衣", "slot": "armor", "set_id": "grove_mender", "stats": {"defense": 3}, "effect": "在森林战斗时，你受到的治疗提高 8%，也包括装备给你的额外治疗。", "story": "系带全在前面。裁衣人想让病人自己解开，出院单却仍需别人签字。", "source": "森林藏物点；草药商人护甲库存。"},
	"grove_mender_accessory": {"name": "余药枝匣", "slot": "accessory", "set_id": "grove_mender", "stats": {"speed": 8}, "effect": "你的治疗技能把人治满且还有剩余时，给第一个符合条件的目标加盾。护盾为剩余治疗量的一半，最多为目标生命上限的 3%，持续全场接下来四次行动。每场最多两次。", "story": "药匣空了一格，里面原装糖。苏医生说不是给孩子的，没人信。", "source": "森林藏物点；草药商人饰品库存。"},
	"grave_wayfarer_weapon": {"attack_delivery": "ranged", "name": "稳载配重杖", "slot": "weapon", "set_id": "grave_wayfarer", "stats": {"attack": 4}, "story": "棺船用来稳住货的配重杖。燕姐卸货那天，把它横作了扶手。", "source": "废墟藏物点；旧道商人武器库存。"},
	"grave_wayfarer_armor": {"name": "渡途束载衣", "slot": "armor", "set_id": "grave_wayfarer", "stats": {"defense": 3}, "story": "衣背绑带能背很沉的箱子。最内侧缝着一只没有地址的布袋。", "source": "废墟藏物点；旧道商人护甲库存。"},
	"grave_wayfarer_accessory": {"name": "未尽归途牌", "slot": "accessory", "set_id": "grave_wayfarer", "stats": {"speed": 8}, "effect": "防御开始时若迟缓还剩至少两次行动，先额外缩短一次，至少留一次，再照常扣去本次行动。每场最多两次。同一次迟缓最多被装备额外缩短一次。", "story": "牌上名字被擦掉了。来问路的女人，仍能一字不差地念出来。", "source": "废墟藏物点；旧道商人饰品库存。"},
	"frontier_guard_weapon": {"attack_delivery": "melee", "name": "护沿短戟", "slot": "weapon", "set_id": "frontier_guard", "stats": {"attack": 4}, "effect": "普通攻击开始时你有护盾，这次普攻直接伤害提高 8%。", "story": "老关削短了戟刃，好在门内转身。门外那一面，他很久没去过了。", "source": "平原藏物点；边境商人武器库存。"},
	"frontier_guard_armor": {"name": "补钉门卫甲", "slot": "armor", "set_id": "frontier_guard", "stats": {"defense": 3}, "effect": "敌人出手前你的生命不足一半时，这次攻击对你的第一段直接伤害降低 12%。每场最多三次。", "story": "补过的甲比旧甲重。黄手套塞在里面，轻得总让人以为丢了。", "source": "废墟藏物点；边境商人护甲库存。"},
	"frontier_guard_accessory": {"name": "交岗铜扣", "slot": "accessory", "set_id": "frontier_guard", "stats": {"speed": 8}, "effect": "防御后，你额外获得 5 点能量，最高 100。每场最多两次。", "story": "换岗时敲两声，再等一声。老关等到第三声时，总以为是小禾。", "source": "平原藏物点；边境商人饰品库存。"},
	"road_surveyor_weapon": {"attack_delivery": "melee", "name": "试路折刃", "slot": "weapon", "set_id": "road_surveyor", "stats": {"attack": 4}, "effect": "每场战斗第一次打中出手前满血的敌人时，对它的直接伤害提高 10%。群攻只给第一个符合条件的目标加伤。", "story": "信使削去路上的记号。不是忘路，是怕查册的人跟过来。", "source": "平原藏物点；旧驿商人武器库存。"},
	"road_surveyor_armor": {"name": "图袋夹层衣", "slot": "armor", "set_id": "road_surveyor", "stats": {"defense": 3}, "story": "内外两张图在东岸分开。交给钟局的那张，海边什么也没有。", "source": "废墟藏物点；旧驿商人护甲库存。"},
	"road_surveyor_accessory": {"name": "待核里程盘", "slot": "accessory", "set_id": "road_surveyor", "stats": {"speed": 8}, "effect": "你首次从一个野外藏物点领到装备时，回复 3 点魔力。每天最多在两处触发。满魔力时不扣次数，那处藏物也只能领一回。", "story": "阿墨核过它的里程。你走的路，比你名下登记的年月还长。", "source": "平原藏物点；旧驿商人饰品库存。"},
	"oath_witness_weapon": {"attack_delivery": "melee", "name": "未开锋誓刃", "slot": "weapon", "set_id": "oath_witness", "stats": {"attack": 4}, "effect": "如果你出手时，第一个被你打中的敌人就已迟缓，而且被打后还活着，这个敌人下一次有效行动的直接伤害降低 10%。每场最多两次。同类效果只取较强的一项，较弱或相同效果不会刷新时间。", "story": "闻议员将钝刃横在票箱前。最初是为了防人动手，后来连伸手投票也要许可。", "source": "废墟藏物点；旧约商人武器库存。"},
	"oath_witness_armor": {"name": "证词护心衣", "slot": "armor", "set_id": "oath_witness", "stats": {"defense": 3}, "effect": "敌人出手前你已迟缓时，这次攻击对你的第一段直接伤害降低 8%。每场最多三次。", "story": "内袋装着最早的借光契约。纸上写着可以拒绝，没有写沉默算同意。", "source": "平原藏物点；旧约商人护甲库存。"},
	"oath_witness_accessory": {"name": "双名见证章", "slot": "accessory", "set_id": "oath_witness", "stats": {"speed": 8}, "effect": "防御后，给同场活着的其他队员中剩余生命比例最低的一人加盾。护盾为其生命上限的 3%，持续全场接下来四次行动。每场最多两次，独自出战时不触发。", "story": "两边原有两个人的签名。新印压得太深，像只剩同一个人。", "source": "平原藏物点；旧约商人饰品库存。"},
	"trail_blade": {"attack_delivery": "melee", "name": "巡路短刃", "slot": "weapon", "set_id": "", "stats": {"attack": 4}, "effect": "提高攻击力。", "story": "退件所留下的拆信刀。刀背很钝，割纸的人却在护手上留下了血。", "source": "既有初始装备/初始库存及既有商人装备渠道，不追送新副本。"},
	"padded_coat": {"name": "夹棉旅衣", "slot": "armor", "set_id": "", "stats": {"defense": 3}, "effect": "提高防御力。", "story": "左袖缺了一片布。有人说送件人遇见伤者时，总会先卷起这一边。", "source": "既有初始装备/初始库存及既有商人装备渠道，不改旧解锁条件。"},
	"lamp_charm": {"name": "旧灯护符", "slot": "accessory", "set_id": "", "stats": {"speed": 8}, "effect": "提高速度。", "story": "旧灯芯烧尽了，壳上仍有温度。小满说别把它当新灯的替代品。", "source": "既有初始装备/初始库存及既有商人装备渠道，不变成任务奖励放大器。"},
}

const SETS = {
	"ember_warden": {"name": "灰烬守望", "terrain": ["forest"], "story": "灯油仓的工人守着别人借来的光。停工那天，他们把自己的火种带回了家。"},
	"tide_weaver": {"name": "潮痕编织", "terrain": ["swamp"], "story": "棺船白天运货，夜里载人。燕姐没有换船，只把写货主名字的板翻了个面。"},
	"rime_path": {"name": "霜径行者", "terrain": ["mountain", "swamp"], "story": "冷库的门开了又关。负责看守的人不敢数里面还剩多少，却仍认真交班。"},
	"storm_conductor": {"name": "引雷测绘", "terrain": ["ruins", "swamp"], "story": "钟工都认得老石的改法。自动续借开始以后，他们很少再谈那次修理。"},
	"gale_runner": {"name": "逐风信使", "terrain": ["plains"], "story": "信使送过许多拒收回执。城里说从没收到，邮袋上的破口却越来越多。"},
	"stone_vow": {"name": "山根誓约", "terrain": ["mountain"], "story": "闸工把裂开的木梁换下来。老关收起其中一截，说这块等小禾回来再修。"},
	"dune_keeper": {"name": "沙海留泉", "terrain": ["desert"], "story": "从东岸来的船没有借光凭证。水手说天亮时就起航，砂港的人听不懂这个时刻。"},
	"grove_mender": {"name": "青枝医者", "terrain": ["forest"], "story": "医院救下过很多人。苏医生每天记得他们的病，却渐渐替他们决定了所有别的事。"},
	"grave_wayfarer": {"name": "渡途行者", "terrain": ["ruins"], "story": "燕姐的船有时载棺，有时载活人。她最不愿回答的是这两种生意哪种更自由。"},
	"frontier_guard": {"name": "边境守备", "terrain": ["plains", "ruins"], "story": "守闸的人害怕门外的空壳，也害怕门开以后，等不到的人再没有归处。", "two": "二件「先护自身」。你获得的护盾提高 10%，与遗器合计最多提高 30%。每次防御后可以获得生命上限 4% 的护盾，持续全场接下来四次行动。每场最多三次。", "three": "三件「破后补钉」。敌人打破你的护盾而你还活着时，全场接下来四次行动内，你下次防御会额外获得生命上限 8% 的护盾。护盾再持续四次行动。每场最多准备两次，未用掉的效果不会刷新。"},
	"road_surveyor": {"name": "旧驿勘路", "terrain": ["plains", "ruins"], "story": "钟局的地图没有东岸。老石把另一份塞进零件箱，等有人肯问那条路。", "two": "", "three": ""},
	"oath_witness": {"name": "停战见证", "terrain": ["ruins", "plains"], "story": "契约最初需要每个人答复。后来，闻议员学会替空椅子投票，盖章人学会替尚未出生的人签名。", "two": "二件「一人一份援护」。防御后，给剩余生命比例最低的一名存活队友援护。这名队友下次受到敌人的直接伤害时，那次攻击对他的所有直接伤害降低 12%。若没挨打，援护会在这名队友下一次有效行动结束后消失。每场最多两次，同类效果取较强的一项，自己的援护未用时不能再给。", "three": "三件「约束而非宰制」。如果你出手时，第一个被你打中的敌人就已迟缓，而且被打后还活着，这个敌人下一次有效行动的直接伤害降低 15%。每场最多两次，与武器效果取较强的一项。防御后若成功给一名迟缓至少还剩两次行动的队友加上二件援护，迟缓再缩短一次，至少留一次。每场最多两次，两项各算次数。"},
}

const SLOTS = ["weapon", "armor", "accessory"]
const QUALITIES = ["common", "fine", "rare", "epic", "legendary"]
const QUALITY_NAMES = ["普通", "精良", "稀有", "史诗", "传说"]
const QUALITY_MULTIPLIERS = [1.0, 1.15, 1.35, 1.60, 2.0]
const QUALITY_WEIGHTS = [45, 30, 15, 8, 2]
const PRICE_MULTIPLIERS = [1, 2, 3, 5, 8]
const SLOT_PRICES = {"weapon": 18, "armor": 21, "accessory": 24}
const LEGACY_PRICES = {"trail_blade": 12, "padded_coat": 15, "lamp_charm": 18}
const ARMOR_CARDS = {
	"stone_vow_armor": {"name": "磐纹重铠", "cost": 5, "damage_reduction": 2,
		"trait": "装备期间，敌方攻击和伤害法术的伤害减少 2 点。"},
	"frontier_guard_armor": {"name": "叠盾守甲", "cost": 5, "armor": 5, "damage_reduction": 1,
		"trait": "装备时，立即获得 5 点护甲。装备期间，敌方攻击和伤害法术的伤害减少 1 点。"},
	"padded_coat": {"name": "缀铁旅衣", "cost": 2, "damage_reduction": 1,
		"trait": "装备期间，敌方攻击和伤害法术的伤害减少 1 点。"},
	"oath_witness_armor": {"name": "逆刺战甲", "cost": 3, "counter_bonus": 2,
		"trait": "装备期间，受到敌方发起的近战普攻且承受伤害时，对攻击者的反击伤害增加 2 点。"},
	"ember_warden_armor": {"name": "血契铁衣", "cost": 3, "self_damage": 3, "armor": 6, "damage_reduction": 1,
		"trait": "装备时，先失去 3 点生命，可致死。存活时获得 6 点护甲。装备期间，敌方攻击和伤害法术的伤害减少 1 点。"},
}
const ARMOR_ALIASES = {
	"tide_weaver_armor": "padded_coat", "rime_path_armor": "padded_coat",
	"storm_conductor_armor": "oath_witness_armor", "gale_runner_armor": "padded_coat",
	"dune_keeper_armor": "frontier_guard_armor", "grove_mender_armor": "frontier_guard_armor",
	"grave_wayfarer_armor": "stone_vow_armor", "road_surveyor_armor": "oath_witness_armor",
}

static func roll_quality(roller: RandomNumberGenerator) -> String:
	var roll = roller.randi_range(0, 99)
	for i in QUALITIES.size():
		roll -= QUALITY_WEIGHTS[i]
		if roll < 0:
			return QUALITIES[i]
	return QUALITIES[0]

static func roll_definition(terrain: String, roller: RandomNumberGenerator, allowed_slots: Array = SLOTS, supplies: Array = []) -> String:
	var pool = supplies.duplicate()
	for id in DATA:
		var definition = DATA[id]
		if definition.slot not in allowed_slots or ARMOR_ALIASES.has(id):
			continue
		pool.append(id)
		if terrain in SETS.get(definition.set_id, {}).get("terrain", []):
			pool.append(id)
	return pool[roller.randi_range(0, pool.size() - 1)]

static func bonus(instance: Dictionary, stat: String) -> int:
	var definition = DATA[instance.definition_id]
	var base: int = definition.stats.get(stat, 0)
	var multiplier: float = QUALITY_MULTIPLIERS[QUALITIES.find(instance.quality)]
	return roundi(base * multiplier)

static func price(instance: Dictionary) -> int:
	var id: String = instance.definition_id
	var quality: int = QUALITIES.find(instance.quality)
	var base: int = LEGACY_PRICES.get(id, SLOT_PRICES[DATA[id].slot])
	return base * PRICE_MULTIPLIERS[quality]

static func label(instance: Dictionary) -> String:
	var title := display_name(instance.definition_id)
	var quality := QUALITIES.find(instance.quality)
	return "%s · %s" % [title, QUALITY_NAMES[quality]] if quality > 0 else title

static func display_name(id: String) -> String:
	return ARMOR_CARDS.get(ARMOR_ALIASES.get(id, id), DATA[id]).name


static func card(instance: Dictionary) -> Dictionary:
	var id: String = instance.definition_id
	var item: Dictionary = DATA[id]
	var slot: String = item.slot
	if slot == "armor":
		var armor_id: String = ARMOR_ALIASES.get(id, id)
		return ARMOR_CARDS[armor_id].merged({
			"kind": slot, "slot": slot, "icon": armor_id, "story": item.story
		})
	var theme: String = item.set_id
	var card_data := {"kind": slot, "name": label(instance), "icon": id,
		"slot": slot, "story": item.story}
	var text: Array[String] = []
	var extends_reach := theme in ["frontier_guard", "gale_runner", "storm_conductor"]
	if slot == "weapon":
		card_data.attack_delivery = item.attack_delivery
		card_data.attack = 1 if extends_reach else 2
		card_data.range = 2 if extends_reach else 0
		text.append("普通攻击 +%d" % card_data.attack)
		if extends_reach:
			text.append("横竖攻击射程至少 2，路径须畅通")
	else:
		card_data.hp_bonus = 1
		text.append("本场生命上限和当前生命各 +%d" % card_data.hp_bonus)
	var quality := QUALITIES.find(instance.quality)
	var guard := int(quality >= 2)
	if guard > 0:
		card_data.equip_guard = guard
		text.append("本场首次装备时额外获得 %d 点护甲" % guard)
	var heal := int(quality >= 4)
	if heal > 0:
		card_data.heal = heal
		text.append("本场首次装备时回复 %d 点生命" % heal)
	if slot == "weapon":
		card_data.cost = 3 if item.attack_delivery == "ranged" and not extends_reach else 2
	else:
		card_data.cost = 1 + int(guard + heal >= 2)
	var target := "友方棋子"
	if slot == "weapon":
		target = "友方远程棋子" if item.attack_delivery == "ranged" else "友方近战棋子"
	card_data.trait = "装备给一枚%s。%s。" % [target, "；".join(text)]
	return card_data

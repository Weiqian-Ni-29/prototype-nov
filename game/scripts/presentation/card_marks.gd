extends RefCounted
## Read the resolved card, including generated equipment, temporary spells and
## enemy reinforcements. Reach and attack delivery are independent in battle.

const Cards = preload("res://scripts/domain/card_catalog.gd")

static func role(card: Dictionary) -> String:
	var delivery := Cards.card_attack_type(card)
	if not delivery.is_empty():
		return delivery
	if card.kind != "spell":
		return Cards.KINDS[card.kind]
	if card.has("damage"):
		return "法攻"
	if card.has("relocate"):
		return "位移"
	if Cards.is_armor_spell(card):
		return "支援" if Cards.is_healing_card(card) else "防护"
	return "治疗"

static func scope(card: Dictionary) -> String:
	if card.kind == "partner":
		return "%d格" % card.get("range", card.get("move", 1))
	if card.kind == "weapon":
		return "武器"
	if card.has("damage"):
		return "%d格" % card.get("cast_range", 2)
	if card.kind != "spell" or card.has("relocate"):
		return ""
	if card.get("column", false):
		return "同列"
	if card.get("row", false):
		return "同排"
	return "伙伴" if card.get("cup", false) else "单体"

static func effect(card: Dictionary) -> String:
	match card.kind:
		"partner":
			var talents: Array[String] = []
			if card.get("diagonal", false):
				talents.append("斜攻" if card.get("heal", 0) > 0 else "斜攻1格")
			if card.get("move", 1) > 1:
				talents.append("移动%d格" % card.move)
			if card.get("heal", 0) > 0:
				talents.append("落位治疗%d" % card.heal)
			elif card.get("armor", 0) > 0:
				talents.append("护甲%d" % card.armor)
			if talents.is_empty():
				return "普攻免反伤" if Cards.is_ranged(card) else "普攻受反伤"
			return " ".join(talents)
		"weapon":
			var reach: int = card.get("range", 0)
			return "攻+%d 至少%d格" % [card.attack, reach] if reach > 0 else "攻击+%d" % card.attack
		"armor":
			if card.has("counter_bonus"):
				return "反击伤害+%d" % card.counter_bonus
			var armor := "护甲+%d " % card.armor if card.has("armor") else ""
			return armor + "减伤%d" % card.damage_reduction
		"accessory":
			return "血量和上限+%d" % card.hp_bonus
	if card.has("damage"):
		return "伤害%d" % card.damage + (" · 减速" if card.get("slow", false) else "")
	if card.has("relocate"):
		return "斜移1格" if card.relocate == "diagonal" else "直移最多2格"
	if Cards.is_armor_spell(card):
		return "护甲+%d" % card.armor + (" 回血%d" % card.heal if card.has("heal") else "")
	return "回血%d点" % card.heal

## Reserve a second line only for effects whose condition or cost matters.
static func condition(card: Dictionary) -> String:
	if card.get("self_damage", 0) > 0:
		return "先扣%d血 可致死" % card.self_damage
	if card.get("cup", false):
		return "相邻主战者+1血"
	if not Cards.equipment_slot(card).is_empty():
		var bonus: Array[String] = []
		if card.has("equip_guard"):
			bonus.append("甲+%d" % card.equip_guard)
		if card.has("heal"):
			bonus.append("回血%d" % card.heal)
		if not bonus.is_empty():
			return "首装" + " ".join(bonus)
	return ""

static func heading(card: Dictionary) -> String:
	return (role(card) + " " + scope(card)).strip_edges()

static func summary(card: Dictionary) -> String:
	var extra := condition(card)
	return heading(card) + " · " + effect(card) + (" · " + extra if not extra.is_empty() else "")

static func description(card: Dictionary) -> String:
	var lines: Array[String] = [summary(card)]
	if card.kind == "partner":
		lines.append(Cards.stats(card))
	lines.append(card.trait)
	return "\n".join(lines)

static func tooltip(card: Dictionary) -> String:
	return "%s · %d 费%s\n%s" % [card.name, card.cost, Cards.KINDS[card.kind], description(card)]

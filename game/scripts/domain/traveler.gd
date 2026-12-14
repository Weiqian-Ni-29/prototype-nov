extends RefCounted
## Only the signed departure changes a run. Legacy travelers retain their stats.
const POSTS := ["行脚驿使","守闸人","逐潮客"]
const LIVERY := ["靛蓝","朱砂","松青"]
const COLORS := ["2249ba","e84a29","0db298"]
const GIFTS := ["灯铢袋","青玉扣","赤绳结"]
const BENEFITS := ["开局多带 3 枚灯铢。","每场战斗初始护甲 +1。","每场战斗生命上限 +2。"]
const STATS := [Vector3i(4,13,1),Vector3i(3,14,2),Vector3i(5,11,0)]

static func _index(value: Variant, options: Array) -> int:
	return clampi(int(value), 0, options.size() - 1) if value is int or value is float else 0

static func normalize(raw: Dictionary) -> Dictionary:
	var alias := str(raw.alias).strip_edges().left(8) if raw.get("alias") is String else ""
	return {"alias": alias if alias else "无名客", "post": _index(raw.get("post"), POSTS),
		"coat": _index(raw.get("coat"), LIVERY), "gift": _index(raw.get("gift"), GIFTS)}

static func stats(profile: Dictionary) -> Vector3i:
	if profile.is_empty():
		return STATS[0]
	var p := normalize(profile)
	var values: Vector3i = STATS[p.post]
	values.y += 2 if p.gift == 2 else 0
	values.z += 1 if p.gift == 1 else 0
	return values

static func apply_to(run: RefCounted, raw: Dictionary) -> void:
	if raw.is_empty() or run.data.has("traveler"):
		return
	var p := normalize(raw)
	run.data.traveler = p
	run.data.actors.hero.name = p.alias
	if p.gift == 0:
		run.data.lamp_coins += 3
	if raw.has("deck"):
		run.data.card_deck = raw.deck.duplicate()

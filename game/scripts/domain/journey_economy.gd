extends RefCounted
## Journey cash rewards and merchant prices use the same lamp-coin scale.

const STARTING_COINS = 10
const ORDINARY_VICTORY = Vector2i(8, 10)
const ELITE_VICTORY = Vector2i(11, 14)
const FINAL_VICTORY = Vector2i(12, 16)
const CHEST = Vector2i(6, 8)
const EVENT_GAIN = 6
const EVENT_LOSS = 3

const FIRST_CARD_PACK = 8
const CARD_PACK = 12
const RELIC_PACK = 16
const FIRST_REFRESH = 2
const PACK_DISCOUNT_FLOOR = 5
const MAX_GEAR_RESALE = 7

# Prices reflect the printed chess effects, including how often they can trigger.
const PREPARATION_PRICES = {
	"stillwater_stone": 5, "patient_recovery_oil": 5, "unfolding_map_leaf": 5,
	"encounter_rubbing": 5, "mint_distillate": 7, "bitter_exchange_vial": 7, "cache_tracing_powder": 7,
}
const PASSIVE_PRICES = {
	"caution_compass": 8, "closing_weight": 8, "mended_buckle": 8, "quiet_abacus": 8,
	"surplus_cotton": 8, "tender_gauze": 8, "survey_tally": 8, "market_window": 8,
	"honest_ledger": 8, "terrain_caliper": 8, "bargaining_counter": 8, "survey_bonus_stamp": 8,
	"last_drop_cup": 8, "breath_reserve": 8, "witness_slate": 8, "price_pair_slip": 8,
	"lamp_badge": 14, "life_seed": 14, "dry_ink_seal": 14, "banked_ember_box": 14,
	"rime_thimble": 14, "closing_chime": 14,
}

static func relic_price(id: String, consumable: bool) -> int:
	return int(PREPARATION_PRICES.get(id, 6) if consumable else PASSIVE_PRICES.get(id, 11))

static func resale_value(price: int) -> int:
	return floori(price * 0.4)

static func gear_resale(quality_index: int) -> int:
	return clampi(3 + quality_index, 3, MAX_GEAR_RESALE)

static func refresh_cost(refresh_count: int) -> int:
	return FIRST_REFRESH + refresh_count

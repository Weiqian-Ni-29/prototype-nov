extends VBoxContainer

const UI = preload("res://scripts/presentation/card_ui.gd")
const Packs = preload("res://scripts/domain/shop_packs.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
const Effects = preload("res://scripts/presentation/shop_pack_effect.gd")

signal requested(action: String, id: String)

func setup(run: RefCounted, trader: String, feedback: String) -> void:
	name = "ShopView"
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	add_child(header)
	UI.label(header, "灯路商店", 30, UI.GOLD).size_flags_horizontal = SIZE_EXPAND_FILL
	UI.label(header, "%d 灯铢" % int(run.data.lamp_coins), 21, UI.GOLD).name = "ShopBalance"
	var cell: String = run.actor(trader).position
	var stock: Dictionary = run.shop_at(cell)
	var pending: Dictionary = run.data.get("pending_pack", {})
	var waiting := not pending.is_empty()
	if waiting:
		var resume_text := "继续开卡包"
		if pending.type == "relic":
			resume_text = "继续选遗器" if pending.opened else "继续开遗器包"
		elif pending.revealed.size() == Packs.CARD_COUNT:
			resume_text = "查看开包结果"
		var next := _button(self, resume_text, "resume")
		next.name = "ResumePack"
		UI.accent(next)
		next.grab_focus()
	var scroll := UI.scroll(self)
	var shelf := HBoxContainer.new()
	shelf.size_flags_horizontal = SIZE_EXPAND_FILL
	shelf.add_theme_constant_override("separation", 14)
	scroll.add_child(shelf)

	var feature := UI.panel(shelf, Color("172e26"), Color("ad8750"))
	var frame := feature.get_parent() as Control
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	feature.add_theme_constant_override("separation", 8)
	var art := Effects.new()
	art.custom_minimum_size = Vector2(150, 218)
	art.size_flags_vertical = SIZE_EXPAND_FILL
	feature.add_child(art)
	art.show_package("card")
	UI.label(feature, "行旅卡包", 24, UI.GOLD)
	var discount := " · 远征首包优惠" if int(run.data.packs_bought) == 0 else ""
	UI.label(feature, "每包 5 张 · 3 张法术、1 张武器／防具／饰品、1 张压轴牌%s%s" % [discount, run.pack_preview(cell)],
		15, UI.INK, true)
	var buy_card := _offer(feature, "购买卡包", "card", Packs.card_price(run.data), stock.get("card_pack", false),
		waiting, int(run.data.lamp_coins))
	buy_card.name = "BuyCardPack"
	UI.accent(buy_card)
	if not buy_card.disabled:
		buy_card.grab_focus()

	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 9)
	shelf.add_child(right)
	UI.label(right, "遗器货架", 23, UI.GOLD)
	for id in stock.get("relic_stock", {}):
		if not Relics.available_in_route(id, run.data.has("journey")):
			continue
		var body := UI.panel(right)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		body.add_child(row)
		var icon := UI.art(row, {"icon": id}, Vector2(55, 55))
		icon.size_flags_vertical = SIZE_SHRINK_CENTER
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(copy)
		var relic: Dictionary = Relics.DATA[id]
		UI.label(copy, relic.name, 18, UI.GOLD, true)
		UI.label(copy, ("%s · " % ("消耗型" if relic.type == "C" else "常驻型")) +
			Relics.current_effect(id), 14, UI.INK, true)
		var price := Packs.relic_price(id)
		var buy := _button(row, "%d  买入" % price if int(run.data.lamp_coins) >= price else "%d  灯铢不足" % price, "relic", id)
		buy.name = "BuyRelic_" + id
		buy.size_flags_vertical = SIZE_SHRINK_CENTER
		buy.disabled = waiting or int(run.data.lamp_coins) < price \
			or (relic.type == "P" and int(run.data.relic_inventory.get(id, 0)) > 0)
	if stock.get("relic_pack", false):
		var chest := UI.panel(right, Color("273a30"), Color("ad8750"))
		var chest_row := HBoxContainer.new()
		chest.add_child(chest_row)
		var chest_art := Effects.new()
		chest_art.custom_minimum_size = Vector2(61, 56)
		chest_row.add_child(chest_art)
		chest_art.show_package("relic", true)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = SIZE_EXPAND_FILL
		chest_row.add_child(copy)
		UI.label(copy, "遗器包", 18, UI.GOLD)
		UI.label(copy, "最多 3 件候选，优先给 2 件常驻，选 1 件", 14, UI.MUTED, true)
		_offer(chest_row, "购买遗器包", "relic", Packs.RELIC_PRICE, true, waiting, int(run.data.lamp_coins)).name = "BuyRelicPack"
	else:
		var status := "本轮遗器包已售罄" if stock.get("relic_pack_sold", false) else "本轮无遗器包"
		UI.label(right, status + " · 新库存有 25% 概率上架", 15, UI.MUTED, true)
	var cost: int = run.shop_refresh_cost(cell)
	var refresh := _button(right, "刷新库存 · %d 灯铢" % cost, "refresh")
	refresh.name = "RefreshShop"
	refresh.disabled = waiting or int(run.data.lamp_coins) < cost
	refresh.tooltip_text = "刷新一整批货架。每次刷新后，下次费用增加 1 灯铢。"

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	add_child(footer)
	_button(footer, "招募伙伴", "recruit").disabled = waiting
	_button(footer, "卖出物品", "sell").disabled = waiting
	if not run.data.has("journey"):
		_button(footer, "查看战利品", "loot").disabled = waiting
	footer.add_spacer(false)
	_button(footer, "离开商店" if run.data.has("journey") else "返回远征", "leave").disabled = waiting
	if not feedback.is_empty():
		UI.label(self, feedback, 15, UI.GOLD, true)

func _offer(parent: Node, title: String, type: String, price: int, available: bool, waiting: bool, wallet: int) -> Button:
	var text := "本轮已售罄" if not available else "%d  %s" % [price, "灯铢不足" if wallet < price else title]
	var button := _button(parent, text, "pack", type)
	button.disabled = not available or waiting or wallet < price
	return button

func _button(parent: Node, title: String, action: String, id: String = "") -> Button:
	return UI.button(parent, title, func(): requested.emit(action, id))

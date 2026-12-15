extends Node
const Run = preload("res://scripts/domain/expedition.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const JourneyView = preload("res://scripts/presentation/journey_view.gd")
const RouteMap = preload("res://scripts/presentation/route_map.gd")
const Traveler = preload("res://scripts/domain/traveler.gd")
const Prep = preload("res://scripts/presentation/departure_prep.gd")
var departure_draft := {}
const Catalog = preload("res://scripts/domain/catalog.gd")
const Chess = preload("res://scripts/domain/chess_battle.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const CardUI = preload("res://scripts/presentation/card_ui.gd")
const CardArt = preload("res://scripts/presentation/card_style.gd")
const CardOpening = preload("res://scripts/presentation/card_opening.gd")
const ChessView = preload("res://scripts/presentation/chess_battle_view.gd")
const DeckEditor = preload("res://scripts/presentation/card_deck_editor.gd")
const Story = preload("res://scripts/domain/narrative.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const CharacterCodex = preload("res://scripts/presentation/character_codex.gd")
var item_operation_serial = 0
const Nodes = preload("res://scripts/domain/map_nodes.gd")
const OpeningStory = preload("res://scripts/domain/opening_story.gd")
const StoryPortrait = preload("res://scripts/presentation/story_portrait.gdshader")
const InventoryPage = preload("res://scripts/presentation/inventory_page.gd")
const RewardItems = preload("res://scripts/presentation/reward_items.gd")
const VictoryCardRewards = preload("res://scripts/presentation/victory_card_rewards.gd")
const ShopView = preload("res://scripts/presentation/shop_view.gd")
const PackShelf = preload("res://scripts/presentation/shop_pack_shelf.gd")
const PackView = preload("res://scripts/presentation/shop_pack_view.gd")
const Packs = preload("res://scripts/domain/shop_packs.gd")
const Lettering = preload("res://scripts/presentation/lettering.gd")
const River = preload("res://scripts/presentation/river_ui.gd")
const Sound = preload("res://scripts/presentation/sound.gd")
const SETTINGS_PATH = "user://settings.cfg"
enum Screen { MENU, EXPEDITION }
const LAMP_COIN_ICON = preload("res://assets/ui/lamp-coin.svg")
const STORY_HISTORY_ICON = preload("res://assets/ui/story-history.svg")
const STORY_MAIN_MENU_ICON = preload("res://assets/ui/story-main-menu.svg")
const STORY_SKIP_ICON = preload("res://assets/ui/story-skip.svg")
const STORY_TERRAIN = {
	"plains": "road", "forest": "woodland", "mountain": "highland", "ruins": "ruins",
	"desert": "drylands", "swamp": "wetlands",
}
var run = Run.new()
var ui: Control
var modal_layer: Control
var combat: RefCounted
var chess_view: Control
var selected_id = "hero"
var chosen_seed = ""
var stage_transition := false
var screen_state = Screen.MENU
var battle_timer = 0.0
var toast_text = ""
var narrative: RefCounted
var character_codex_state: Dictionary = {}
var story_history: Array[Dictionary] = []
var sound: Node
var reduce_chess_movement := false
var gold = River.GOLD
var ink = River.PAPER
var muted = River.MUTED

func _ready() -> void:
	DisplayServer.window_set_title(OpeningStory.TITLE)
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		reduce_chess_movement = bool(settings.get_value("display", "reduce_chess_movement", false))
	sound = Sound.new()
	add_child(sound)
	var canvas = CanvasLayer.new()
	canvas.layer = 2
	add_child(canvas)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme = Theme.new()
	Lettering.install(theme)
	theme.set_color("font_color", "Label", ink)
	River.theme(theme)
	theme.set_color("font_color", "TooltipLabel", ink)
	theme.set_stylebox("background", "ProgressBar", _bar_style(Color("181f2a")))
	theme.set_stylebox("fill", "ProgressBar", _bar_style(Color("92aa7a")))
	ui.theme = theme
	canvas.add_child(ui)
	modal_layer = Control.new()
	modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_layer.theme = theme
	canvas.add_child(modal_layer)
	run.new_run(20261104, "wayfarer", true)
	narrative = Story.new(run)
	get_viewport().size_changed.connect(func():
		if screen_state != Screen.EXPEDITION:
			_refresh())
	_refresh()
	if "--smoke" in OS.get_cmdline_user_args():
		run.save_path = "user://smoke-run.json"
		_start_new()
		get_tree().create_timer(4.0).timeout.connect(_smoke_capture)

func _style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0 else 0)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style

func _text(parent: Node, text: String, size: int = 17, color: Color = Color("e9e5dc")) -> Label:
	var label = Label.new()
	label.text = text
	if size >= 25:
		label.theme_type_variation = &"BrushHeading"
	label.add_theme_font_size_override("font_size", size + 2 if size < 25 else size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, callback: Callable, disabled: bool = false) -> Button:
	var button = Button.new()
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = 38
	button.disabled = disabled
	button.pressed.connect(func(): sound.play("click"); callback.call())
	parent.add_child(button)
	return button

func _shortcut_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if stage_transition:
		get_viewport().set_input_as_handled()
		return
	if modal_layer.has_node("RouteMap"):
		get_viewport().set_input_as_handled()
		modal_layer.get_node("RouteMap").back()
		return
	if modal_layer.has_node("DeparturePrep"):
		get_viewport().set_input_as_handled()
		_close_modal()
		return
	if modal_layer.has_node("StarterEdit"):
		get_viewport().set_input_as_handled()
		_prepare(departure_draft)
		return
	var codex = modal_layer.get_node_or_null("CharacterCodex")
	if codex != null:
		get_viewport().set_input_as_handled()
		if not codex.close_zoom():
			_close_character_codex()
		return
	var layer = modal_layer.get_node_or_null("StoryHistory")
	if layer == null:
		layer = modal_layer.get_node_or_null("StoryScreen")
	if layer == null:
		return
	var close = layer.find_child("StoryCancel", true, false) as Button
	if close != null:
		get_viewport().set_input_as_handled()
		close.pressed.emit()

func _enemy_hp_bar(parent: Node, hp: float, maximum: float) -> void:
	var bar = ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.value = hp / maxf(1.0, maximum) * 100
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.add_theme_stylebox_override("fill", _bar_style(Color("bd8b6e")))
	parent.add_child(bar)

func _bar_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	return style

func _panel(parent: Node, rectangle: Rect2, background: Color = Color("1b2433f2")) -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.position = rectangle.position
	panel.size = rectangle.size
	panel.add_theme_stylebox_override("panel", River.sheet(12,background,16))
	parent.add_child(panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return box

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _scroll_content(parent: Node) -> VBoxContainer:
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	scroll.add_child(content)
	return content

func _refresh() -> void:
	_clear(ui)
	var screen = get_viewport().get_visible_rect().size
	if screen_state == Screen.MENU:
		_menu(screen)
		return
	if combat != null:
		_show_chess_view()
		return
	if run.data.has("journey"):
		var journey := JourneyView.new()
		ui.add_child(journey)
		journey.setup(self)
		return
	_header(screen)
	if run.data.status in ["won", "failed"]:
		_summary(screen)

func _menu(screen: Vector2) -> void:
	var cover = _opening_image(load("res://assets/atlas/cover.png"))
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preload("res://scripts/presentation/harbor_rain.gd").install(cover,reduce_chess_movement,modal_layer)
	var box = VBoxContainer.new()
	box.position = Vector2(screen.x * 0.066, screen.y * 0.205)
	box.size.x = minf(464, screen.x * 0.33)
	box.add_theme_constant_override("separation", 14)
	ui.add_child(box)
	var caption := _text(box, "砂 港 邮 政     ·     第 二 十 七 夜", 16, gold)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Lettering.title(box,OpeningStory.TITLE)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	box.add_child(gap)
	var resume := FileAccess.file_exists(run.save_path)
	if resume:
		var go := _button(box, "继续上次远征", _continue_run)
		go.custom_minimum_size.y = 65
		Lettering.stroke(go,Lettering.Paint.GOLD,28)
	var start := _button(box, "开始新远征" if resume else "开始新远征  →", _prepare)
	start.custom_minimum_size.y = 54 if resume else 65
	Lettering.stroke(start, Lettering.Paint.INK if resume else Lettering.Paint.GOLD, 24 if resume else 28)
	var tools := HBoxContainer.new()
	box.add_child(tools)
	tools.add_theme_constant_override("separation",12)
	for item in [_button(tools, "旅途种子", _seed_dialog), _button(tools, "设置与操作指南", _settings_dialog)]:
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.custom_minimum_size.y = 50
		River.action(item,false,19)

func _opening_image(texture: Texture2D) -> TextureRect:
	var illustration = TextureRect.new()
	illustration.texture = texture
	illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(illustration)
	return illustration

func _show_opening(state: Screen) -> void:
	character_codex_state = {}
	screen_state = state
	_refresh()

func _seed_dialog() -> void:
	var box = _modal("旅途种子", 500, 250)
	var field = LineEdit.new()
	field.text = chosen_seed
	field.placeholder_text = "留空时，每次出发随机生成"
	box.add_child(field)
	_button(box, "确定", func():
		chosen_seed = field.text.strip_edges()
		_close_modal())

func _prepare(initial: Dictionary = {}) -> void:
	_close_modal()
	ui.hide()
	departure_draft = initial.duplicate(true)
	var sheet := Prep.new()
	modal_layer.add_child(sheet)
	var sample := _starter_sample(departure_draft)
	sheet.setup(departure_draft, reduce_chess_movement, sample, sound)
	sheet.cancelled.connect(_close_modal)
	sheet.edit_cards.connect(_starter_editor)
	sheet.signed.connect(_depart)
	sheet.preview_map.connect(func(draft):
		departure_draft = draft
		_route_map(true))

func _starter_sample(draft: Dictionary) -> RefCounted:
	var sample := Run.new()
	sample.new_run(_seed_value(),"wayfarer",true)
	Traveler.apply_to(sample,draft)
	return sample

func _starter_editor(draft: Dictionary) -> void:
	departure_draft = draft
	var sample := _starter_sample(draft)
	var editor := _new_deck_editor()
	editor.get_parent().get_parent().name = "StarterEdit"
	editor.setup(sample.data.actors,sample.card_deck(),false,"",sample,"返回整装",reduce_chess_movement)
	editor.completed.connect(func(deck: Array):
		if not Cards.valid_deck(deck,sample.data.actors,true,sample.data):
			editor.show_error("出发前至少带上 %d 张可用的牌。" % Cards.MIN_DECK_SIZE)
			return
		draft.deck = deck
		_prepare(draft))
	editor.cancelled.connect(_prepare.bind(draft))

func _route_map(selecting_map: bool = false) -> void:
	_close_modal()
	ui.hide()
	var atlas := RouteMap.new()
	modal_layer.add_child(atlas)
	atlas.setup(self, selecting_map)

func _depart(draft: Dictionary) -> void:
	if not modal_layer.has_node("DeparturePrep") and not modal_layer.has_node("RouteMap"):
		return
	_start_new(true, draft)

func _seed_value() -> int:
	if chosen_seed.is_empty():
		return 20261104
	return int(chosen_seed) if chosen_seed.is_valid_int() else hash(chosen_seed)

func _start_new(use_journey: bool = true, draft: Dictionary = {}) -> void:
	var previous: Dictionary = run.data
	var previous_rng: int = run.rng.state
	var previous_relic: String = run.prepared_relic
	var value := randi() if not draft.is_empty() and chosen_seed.is_empty() else _seed_value()
	run.new_run(value, "wayfarer", use_journey)
	Traveler.apply_to(run, draft)
	var saved: Dictionary = run.save_game()
	if not saved.ok:
		run.data = previous
		run.rng.state = previous_rng
		run.prepared_relic = previous_relic
		_notice(saved.message, _prepare.bind(draft))
		return
	character_codex_state = {}
	_close_modal()
	story_history.clear()
	departure_draft = {}
	combat = null
	selected_id = "hero"
	screen_state = Screen.EXPEDITION
	toast_text = ""
	_refresh()

func _starter_receipt_cards() -> Array:
	var original: Variant = run.data.get("pending_story_rewards", {}).get("initial_cards")
	if Cards.valid_deck(original, run.data.actors, true, run.data):
		return original
	return run.starter_card_deck()

func _open_starter_pack() -> void:
	var ids := _starter_receipt_cards()
	if ids.is_empty():
		return
	var opening := CardOpening.new()
	modal_layer.add_child(opening)
	opening.setup(ids,run.data,false,reduce_chess_movement,sound)

func _continue_run(use_journey: bool = true) -> void:
	var result = run.load_game()
	if result.ok and use_journey and not run.data.has("pending_pack"):
		result = run.migrate_to_journey()
	if not result.ok:
		_notice(result.message)
		return
	character_codex_state = {}
	story_history.clear()
	combat = null
	toast_text = ""
	selected_id = "hero"
	screen_state = Screen.EXPEDITION
	_close_modal()
	_refresh()
	if run.data.has("journey"):
		if run.data.has("pending_pack"):
			_shop_dialog()
		elif run.data.has("pending_story_rewards"):
			_show_pending_story_rewards()
		elif run.data.has("pending_victory"):
			_victory_dialog()
		return
	if not run.data.pending_battle.is_empty():
		_show_encounter_intro()
	elif run.data.has("pending_story_rewards"):
		_show_pending_story_rewards()
	elif run.data.has("pending_victory"):
		_shop_dialog()

func _choose_journey(step: int, index: int) -> void:
	var result := Journey.choose(run, step, index)
	if not result.ok:
		_notice(result.message)
		return
	var screen := ui.get_node_or_null("JourneyScreen") as JourneyView
	if screen != null and run.data.status == "exploring":
		screen.show_passage(self)
	else:
		_refresh()

func _advance_journey(step: int, destination: String = "") -> void:
	var result := Journey.advance(run, step, destination)
	if not result.ok:
		_notice(result.message)
		return
	_close_modal()
	_refresh()

func _journey_history() -> void:
	var box := _modal("旅途记录", 740, 610)
	var list := _scroll_content(box)
	var journey: Dictionary = run.data.journey
	_text(list, "当前章节 · " + Journey.district(int(journey.step), journey).name, 21, gold)
	for clue in Journey.evidence(run.data):
		_text(list, clue[0], 20, gold)
		_text(list, clue[1], 17)
	if journey.history.is_empty():
		_text(list, "旅途刚刚开始。", 18, muted)
	for index in journey.history.size():
		var entry: Dictionary = journey.history[index]
		var passage: Array = Journey.ENCOUNTERS[journey.route[index]]
		var station: Array = Journey.STATIONS.get(journey.route[index], [])
		var place: String = station[0] + " · " if not station.is_empty() else ""
		_text(list, "第 %d 段 · %s%s" % [index + 1, place, passage[0]], 20, gold)
		_text(list, "%s · %s" % [passage[3][int(entry.choice)], Journey.LABELS[entry.kind]], 18)
		if entry.settled:
			_text(list, entry.text, 17)
			_text(list, JourneyView.settlement(entry), 16, muted)
		else:
			_text(list, "等待结算", 16, muted)
		list.add_child(HSeparator.new())
	_button(box, "返回旅途", _close_modal)

func _header(screen: Vector2) -> void:
	var box = _panel(ui, Rect2(20, 17, screen.x - 40, 88))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	var title = VBoxContainer.new()
	title.custom_minimum_size.x = 190
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_theme_constant_override("separation", 0)
	row.add_child(title)
	_text(title, OpeningStory.TITLE, 29, gold)
	var wallet = HBoxContainer.new()
	wallet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	wallet.add_theme_constant_override("separation", 6)
	wallet.tooltip_text = "远征队灯铢"
	title.add_child(wallet)
	var coin = TextureRect.new()
	coin.texture = LAMP_COIN_ICON
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.custom_minimum_size = Vector2(22, 22)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.add_child(coin)
	var balance = _text(wallet, str(int(run.data.lamp_coins)), 16, gold)
	balance.name = "LampCoinBalance"
	balance.autowrap_mode = TextServer.AUTOWRAP_OFF
	balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if run.data.status == "exploring":
		_button(row, "角色", _show_character_codex)
		_button(row, "卡组", _deck_dialog if run.data.pending_battle.is_empty() else _show_encounter_intro)
		_button(row, "背包", _inventory_dialog.bind(selected_id))
	_button(row, "设置", _settings_dialog)
	_button(row, "主菜单", _to_menu)

func _node_option(id: String, label: String, spoken: bool = false) -> Dictionary:
	return {"id": id, "text": label, "spoken": spoken}

func _show_pending_story_rewards() -> void:
	var receipt: Dictionary = run.data.pending_story_rewards
	# Earlier opening receipts used the village name and listed its supplies.
	var starter_deck: bool = receipt.get("kind") == "starter_deck" or receipt.source == run.location_name(run.data.start)
	var box = _modal("", 970 if starter_deck else 780, 680 if starter_deck else 590)
	box.get_parent().name = "StoryRewards"
	if starter_deck:
		CardArt.panel(box.get_parent(),18)
	_text(box, "获得初始卡组" if starter_deck else "获得物品", 29, gold).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(box, "来自「%s」" % receipt.source, 16, muted).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(HSeparator.new())
	var rewards := RewardItems.new()
	box.add_child(rewards)
	rewards.setup(_starter_deck_entries() if starter_deck else _reward_entries(receipt.items),
		"卡牌详情" if starter_deck else "物品详情", starter_deck, reduce_chess_movement)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(footer)
	if starter_deck:
		var replay := _button(footer,"重看卡包",_open_starter_pack)
		replay.custom_minimum_size = Vector2(144,44)
		CardArt.button(replay)
		var edit := _button(footer, "查看卡组", _deck_dialog.bind(false, _show_pending_story_rewards))
		edit.custom_minimum_size = Vector2(144, 44)
		CardArt.button(edit)
	var save_error := _text(box, "", 15, gold)
	save_error.hide()
	var return_to_shop: bool = run.data.has("pending_victory") or Journey.shop_active(run.data)
	var back := "返回商店  →" if return_to_shop else "踏上旅途  →"
	var confirm := _button(footer, back, func():
		var introductions: Array = run.data.relic_intros
		_remove_reward_intros(receipt.items)
		run.data.erase("pending_story_rewards")
		var saved = run.save_game()
		if not saved.ok:
			run.data.pending_story_rewards = receipt
			run.data.relic_intros = introductions
			save_error.text = saved.message
			save_error.show()
			return
		_close_modal()
		_refresh()
		if return_to_shop:
			_shop_dialog())
	confirm.custom_minimum_size = Vector2(144, 44)
	confirm.add_theme_stylebox_override("normal", _style(Color("dbc18a"), gold, 6))
	confirm.add_theme_stylebox_override("hover", _style(Color("f0d69d"), gold, 6))
	confirm.add_theme_color_override("font_color", Color("1d232d"))
	confirm.add_theme_color_override("font_hover_color", Color("1d232d"))
	confirm.add_theme_color_override("font_focus_color", Color("1d232d"))
	if starter_deck:
		CardArt.primary(confirm)
	confirm.grab_focus()

func _starter_deck_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var counts := {}
	for id in _starter_receipt_cards():
		counts[id] = counts.get(id, 0) + 1
	for id in counts:
		var card := Cards.owned_definition(id, run.data)
		entries.append(card.merged({"title": card.name, "category": Cards.KINDS[card.kind] + "牌",
			"count": counts[id], "effect": card.trait, "story": card.get("story", "")}, true))
	return entries

func _remove_reward_intros(items: Array) -> void:
	var relic_ids := items.filter(func(item): return item.kind == "relic").map(func(item): return item.id)
	run.data.relic_intros = run.data.relic_intros.filter(func(intro): return intro.id not in relic_ids)

func _reward_entries(items: Array) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var stat_names := {"attack": "攻击", "defense": "防御", "speed": "速度"}
	for item in items:
		var id: String = item.id
		var entry := {"id": id, "kind": item.kind, "icon": id, "count": int(item.count), "story": ""}
		match item.kind:
			"item":
				var definition: Dictionary = Catalog.ITEMS[id]
				entry.merge({"title": definition.name, "category": "消耗品", "effect": definition.description})
				entry.story = definition.get("story", "")
			"relic":
				var definition: Dictionary = Relics.DATA[id]
				entry.merge({"title": definition.name, "category": item.get("status", "遗器"), "effect": Relics.current_effect(id)})
				entry.story = definition.story
			"gear":
				var gear: Dictionary = run.data.gear_instances[id]
				var card := Gear.card(gear)
				entry.merge({"title": card.name, "category": "装备牌", "card": card, "effect": card.trait})
				entry.icon = card.icon
				entry.story = card.story
			"companion":
				var card := Cards.definition(id)
				entry.merge({"title": card.name, "category": "招募伙伴", "portrait": card.portrait, "card": card,
					"effect": "%s\n%s" % [Cards.stats(card), card.trait]})
			"coins":
				entry.merge({"title": "灯铢", "category": "货币", "effect": "可用于招募伙伴和商店交易。"})
		entries.append(entry)
	return entries

func _shop_dialog(feedback: String = "", resume: Dictionary = {}) -> void:
	var trader_id: String = selected_id
	var shelf_mode: bool = not resume.has("buying") and resume.get("category") != "companion"
	var box := _modal("", 1070, 568 if shelf_mode else 680)
	if shelf_mode:
		var shelf := PackShelf.new()
		box.add_child(shelf)
		shelf.setup(run, trader_id, feedback)
		shelf.requested.connect(_shop_shelf_action.bind(trader_id))
		return
	var panel := box.get_parent() as Control
	var shop := ShopView.new()
	box.add_child(shop)
	shop.setup(run, trader_id, {true: _shop_offers(trader_id, true), false: _shop_offers(trader_id, false)},
		panel.size.x, feedback, resume)
	var buy_or_sell := _item_command(func():
		var item := shop.selected
		if item.kind == "gear":
			return run.gear_trade(trader_id, item.id, shop.buying, shop.voucher)
		if item.kind == "companion":
			return run.recruit_companion(item.id)
		return run.trade(trader_id, item.id, shop.buying, shop.voucher, shop.quantity))
	shop.trade_requested.connect(func():
		if shop.is_inside_tree() and not shop.confirm.disabled:
			_shop_action(buy_or_sell, shop.selection()))
	shop.return_requested.connect(_shop_dialog)
	shop.leave_requested.connect(_leave_battle_shop)
	shop.loot_requested.connect(_victory_dialog)

func _shop_shelf_action(action: String, id: String, trader: String) -> void:
	match action:
		"pack":
			sound.play("click")
			var result: Dictionary = run.buy_pack(trader, id)
			if result.ok:
				_pack_dialog()
			else:
				_shop_dialog(result.message)
		"resume":
			_pack_dialog()
		"relic":
			_shop_action(_item_command(run.trade.bind(trader, id, true)), {})
		"refresh":
			_shop_action(_item_command(run.refresh_shop.bind(trader)), {})
		"recruit":
			_shop_dialog("", {"buying": true, "category": "companion"})
		"sell":
			_shop_dialog("", {"buying": false, "category": "all"})
		"loot":
			_victory_dialog()
		"leave":
			if run.data.has("journey"):
				_leave_journey_shop()
			else:
				_leave_battle_shop()

func _pack_dialog() -> void:
	if not run.data.has("pending_pack"):
		return
	var box := _modal("", 1150, 705)
	ui.hide()
	var pack := PackView.new()
	box.add_child(pack)
	pack.setup(run, sound, reduce_chess_movement)
	pack.returned.connect(_shop_dialog)

func _leave_journey_shop() -> void:
	var result := Journey.close_shop(run)
	if not result.ok:
		_shop_dialog(result.message)
		return
	_close_modal()
	_refresh()

func _shop_action(action: Callable, resume: Dictionary) -> void:
	sound.play("click")
	var result: Dictionary = action.call()
	_run_action(result)
	if result.ok and run.data.has("pending_story_rewards"):
		_show_pending_story_rewards()
		return
	var message: String = result.get("message", toast_text)
	_shop_dialog(message, resume)

func _shop_offers(trader_id: String, buying: bool) -> Array[Dictionary]:
	var trader: Dictionary = run.actor(trader_id)
	var items: Array[Dictionary] = []
	if buying:
		for id in run.recruit_shop_offers(trader.position):
			items.append({"kind": "companion", "id": id, "count": 1})
	else:
		for id in trader.inventory:
			if Nodes.PRICES.has(id) and not Gear.DATA.has(id) and int(trader.inventory[id]) > 0:
				items.append({"kind": "item", "id": id, "count": int(trader.inventory[id])})
		for uid in run.gear_owned("actor", trader_id):
			if not run.data.gear_instances[uid].get("pack_bound", false):
				items.append({"kind": "gear", "id": uid, "count": 1})
		for id in run.data.relic_inventory:
			items.append({"kind": "relic", "id": id, "count": int(run.data.relic_inventory[id])})
	var entries := _reward_entries(items)
	for entry in entries:
		var id: String = entry.id
		match entry.kind:
			"item":
				entry.base = Nodes.PRICES[id]
				entry.category = "补给"
				entry.owned = int(trader.inventory.get(id, 0))
			"gear":
				var instance: Dictionary = run.data.gear_instances[id]
				entry.base = Gear.price(instance)
				entry.owned = 1
				entry.title = Gear.display_name(instance.definition_id)
				entry.grade = Gear.QUALITY_NAMES[Gear.QUALITIES.find(instance.quality)]
			"companion":
				entry.base = run.recruit_shop_price(trader.position)
				entry.owned = 0
			"relic":
				entry.base = Packs.relic_price(id)
				entry.owned = int(run.data.relic_inventory.get(id, 0))
				if not buying and run.has_relic(id):
					entry.grade = "生效中"
	return entries

func _item_command(action: Callable) -> Callable:
	item_operation_serial += 1
	var id = "%d:%d" % [Time.get_ticks_usec(), item_operation_serial]
	return run.commit_item_operation.bind(id, int(run.data.item_revision), action)

func _run_action(result: Dictionary) -> void:
	toast_text = "已完成。" if result.ok else str(result.get("message", "无法执行。"))
	if result.ok and run.data.status != "battle":
		var saved = run.save_game()
		if not saved.ok:
			toast_text = "这次操作已完成，游戏没能保存。 " + str(saved.message)
	_refresh()
	if not result.ok and combat == null and run.data.status == "exploring" and modal_layer.get_child_count() == 0:
		_notice(toast_text)

func _modal(title: String, width: float = 650, height: float = 520) -> VBoxContainer:
	_clear(modal_layer)
	ui.show()
	var backdrop = ColorRect.new()
	backdrop.color = Color(0.035, 0.045, 0.07, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(backdrop)
	var screen = get_viewport().get_visible_rect().size
	var size = Vector2(minf(width, screen.x - 70), minf(height, screen.y - 70))
	var box = _panel(modal_layer, Rect2((screen - size) * 0.5, size), Color("1f2937"))
	if not title.is_empty():
		_text(box, title, 27, gold)
	return box

func _close_modal() -> void:
	_clear(modal_layer)
	ui.show()

func _notice(message: String, dismiss: Callable = Callable()) -> void:
	var box = _modal("旅途提示", 620, 270)
	_text(box, message, 18)
	_button(box, "知道了", dismiss if dismiss.is_valid() else _close_modal)

func _confirm(title: String, message: String, action: Callable) -> void:
	var box = _modal(title, 700, 480)
	_text(box, message, 17)
	_button(box, "确认", func(): _close_modal(); action.call())
	_button(box, "取消，继续远征", _close_modal)

func _show_character_codex() -> void:
	if character_codex_state.is_empty():
		character_codex_state = {"actor": selected_id, "tab": 0, "filter": 0, "pose": "", "grid": false}
	_clear(modal_layer)
	ui.show()
	var shade = ColorRect.new()
	shade.color = Color(0.035, 0.045, 0.07, 0.18)
	modal_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var codex = CharacterCodex.new()
	codex.name = "CharacterCodex"
	modal_layer.add_child(codex)
	codex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	codex.offset_left = 20
	codex.offset_top = 120
	codex.offset_right = -20
	codex.offset_bottom = -20
	codex.setup(self, character_codex_state)
	_refresh()

func _close_character_codex() -> void:
	character_codex_state = {}
	_close_modal()
	_refresh()

func _inventory_dialog(id: String, current_tab: int = 0, selected_item: String = "") -> void:
	var box = _modal("", 900, 550)
	var panel: PanelContainer = box.get_parent()
	var frame := _style(Color("232832"), Color("525b6b"), 10)
	frame.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", frame)
	var header := HBoxContainer.new()
	box.add_child(header)
	_text(header, run.actor(id).name + " · 背包", 27, gold).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if character_codex_state.is_empty():
		_button(header, "关闭", _close_modal).flat = true
	else:
		_button(header, "返回角色图鉴", _show_character_codex).flat = true
	box.add_child(HSeparator.new())

	var tabs := TabContainer.new()
	tabs.name = "InventoryTabs"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tab_body := _style(Color.TRANSPARENT, Color.TRANSPARENT, 0)
	tab_body.set_content_margin_all(0)
	tab_body.content_margin_top = 16
	tabs.add_theme_stylebox_override("panel", tab_body)
	var tab_style := _style(Color.TRANSPARENT, Color.TRANSPARENT, 0)
	tabs.add_theme_stylebox_override("tab_unselected", tab_style)
	tabs.add_theme_stylebox_override("tab_hovered", tab_style)
	var active_tab := _style(Color.TRANSPARENT, gold, 0)
	active_tab.set_border_width_all(0)
	active_tab.border_width_bottom = 2
	tabs.add_theme_stylebox_override("tab_selected", active_tab)
	tabs.add_theme_color_override("font_selected_color", gold)
	tabs.add_theme_color_override("font_unselected_color", ink)
	box.add_child(tabs)
	var width := panel.size.x - frame.content_margin_left - frame.content_margin_right
	for title in ["消耗品", "装备", "遗器"]:
		var page := InventoryPage.new()
		page.name = title
		tabs.add_child(page)
		page.setup(width, gold)
	tabs.current_tab = current_tab
	_inventory_consumables(tabs.get_child(0), id, selected_item if current_tab == 0 else "")
	_inventory_gear(tabs.get_child(1), id, selected_item if current_tab == 1 else "")
	_inventory_relics(tabs.get_child(2), id, selected_item if current_tab == 2 else "")

func _inventory_heading(content: VBoxContainer, title: String, icon_key: String) -> void:
	var texture := InventoryPage.icon(icon_key)
	if texture != null:
		var icon := InventoryPage.item_image(texture)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		icon.custom_minimum_size = Vector2(110, 110)
		content.add_child(icon)
	_text(content, title, 24, gold)

func _inventory_consumables(page: InventoryPage, id: String, selection: String) -> void:
	var a = run.actor(id)
	var entries: Array[Dictionary] = []
	for item in a.inventory:
		if a.inventory[item] > 0:
			entries.append({"id": item, "title": Catalog.item_name(item), "icon": item, "count": a.inventory[item]})
	page.item_selected.connect(func(item: String):
		var content := page.details
		if item.is_empty():
			_text(content, "暂无物品。" if entries.is_empty() else "选择一个物品查看详情。", 16, muted)
			return
		var definition: Dictionary = Catalog.ITEMS.get(item, {})
		_inventory_heading(content, Catalog.item_name(item), item)
		var purpose := str(definition.get("description", "暂无用途说明。"))
		_text(content, purpose, 16)
		if definition.has("story"):
			_text(content, definition.story, 15, muted)
		if run.same_cell(a.position).size() > 1:
			_button(content, "交接", _transfer_dialog.bind(id, item)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN)
	page.set_items(entries, selection)

func _inventory_gear(page: InventoryPage, id: String, selection: String) -> void:
	var filter := OptionButton.new()
	for label in ["所有槽位", "武器", "护甲", "饰品"]:
		filter.add_item(label)
	filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.filters.add_child(filter)
	var set_filter := OptionButton.new()
	set_filter.add_item("所有套装")
	for set_id in Gear.SETS:
		set_filter.add_item(Gear.SETS[set_id].name)
	set_filter.fit_to_longest_item = false
	set_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.filters.add_child(set_filter)
	page.filters.show()
	var instances: Array = run.gear_owned("actor", id)
	instances.sort_custom(func(a, b):
		var left: int = Gear.QUALITIES.find(run.data.gear_instances[a].quality)
		var right: int = Gear.QUALITIES.find(run.data.gear_instances[b].quality)
		return int(a) < int(b) if left == right else left > right)
	var entries: Array[Dictionary] = []
	page.item_selected.connect(func(uid: String):
		if uid.is_empty():
			_text(page.details, "暂无符合条件的装备。" if entries.is_empty() else "选择一件装备查看详情。", 16, muted)
			return
		_gear_detail(page.details, id, uid))
	var refresh_grid := func(selected: String):
		entries.clear()
		for uid in instances:
			var item = run.data.gear_instances[uid]
			var definition = Gear.DATA[item.definition_id]
			if filter.selected > 0 and definition.slot != Gear.SLOTS[filter.selected - 1]:
				continue
			if set_filter.selected > 0 and definition.set_id != Gear.SETS.keys()[set_filter.selected - 1]:
				continue
			var in_deck: bool = "gear:" + str(uid) in run.card_deck()
			entries.append({"id": uid, "title": Gear.label(item), "icon": item.definition_id,
				"caption": definition.name, "badge": "已编入卡组" if in_deck else ""})
		page.set_items(entries, selected)
	filter.item_selected.connect(func(_index: int): refresh_grid.call(page.selected_id))
	set_filter.item_selected.connect(func(_index: int): refresh_grid.call(page.selected_id))
	refresh_grid.call(selection)

func _gear_detail(content: VBoxContainer, id: String, uid: String) -> void:
	var item = run.data.gear_instances[uid]
	var definition = Gear.DATA[item.definition_id]
	var a = run.actor(id)
	_inventory_heading(content, Gear.label(item), item.definition_id)
	var card := Gear.card(item)
	_text(content, CardUI.Marks.summary(card), 16, CardArt.JADE)
	_text(content, card.trait, 17, gold)
	_text(content, "在卡组编辑中编入，战斗时打出。每枚棋子每个装备槽只能装备一件。", 15, muted)
	_button(content, "阅读装备故事", func():
		_show_story(definition.name, "器物故事", definition.story, _story_scene_at(a.position),
			[], [], func(_option: String): _inventory_dialog(id, 1, uid), {}))


func _inventory_relics(page: InventoryPage, id: String, selection: String) -> void:
	var entries: Array[Dictionary] = []
	for type in ["P", "C"]:
		for relic in Relics.DATA:
			var entry = Relics.DATA[relic]
			if entry.type != type or not run.data.relic_seen.has(relic):
				continue
			var count: int = int(run.data.relic_inventory.get(relic, 0))
			var badge := "生效中" if run.has_relic(relic) else ("已发现" if count == 0 else "")
			entries.append({"id": relic, "title": entry.name, "icon": relic,
				"caption": entry.name, "count": count, "badge": badge})
	page.item_selected.connect(func(relic: String):
		if relic.is_empty():
			_text(page.details, "本次远征尚未获得遗器。" if entries.is_empty() else "选择一件遗器查看详情。", 16, muted)
			return
		_relic_detail(page.details, id, relic))
	page.set_items(entries, selection)

func _relic_detail(content: VBoxContainer, id: String, relic: String) -> void:
	var entry = Relics.DATA[relic]
	var a = run.actor(id)
	_inventory_heading(content, entry.name, relic)
	var kind := "持续" if entry.type == "P" else "消耗"
	_text(content, kind + (" · 持有即生效" if run.has_relic(relic) else ""), 15, muted)
	_text(content, Relics.current_effect(relic), 17)
	_button(content, "阅读遗器故事", func():
		_show_story(entry.name, "器物故事", entry.story, _story_scene_at(a.position),
			[], [], func(_option: String): _inventory_dialog(id, 2, relic), {}))
	if entry.type == "C" and Relics.is_active(relic) and int(run.data.relic_inventory.get(relic, 0)) > 0:
		_text(content, "在开战前的卡组页面携带。每场最多携带一件。", 16, muted)

func _transfer_dialog(owner: String, item: String) -> void:
	var box = _modal("同地交接 · " + Catalog.item_name(item), 650, 540)
	_text(box, "每次交接一件。已装备的物品需先卸下。", 17, muted)
	var content = _scroll_content(box)
	for other in run.same_cell(run.actor(owner).position):
		if other != owner:
			_button(content, "交给" + run.actor(other).name, func():
				var result = run.transfer(owner, other, item, 1)
				if result.ok:
					_run_action(result)
					_inventory_dialog(owner, 0, item)
				else:
					_text(content, result.message, 16, gold))
	_button(box, "返回背包", _inventory_dialog.bind(owner, 0, item))

func _open_current_encounter(show_intro: bool = true) -> void:
	var cell: String = run.actor(selected_id).position
	if run.data.pending_battle.is_empty():
		run.data.pending_battle = {"position": cell, "ambush": false, "origin": cell, "npc": ""}
		run.save_game()
	if show_intro:
		_show_encounter_intro()
	else:
		_deck_dialog(true)

func _show_encounter_intro() -> void:
	_deck_dialog(true)

func _new_deck_editor() -> DeckEditor:
	var limit := Vector2(1320, 820)
	var box := _modal("", limit.x, limit.y)
	var frame := box.get_parent() as Control
	CardArt.panel(frame,14)
	var fit_frame := func():
		frame.size = limit.min(modal_layer.size - Vector2(70, 70))
		frame.position = (modal_layer.size - frame.size) * 0.5
	modal_layer.resized.connect(fit_frame)
	frame.tree_exiting.connect(func(): modal_layer.resized.disconnect(fit_frame), CONNECT_ONE_SHOT)
	var editor := DeckEditor.new()
	box.add_child(editor)
	editor.audio_player = sound
	return editor

func _deck_dialog(encounter: bool = false, back_to_rewards: Callable = Callable()) -> void:
	var pending: Dictionary = run.data.pending_battle
	if encounter and pending.is_empty():
		return
	var editor := _new_deck_editor()
	var opponent := ""
	if encounter:
		var enemies := Journey.battle_enemies(run.data, pending)
		if not pending.npc.is_empty():
			opponent = run.actor(pending.npc).name
		elif not enemies.is_empty():
			opponent = Catalog.ENEMIES["war_god" if "war_god" in enemies else enemies[0]].name
			if Chess.is_elite_encounter(run, pending.position, pending):
				opponent += " · 精英险地"
		var exploration: int = run.exploration_percent()
		var tier := Chess.difficulty_tier(exploration, Chess.is_elite_encounter(run, pending.position, pending), "war_god" in enemies)
		if run.data.has("journey"):
			opponent += " · %s" % Chess.difficulty_name(tier)
		else:
			opponent += " · %s（探索度 %d%%）" % [Chess.difficulty_name(tier), exploration]
		if pending.ambush:
			opponent += " · 伏击先手"
	var back := "返回奖励" if back_to_rewards.is_valid() else "返回旅途" if run.data.has("journey") else ""
	editor.setup(run.data.actors, run.card_deck(), encounter, opponent, run, back, reduce_chess_movement)
	editor.completed.connect(func(deck: Array):
		if stage_transition:
			return
		var saved: Dictionary = run.save_card_deck(deck)
		if not saved.ok:
			editor.show_error(saved.message)
			return
		if encounter:
			var model := Chess.new()
			var started := model.begin(run, pending, deck)
			if not started.ok:
				editor.show_error(started.message)
				return
			if reduce_chess_movement:
				_take_field(model)
			else:
				var door := preload("res://scripts/presentation/stage_shutter.gd").new()
				modal_layer.get_parent().add_child(door)
				door.play(self,_take_field.bind(model),opponent.get_slice(" · ",0).left(7),true)
		elif back_to_rewards.is_valid():
			back_to_rewards.call()
		else:
			_close_modal()
			_refresh())
	editor.cancelled.connect(back_to_rewards if back_to_rewards.is_valid() else _close_modal)

func _take_field(model: RefCounted) -> void:
	_close_modal()
	combat = model
	battle_timer = 0.65
	toast_text = ""
	_refresh()

func _show_chess_view() -> void:
	chess_view = ChessView.new()
	ui.add_child(chess_view)
	chess_view.card_dealt.connect(sound.play)
	var scene := _story_scene_at(combat.position) if run.data.has("journey") else ("winch" if combat.final_battle else _story_scene_at(combat.position))
	chess_view.setup(combat, _story_texture(scene), reduce_chess_movement)
	chess_view.acted.connect(func():
		sound.play("click")
		battle_timer = 0.20 if chess_view.is_action_playing() else 0.55)
	chess_view.attack_impact.connect(sound.play)
	chess_view.retreat_requested.connect(func():
		var message := "旅人会负伤脱身，队伍将绕道继续前进。" if run.data.has("journey") else "队伍返回出发地，旅人会受伤。"
		_confirm("撤退？", message, func():
			if combat != null and combat.retreat():
				_finish_battle()))
	chess_view.menu_requested.connect(_to_menu)

func _finish_battle() -> void:
	if combat == null or combat.outcome == "":
		return
	var victory = combat.outcome == "victory"
	combat = null
	if victory:
		sound.play("victory")
		selected_id = "hero"
		_refresh()
		if run.data.has("journey"):
			_victory_dialog()
		else:
			_shop_dialog()
		return
	_close_modal()
	_refresh()
	if run.data.status == "failed":
		_ending_story()
	elif not run.data.has("journey"):
		_show_relic_intro()

func _victory_items(result: Dictionary) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if not result.relic.is_empty():
		items.append({"kind": "relic", "id": result.relic, "count": 1,
			"status": "再次获得遗器" if result.get("relic_duplicate", false) else "发现遗器"})
	if result.get("coins", 0) > 0:
		items.append({"kind": "coins", "id": "lamp_coin", "count": result.coins})
	return items

func _leave_battle_shop() -> void:
	if not run.data.has("pending_victory"):
		return
	if run.data.has("pending_pack"):
		_shop_dialog("请先完成已购卡包或遗器包。")
		return
	if run.victory_card_pending():
		_victory_dialog()
		return
	var previous: Dictionary = run.data.duplicate(true)
	var on_journey: bool = run.data.has("journey")
	_remove_reward_intros(_victory_items(run.data.pending_victory))
	run.close_battle_shop()
	run.data.erase("pending_victory")
	var saved: Dictionary = run.save_game()
	if not saved.ok:
		run.data = previous
		if on_journey:
			_notice(saved.message, _victory_dialog)
		else:
			_shop_dialog(saved.message)
		return
	_close_modal()
	_refresh()
	if run.data.status == "won":
		_ending_story()
	elif not on_journey:
		_show_relic_intro()

func _victory_dialog() -> void:
	var result: Dictionary = run.data.pending_victory
	var choosing_card: bool = run.victory_card_pending()
	var box = _modal("战斗胜利", 902 if choosing_card else 730, 569 if choosing_card else 590)
	box.get_parent().name = "VictoryScreen"
	ui.hide()
	var content = _scroll_content(box)
	_text(content, "击倒主战者 · " + str(result.opponent) if result.has("opponent") else "已击败 %d 名敌人" % int(result.enemies), 19, muted)
	var items := _victory_items(result)
	if choosing_card:
		_victory_loot_summary(content, items)
		var picker := VictoryCardRewards.new()
		content.add_child(picker)
		picker.setup(result.card_offers)
		picker.resolved.connect(func(id: String):
			var saved: Dictionary = run.resolve_victory_card(id)
			if saved.ok:
				_victory_dialog()
			else:
				picker.show_error(saved.message))
		return
	if result.has("card_reward"):
		var reward: String = result.card_reward
		var resolution := "已跳过卡牌" if reward.is_empty() else "「%s」已加入卡组" % Cards.definition(reward).name
		_text(content, "%s · 卡组 %d 张" % [resolution, run.card_deck().size()], 18, gold).name = "VictoryCardResult"
	if items.is_empty():
		_text(content, "这场没有战利品。", 17, muted)
	else:
		var rewards := RewardItems.new()
		rewards.custom_minimum_size.y = 305
		content.add_child(rewards)
		rewards.setup(_reward_entries(items))
	content.add_child(HSeparator.new())
	_text(content, "参战队员", 20, gold)
	for id in result.members:
		var actor = run.actor(id)
		var recovered = " · 倒下后已恢复至 1 HP" if id in result.revived else ""
		_text(content, "%s · HP %d/%d%s" % [actor.name, actor.hp, actor.hp_max, recovered], 16)
	if run.data.has("journey"):
		_button(box, "查看结局" if run.data.status == "won" else "返回旅途", _leave_battle_shop).grab_focus()
	else:
		_button(box, "返回商店", _shop_dialog).grab_focus()

func _victory_loot_summary(parent: Container, items: Array[Dictionary]) -> void:
	var panel := CardUI.panel(parent, Color("1b212c"))
	var row := HFlowContainer.new()
	row.name = "VictoryLoot"
	row.add_theme_constant_override("h_separation", 16)
	panel.add_child(row)
	CardUI.label(row, "战利品" if items.is_empty() else "已获得战利品", 15, muted)
	if items.is_empty():
		CardUI.label(row, "无", 16)
	for entry in _reward_entries(items):
		var reward := HBoxContainer.new()
		reward.add_theme_constant_override("separation", 6)
		row.add_child(reward)
		if entry.kind == "coins":
			var coin := InventoryPage.item_image(LAMP_COIN_ICON)
			coin.custom_minimum_size = Vector2(25, 25)
			reward.add_child(coin)
			CardUI.label(reward, "灯铢 +%d" % entry.count, 16, gold)
		else:
			CardUI.art(reward, entry, Vector2(26, 26))
			CardUI.label(reward, "遗器 · %s" % entry.title, 16)
	CardUI.label(parent, "卡组 %d 张" % run.card_deck().size(), 16, muted)

func _process(delta: float) -> void:
	if stage_transition or combat == null or modal_layer.get_child_count() > 0:
		return
	if is_instance_valid(chess_view) and chess_view.is_action_playing():
		return
	battle_timer -= delta
	if battle_timer > 0:
		return
	if not combat.outcome.is_empty():
		_finish_battle()
	elif combat.turn == Chess.ENEMY:
		combat.enemy_turn(true)
		chess_view.present_action()
		battle_timer = 0.15 if chess_view.is_action_playing() else 0.45

func _story_region(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.set_anchor_and_offset(SIDE_RIGHT, right, 0)
	control.set_anchor_and_offset(SIDE_BOTTOM, bottom, 0)
	control.set_anchor_and_offset(SIDE_LEFT, left, 0)
	control.set_anchor_and_offset(SIDE_TOP, top, 0)

func _story_text_pages(body: String, label: Label) -> PackedStringArray:
	var pages = PackedStringArray()
	var remaining = body
	while not remaining.is_empty():
		var end = _story_fitted_end(remaining, label)
		if end < remaining.length():
			var sentence_ends = _story_sentence_ends(remaining, end)
			if not sentence_ends.is_empty():
				end = _story_balanced_end(remaining, sentence_ends, label)
			else:
				# A sentence taller than the page can still break at a clause or wrapped line.
				for index in range(end - 1, 0, -1):
					if remaining[index] in "；;，,、：:\n":
						end = index + 1
						break
			while end < remaining.length() and remaining[end] in "\n\r \t":
				end += 1
		pages.append(remaining.left(end))
		remaining = remaining.substr(end)
	return pages if not pages.is_empty() else PackedStringArray([""])

func _story_fitted_end(text: String, label: Label) -> int:
	var paragraph = TextParagraph.new()
	paragraph.width = label.size.x
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var font := label.get_theme_font("font")
	var points := label.get_theme_font_size("font_size")
	paragraph.add_string(text, font, points)
	# Label reserves the full line box, including taller fallback fonts, even for
	# a line composed entirely of smaller WenKai glyphs.
	var minimum_height := ceilf(font.get_height(points))
	var spacing := label.get_theme_constant("line_spacing")
	var height = 0.0
	var end = 0
	for line in paragraph.get_line_count():
		var line_height: float = maxf(minimum_height, ceilf(paragraph.get_line_size(line).y)) + (spacing if line > 0 else 0)
		if line > 0 and height + line_height > label.size.y:
			break
		height += line_height
		end = paragraph.get_line_range(line).y
	return clampi(end, mini(1, text.length()), text.length())

func _story_sentence_ends(text: String, fitted_end: int) -> PackedInt32Array:
	var ends = PackedInt32Array()
	var marks = "。！？!?｡"
	var closing = "」』”’）】》〉〕］)]}\"'"
	var suffix = marks + closing
	var index = 0
	while index < fitted_end:
		var mark = text[index]
		var period = mark == "." and (index + 1 == text.length() or text[index + 1] in closing + " \t\n\r")
		index += 1
		if mark not in marks and not period:
			continue
		while index < text.length() and text[index] in suffix:
			index += 1
		if index <= fitted_end:
			ends.append(index)
	return ends

func _story_balanced_end(text: String, sentence_ends: PackedInt32Array, label: Label) -> int:
	var end = sentence_ends[-1]
	var tail = text.substr(end).strip_edges()
	if _story_fitted_end(tail, label) < tail.length():
		return end
	# When two pages suffice, choose the closest sentence ending to the midpoint that fits both.
	var difference = absi(text.length() - 2 * end)
	for index in range(sentence_ends.size() - 2, -1, -1):
		var candidate = sentence_ends[index]
		var candidate_difference = absi(text.length() - 2 * candidate)
		if candidate_difference >= difference:
			break
		tail = text.substr(candidate).strip_edges()
		if _story_fitted_end(tail, label) == tail.length():
			end = candidate
			difference = candidate_difference
	return end

func _show_story(title: String, speaker: String, body: String, scene: String,
		portraits: Array, options: Array, on_choice: Callable, actions: Dictionary, tint: Color = Color.WHITE,
		page_index: int = 0, history_entry: Dictionary = {}, on_last_page: Callable = Callable(),
		on_skip: Callable = Callable()) -> void:
	_clear(modal_layer)
	ui.hide()
	var overlay = ColorRect.new()
	overlay.name = "StoryScreen"
	overlay.color = Color("11141a")
	modal_layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background = TextureRect.new()
	background.texture = _story_texture(scene)
	background.modulate = tint
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var has_pair = portraits.size() - portraits.count(null) > 1
	var portrait_width = 0.39 if has_pair else 0.43
	var portrait_top = 0.24 if has_pair else 0.20
	for i in portraits.size():
		if portraits[i] == null:
			continue
		var slot = AspectRatioContainer.new()
		slot.ratio = float(portraits[i].get_width()) / portraits[i].get_height()
		slot.alignment_vertical = AspectRatioContainer.ALIGNMENT_END
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(slot)
		var center = 0.23 + 0.30 * i
		# Keep the portrait's lower edge within the dialogue shade.
		_story_region(slot, center - portrait_width * 0.5, portrait_top, center + portrait_width * 0.5, 0.88)
		var actor_image = TextureRect.new()
		actor_image.name = "StoryActor%d" % i
		actor_image.texture = portraits[i]
		if "harvest/" in portraits[i].resource_path:
			actor_image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		actor_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		actor_image.stretch_mode = TextureRect.STRETCH_SCALE
		actor_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var portrait_material := ShaderMaterial.new()
		portrait_material.shader = StoryPortrait
		actor_image.material = portrait_material
		actor_image.resized.connect(func():
			portrait_material.set_shader_parameter("portrait_height", actor_image.size.y))
		slot.add_child(actor_image)

	var gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.14, 0.53, 0.74, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.02, 0.03, 0.04, 0.74), Color(0.02, 0.03, 0.04, 0.0),
		Color(0.02, 0.03, 0.04, 0.06), Color(0.02, 0.03, 0.04, 0.73), Color(0.02, 0.03, 0.04, 0.82),
	])
	var shade_texture = GradientTexture2D.new()
	shade_texture.gradient = gradient
	shade_texture.fill_to = Vector2(0, 1)
	var shade = TextureRect.new()
	shade.texture = shade_texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var header = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_theme_constant_override("separation", 10)
	overlay.add_child(header)
	_story_region(header, 0.05, 0.035, 0.95, 0.087)
	var heading = _text(header, "剧情  /  " + title, 17, gold)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var dialogue = Control.new()
	dialogue.name = "Dialogue"
	dialogue.mouse_filter = Control.MOUSE_FILTER_PASS
	overlay.add_child(dialogue)
	_story_region(dialogue, 0.05, 0.74, 0.60, 0.955)
	var speaker_label = _text(dialogue, speaker, 22, gold)
	speaker_label.theme_type_variation = &"BrushHeading"
	speaker_label.add_theme_font_size_override("font_size",28)
	speaker_label.name = "StorySpeaker"
	_story_region(speaker_label, 0, 0, 1, 0)
	var separator = HSeparator.new()
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.add_child(separator)
	separator.position.y = speaker_label.get_minimum_size().y + 8
	separator.size.x = dialogue.size.x
	var heading_height = separator.position.y + separator.get_minimum_size().y + 8
	var text_label = _text(dialogue, "", 20, ink)
	text_label.name = "StoryText"
	text_label.add_theme_constant_override("line_spacing",3)
	text_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if speaker == "旁白":
		speaker_label.hide()
		separator.hide()
		# Move the body up while keeping the same space for each page of text.
		text_label.offset_bottom = -heading_height
	else:
		text_label.offset_top = heading_height
	var pages = _story_text_pages(body, text_label)
	text_label.text = pages[page_index].strip_edges()
	if page_index == pages.size() - 1 and on_last_page.is_valid():
		on_last_page.call()
	if history_entry.is_empty():
		history_entry = {"speaker": speaker, "pages": {}}
		story_history.append(history_entry)
	history_entry.pages[page_index] = pages[page_index]
	var counter = _text(header, "第 %d / %d 页" % [page_index + 1, pages.size()], 15, muted)
	counter.name = "PageCounter"
	counter.autowrap_mode = TextServer.AUTOWRAP_OFF
	counter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_spacer(false).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_icon_button(header, STORY_HISTORY_ICON, "历史对话", _show_story_history.bind(overlay)).name = "StoryHistoryButton"
	for label in actions:
		if label == "返回主菜单":
			_story_icon_button(header, STORY_MAIN_MENU_ICON, label, actions[label]).name = "StoryMainMenu"
			continue
		var button = _button(header, label, actions[label])
		if label in ["结束交谈", "返回角色图鉴", "返回旅途"]:
			button.name = "StoryCancel"
	var turn_page = func(index: int):
		_show_story(title, speaker, body, scene, portraits, options, on_choice, actions, tint, index, history_entry, on_last_page, on_skip)
	var has_more_pages = page_index < pages.size() - 1
	if has_more_pages or options.is_empty():
		var skip = on_skip
		if not skip.is_valid():
			skip = turn_page.bind(pages.size() - 1)
			if options.is_empty():
				skip = func():
					if has_more_pages and on_last_page.is_valid():
						on_last_page.call()
					on_choice.call("")
		_story_icon_button(header, STORY_SKIP_ICON, "跳过当前剧情", skip).name = "StorySkip"
	var navigation = HBoxContainer.new()
	navigation.name = "StoryNavigation"
	navigation.mouse_filter = Control.MOUSE_FILTER_PASS
	navigation.alignment = BoxContainer.ALIGNMENT_END
	navigation.add_theme_constant_override("separation", 12)
	overlay.add_child(navigation)
	_story_region(navigation, 0.64, 0.90, 0.95, 0.955)
	if page_index > 0:
		_button(navigation, "上一页", turn_page.bind(page_index - 1))
	if has_more_pages or options.is_empty():
		var advance = func():
			if has_more_pages:
				turn_page.call(page_index + 1)
			else:
				on_choice.call("")
		overlay.focus_mode = Control.FOCUS_ALL
		overlay.gui_input.connect(func(event: InputEvent):
			var mouse_release = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
			if mouse_release or (event.is_action_pressed("ui_accept") and not event.is_echo()):
				overlay.accept_event()
				advance.call())
		overlay.grab_focus()
		return

	var option_scroll = ScrollContainer.new()
	option_scroll.name = "StoryChoices"
	option_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	option_scroll.follow_focus = true
	overlay.add_child(option_scroll)
	_story_region(option_scroll, 0.64, 0.43, 0.95, 0.88)
	var choices = VBoxContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choices.alignment = BoxContainer.ALIGNMENT_END
	choices.add_theme_constant_override("separation", 10)
	option_scroll.add_child(choices)
	var first_enabled: Button
	for option in options:
		if not option.get("enabled", true):
			continue
		var choose = on_choice.bind(str(option.id))
		if option.get("spoken", false):
			choose = _speak_story_reply.bind(title, scene, portraits, str(option.text), choose, tint)
		var button = _button(choices, str(option.text), choose)
		if button.text == "结束交谈" and not actions.has("结束交谈"):
			button.name = "StoryCancel"
		if title == OpeningStory.TITLE and option.id == "depart":
			button.custom_minimum_size.y = 61
			Lettering.stroke(button,Lettering.Paint.GOLD,28)
		else:
			_style_story_reply(button)
		if first_enabled == null:
			first_enabled = button
	if first_enabled != null:
		first_enabled.grab_focus()

func _story_icon_button(header: HBoxContainer, icon: Texture2D, label: String, callback: Callable) -> Button:
	var button = _button(header, "", callback)
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 24)
	button.custom_minimum_size.x = 48
	button.tooltip_text = label
	button.accessibility_name = label
	return button

func _speak_story_reply(title: String, scene: String, portraits: Array, line: String, choose: Callable, tint: Color) -> void:
	_show_story(title, run.actor(selected_id).name, line, scene, portraits, [],
		func(_option: String): choose.call(), {}, tint)

func _style_story_reply(button: Button) -> void:
	button.custom_minimum_size.y = 60
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_stylebox_override("normal", _story_reply_box(Color("15181cdc"), Color("8c7e669e")))
	button.add_theme_stylebox_override("hover", _story_reply_box(Color("38342bdf"), Color("b7a584")))
	button.add_theme_stylebox_override("pressed", _story_reply_box(Color("4d4232ef"), Color("dec38e")))
	button.add_theme_stylebox_override("focus", _story_reply_box(Color("74644d7c"), Color("c6b391")))
	var marker = ColorRect.new()
	marker.color = Color("d9a45c")
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(marker)
	marker.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	marker.offset_left = 5
	marker.offset_right = 9
	marker.offset_top = 8
	marker.offset_bottom = -8
	marker.hide()
	button.focus_entered.connect(marker.show)
	button.focus_exited.connect(marker.hide)

func _story_reply_box(background: Color, border: Color) -> StyleBoxFlat:
	var style = _style(background, border, 2)
	style.content_margin_left = 21
	style.content_margin_right = 18
	return style

func _show_story_history(story: Control) -> void:
	var previous_focus = get_viewport().gui_get_focus_owner()
	story.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var story_controls = [story.get_node("Dialogue"), story.get_node("StoryNavigation")]
	var choices = story.get_node_or_null("StoryChoices")
	if choices != null:
		story_controls.append(choices)
	for control in story_controls:
		control.hide()
	var backdrop = ColorRect.new()
	backdrop.name = "StoryHistory"
	backdrop.color = Color(0, 0, 0, 0.20)
	backdrop.mouse_force_pass_scroll_events = false
	modal_layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel = PanelContainer.new()
	panel.name = "HistoryPanel"
	panel.add_theme_stylebox_override("panel", _style(Color("353638de"), Color("898b90"), 12))
	backdrop.add_child(panel)
	_story_region(panel, 0.18, 0.12, 0.82, 0.88)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var header = HBoxContainer.new()
	box.add_child(header)
	_text(header, "历史对话", 25, ink)
	var close = _button(header, "关闭", func():
		modal_layer.remove_child(backdrop)
		backdrop.queue_free()
		story.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		for control in story_controls:
			control.show()
		if is_instance_valid(previous_focus):
			previous_focus.grab_focus())
	close.name = "StoryCancel"
	box.add_child(HSeparator.new())

	var content = _scroll_content(box)
	var scroll: ScrollContainer = content.get_parent()
	scroll.name = "HistoryScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	for entry in story_history:
		var page_numbers = entry.pages.keys()
		page_numbers.sort()
		var text = ""
		for index in page_numbers:
			text += entry.pages[index]
		if not text.strip_edges().is_empty():
			_text(content, entry.speaker, 15, gold)
			_text(content, text.strip_edges(), 17)
			content.add_child(HSeparator.new())
	var bar = scroll.get_v_scroll_bar()
	bar.changed.connect(func(): scroll.scroll_vertical = int(bar.max_value), CONNECT_ONE_SHOT)
	close.grab_focus()

func _story_texture(scene: String) -> Texture2D:
	if scene.begins_with("res://assets/atlas/"):
		return load(scene)
	var path = "res://assets/story/" + scene
	if scene.get_extension().is_empty():
		path += ".png"
	return load(path) if ResourceLoader.exists(path) else load("res://assets/story/belly.png")

func _story_scene_at(position: String) -> String:
	if run.data.has("journey"):
		return Journey.encounter(run.data).scene
	return STORY_TERRAIN.get(run.data.tiles[position].terrain, "road")

func _story_portrait(id: String, pose: String = "") -> Texture2D:
	var pixel_path := "res://assets/portraits/harvest/%s.png" % id
	if ResourceLoader.exists(pixel_path, "Texture2D"):
		return load(pixel_path) as Texture2D
	var directory = "res://assets/portraits/"
	var atlas_path = directory + id + "_poses.png"
	if not pose.is_empty() and ResourceLoader.exists(atlas_path):
		var sheet: Texture2D = load(atlas_path)
		var sprite = AtlasTexture.new()
		sprite.atlas = sheet
		var cell = Vector2(sheet.get_size()) / Vector2(2, 3)
		var index = {"serious": 0, "friendly": 1, "grief": 2, "anger": 3, "surprise": 4, "battle": 5}.get(pose, 0)
		sprite.region = Rect2(Vector2(int(index) % 2, floori(float(index) / 2.0)) * cell, cell)
		sprite.filter_clip = true
		return sprite
	var path = directory + id + ".png"
	return load(path) if ResourceLoader.exists(path) else null

func _show_relic_intro(after: Callable = Callable()) -> bool:
	var intro = run.relic_intro()
	if intro.is_empty():
		return false
	var definition = Relics.DATA[intro.id]
	var scene = _story_scene_at(intro.position)
	var portraits = [_story_portrait(intro.finder), _story_portrait(intro.npc) if not intro.npc.is_empty() else null]
	var effect_page = intro.stage == 1
	var body: String = Relics.current_effect(intro.id) if effect_page else definition.story
	if not effect_page and not intro.lead.is_empty():
		body = intro.lead + "\n\n" + body
	var speaker = ("已生效" if run.has_relic(intro.id) else "遗器效果") if effect_page else "旁白"
	_show_story("获得遗器 · " + definition.name, speaker, body, scene, portraits, [], func(_option: String):
		if not effect_page:
			intro.stage = 1
			run.save_game()
			_show_relic_intro(after)
			return
		run.data.relic_intros.pop_front()
		run.save_game()
		if not _show_relic_intro(after):
			_close_modal()
			_refresh()
			if after.is_valid():
				after.call(), {})
	return true

func _summary(screen: Vector2) -> void:
	var box = _panel(ui, Rect2(300, 135, screen.x - 600, screen.y - 300))
	_text(box, narrative.main_ending().title, 36, gold)
	_text(box, "战斗 %d 场" % int(run.data.battles), 18)
	if run.data.status == "failed":
		_text(box, run.data.flags.get("failure_reason", "远征失败。"), 20, muted)
	_text(box, narrative.main_ending().summary, 20, ink)
	_button(box, "查看结局剧情", _ending_story)
	_button(box, "角色", _show_character_codex)
	_button(box, "返回主菜单", _to_menu)

func _ending_story() -> void:
	var ending: Dictionary = narrative.main_ending()
	var portraits: Array = [] if ending.portrait.is_empty() else [_story_portrait(ending.portrait)]
	_show_story(ending.title, ending.speaker, ending.text, ending.scene,
		portraits, [], func(_option: String): _close_modal(), {"返回远征记录": _close_modal})

func _to_menu() -> void:
	if combat != null:
		_confirm("返回菜单？", "进度会留在开战前。下次继续远征时，会从头打这一场。", func():
			combat = null
			_show_opening(Screen.MENU))
	else:
		run.save_game()
		_show_opening(Screen.MENU)

func _guide() -> void:
	var box := _modal("操作指南", 700, 500)
	var content := _scroll_content(box)
	_text(content, "从退潮船坞出发，逐章前往云上钟心。地图上拖动或按方向键看四周，滚轮缩放，空格回到角色。点站牌动身。第 1、5、9 段结算后可选岔路，出发后不能折返。", 18)
	_text(content, "低、中、高赌注表示可能得失的量级。站点提示能帮你判断哪种遭遇更常见，选定动作后才揭晓结果。灯铢由全队共享。", 18)
	_text(content, "出战至少需要 %d 张牌，卡组总张数无上限。对战开局抽 3 张，之后每回合抽 1 张。全队每回合可移动或普攻一次，法力足够时可连续出牌。点「结束回合」交给敌方。近战普攻会受到反伤，远程普攻免反伤。伤害先扣护甲再扣生命。击倒目标且存活才能占格。保护我方主战者并击倒对方主战者即可获胜。" % Cards.MIN_DECK_SIZE, 18)
	_button(box, "返回设置", _settings_dialog)

func _settings_dialog() -> void:
	var box = _modal("设置与操作", 650, 485)
	if screen_state == Screen.EXPEDITION:
		_text(box, "旅途种子 %s" % run.data.seed, 15, muted)
	_text(box, "音效音量（0 为静音）", 20, gold)
	var slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 1
	slider.step = 0.05
	slider.value = sound.volume
	slider.value_changed.connect(func(value: float): sound.set_volume(value))
	box.add_child(slider)
	var motion := CheckButton.new()
	motion.text = "减少旅途事件、地图、棋盘、卡组与开包动效"
	motion.button_pressed = reduce_chess_movement
	motion.toggled.connect(func(enabled: bool):
		reduce_chess_movement = enabled
		var rain := ui.find_child("HarborRain",true,false)
		if rain:
			rain.set_reduced(enabled)
		var journey := ui.get_node_or_null("JourneyScreen") as JourneyView
		if journey != null:
			journey.set_reduced(enabled)
		var settings := ConfigFile.new()
		settings.load(SETTINGS_PATH)
		settings.set_value("display", "reduce_chess_movement", enabled)
		settings.save(SETTINGS_PATH))
	box.add_child(motion)
	_text(box, "出牌时点手牌，再选高亮格。\n伤害或位移法术要先选友方棋子。", 18, muted)
	_button(box, "查看完整操作指南", _guide)
	_button(box, "制作与许可", _credits_dialog)
	if screen_state == Screen.EXPEDITION and combat == null and run.data.status == "exploring":
		_button(box, "放弃本次远征", func():
			_confirm("结束本次远征？", "这次旅程将在这里结束。", _abandon_run))
	_button(box, "返回", _close_modal)

func _abandon_run() -> void:
	if run.data.has("journey"):
		var result := Journey.abandon(run)
		if not result.ok:
			_notice(result.message)
			return
	else:
		run.data.status = "failed"
		run.data.flags.failure_reason = "你主动结束了本次远征。"
		run.save_game()
	_refresh()
	_ending_story()

func _credits_dialog() -> void:
	var box = _modal("制作与许可", 800, 650)
	var content = _scroll_content(box)
	_text(content, "明日欠收 · 试玩\n原创角色、怪物、场景适配与合成音效。场景、题签与肖像使用图像生成工具制作。\n\n人形模型、动作与自然地景来自 Kay Lousberg，CC0。\n狼基础模型来自 crownjoshua，CC0。本项目修复绑定并制作动作。\n字体采用霞鹜文楷、Ma Shan Zheng 和 Noto Sans SC，SIL Open Font License。\n引擎为 Godot " + Engine.get_version_info().string, 18)
	for file in ["LXGWWenKai-OFL.txt","MaShanZheng-OFL.txt","OFL.txt"]:
		_text(content,FileAccess.get_file_as_string("res://assets/fonts/" + file),14,muted)
	_text(content, Engine.get_license_text(), 14, muted)
	_button(box, "返回设置", _settings_dialog)

func _smoke_capture() -> void:
	get_viewport().get_texture().get_image().save_png("user://smoke.png")
	print("SMOKE_FRAME=", ProjectSettings.globalize_path("user://smoke.png"))
	if "--smoke-exit" in OS.get_cmdline_user_args():
		get_tree().quit()

extends VBoxContainer

signal resolved(card_id: String)

const UI = preload("res://scripts/presentation/card_ui.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")

var selected := ""
var candidates := {}
var status_text: Label
var error_text: Label
var confirm: Button

func setup(offers: Array) -> void:
	name = "VictoryCardRewards"
	add_theme_constant_override("separation", 10)

	var heading := HBoxContainer.new()
	add_child(heading)
	UI.label(heading, "选择一张卡牌", 21, UI.GOLD).size_flags_horizontal = SIZE_EXPAND_FILL
	UI.label(heading, "本场最多领取一张", 15, UI.MUTED)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	for id in offers:
		var button := _candidate(row, id)
		candidates[id] = button

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	add_child(footer)
	status_text = UI.label(footer, "", 16, UI.MUTED, true)
	status_text.name = "VictoryCardSelection"
	status_text.size_flags_horizontal = SIZE_EXPAND_FILL
	var skip := UI.button(footer, "跳过卡牌", func(): resolved.emit(""))
	skip.name = "SkipVictoryCard"
	skip.custom_minimum_size.x = 108
	confirm = UI.button(footer, "加入卡组", func():
		if not selected.is_empty():
			resolved.emit(selected))
	confirm.name = "ClaimVictoryCard"
	confirm.custom_minimum_size.x = 108
	confirm.disabled = true
	UI.accent(confirm)
	confirm.add_theme_color_override("font_disabled_color", UI.MUTED)
	confirm.add_theme_stylebox_override("disabled", UI.box(Color("363c46"), Color("5f697b")))
	error_text = UI.label(self, "", 15, UI.ORANGE, true)
	error_text.name = "VictoryCardError"
	error_text.hide()
	(candidates[offers[0]] as Button).grab_focus()

func show_error(message: String) -> void:
	error_text.text = message
	error_text.show()

func _candidate(row: HBoxContainer, id: String) -> Button:
	var card := Cards.definition(id)
	var button := UI.button(row, "", _select.bind(id))
	button.name = "VictoryCard_" + id
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 250
	button.toggle_mode = true
	button.accessibility_name = "%s，%d 费%s" % [card.name, card.cost, Cards.KINDS[card.kind]]
	button.accessibility_description = UI.Marks.description(card)
	button.add_theme_stylebox_override("normal", UI.box(Color("2c3441"), Color("616c7f")))
	button.add_theme_stylebox_override("hover", UI.box(Color("38404f"), Color("8b95a6")))
	var picked := UI.box(Color("454f3c"), UI.GOLD)
	picked.set_border_width_all(2)
	button.add_theme_stylebox_override("pressed", picked)
	button.add_theme_stylebox_override("hover_pressed", picked)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	UI.button_body(button, body, 9)
	var portrait := UI.art(body, card, Vector2(0, 90)) as TextureRect
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.size_flags_vertical = SIZE_EXPAND_FILL
	var cost := UI.cost_badge(portrait, card.cost)
	cost.position = Vector2(6, 6)
	UI.card_tag(portrait, card, 15)
	UI.label(body, card.name, 19, UI.GOLD)
	UI.label(body, "%s · %s" % [Cards.KINDS[card.kind], UI.Marks.effect(card)], 15, UI.GREEN)
	UI.label(body, card.trait, 15, UI.INK, true)
	return button

func _select(id: String) -> void:
	selected = "" if selected == id else id
	for card_id in candidates:
		candidates[card_id].set_pressed_no_signal(card_id == selected)
	confirm.disabled = selected.is_empty()
	status_text.text = "" if selected.is_empty() else "已选「%s」" % Cards.definition(selected).name
	error_text.hide()

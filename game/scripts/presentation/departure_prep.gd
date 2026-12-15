extends Control
signal signed(draft: Dictionary)
signal edit_cards(draft: Dictionary)
signal preview_map(draft: Dictionary)
signal cancelled

const Profile = preload("res://scripts/domain/traveler.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const UI = preload("res://scripts/presentation/card_ui.gd")
const Art = preload("res://scripts/presentation/card_style.gd")
const Preview = preload("res://scripts/presentation/courier_preview.gd")
const Opening = preload("res://scripts/domain/opening_story.gd")
const Effect = preload("res://scripts/presentation/shop_pack_effect.gd")
const Peek = preload("res://scripts/presentation/pack_preview.gd")
const PAGE_SIZE := 5
const CARD_GAP := 9.0
var preview := Preview.new()
var draft := {}
var options := {}
var stats: Label
var note: Label
var alias_field: LineEdit
var cards: Array
var clues: Array[Dictionary] = []
var backs := false
var turned := {}
var mode_button: Button
var peek: Peek
var page := 0
var counter: Label
var table: Control
var pack: Effect
var audio: Node
var reduced: bool

func setup(initial: Dictionary, quiet: bool, sample: RefCounted, sound: Node) -> void:
	name = "DeparturePrep"
	reduced = quiet
	audio = sound
	for id in sample.card_deck():
		cards.append(Cards.owned_definition(id, sample.data))
		clues.append(Peek.hint(id,sample.data))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	draft = Profile.normalize(initial)
	if initial.has("deck"):
		draft.deck = initial.deck.duplicate()
	var port := TextureRect.new()
	port.texture = load(preload("res://scripts/domain/journey.gd").scene_path(0))
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Art.River.backdrop(port,0)
	add_child(port)
	port.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("051520bb")
	port.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var body := HBoxContainer.new()
	add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.anchor_left = 0.046
	body.anchor_right = 0.946
	body.anchor_top = 0.078
	body.anchor_bottom = 0.922
	body.add_theme_constant_override("separation",38)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(left)
	_center(left,"砂  港  邮  政    /    第  二  十  七  夜",17,Art.GOLD)
	_center(left,"行前准备",46,Art.PAPER)
	var letter := UI.label(left, Opening.DEPARTURE.replace("沿旧灯路", "\n沿旧灯路"), 18, Art.PAPER, true)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.add_theme_color_override("font_shadow_color",Color("04101d"))
	left.add_child(preview)
	preview.size_flags_vertical = SIZE_EXPAND_FILL
	preview.setup(quiet)
	preview.tooltip_text = "左右拖动查看装束"
	_pack_shelf(left, initial.is_empty())
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 1.12
	body.add_child(frame)
	Art.panel(frame,27,Color("0d202af3"))
	var right := VBoxContainer.new()
	frame.add_child(right)
	right.add_theme_constant_override("separation",10)
	var line := HBoxContainer.new()
	right.add_child(line)
	UI.label(line,"江湖称号",25,Art.GOLD).size_flags_horizontal = SIZE_EXPAND_FILL
	UI.label(line,"最多八字",15,Art.MIST).size_flags_vertical = SIZE_SHRINK_CENTER
	alias_field = LineEdit.new()
	alias_field.name = "TravelerAlias"
	alias_field.max_length = 8
	alias_field.placeholder_text = "无名客"
	alias_field.text = draft.alias if draft.alias != "无名客" else ""
	alias_field.accessibility_name = "江湖称号"
	alias_field.custom_minimum_size.y = 48
	right.add_child(alias_field)
	right.add_spacer(false)
	_choices(right,"出身","post",Profile.POSTS)
	stats = UI.label(right,"",18,Art.JADE)
	right.add_spacer(false)
	_choices(right,"衣色","coat",Profile.LIVERY)
	right.add_spacer(false)
	_choices(right,"随身信物","gift",Profile.GIFTS)
	note = UI.label(right,"",17,Art.MIST)
	right.add_spacer(false)
	right.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	right.add_child(row)
	var summary := UI.label(row,"初始卡组   %d 张" % cards.size(),21,Art.GOLD)
	summary.size_flags_horizontal = SIZE_EXPAND_FILL
	summary.size_flags_vertical = SIZE_SHRINK_CENTER
	var view := UI.button(row,"查看行图",func(): preview_map.emit(_draft()))
	view.name = "PreviewMap"
	view.custom_minimum_size.x = 106
	Art.button(view)
	var edit := UI.button(row,"调整卡组",func(): edit_cards.emit(_draft()))
	edit.name = "EditStarterDeck"
	edit.custom_minimum_size.x = 128
	Art.button(edit)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation",14)
	right.add_child(foot)
	var back := UI.button(foot,"返回主菜单",func(): cancelled.emit())
	back.custom_minimum_size.x = 155
	Art.button(back)
	var next := UI.button(foot,"出发  →",func(): signed.emit(_draft()))
	next.name = "SignTraveler"
	next.size_flags_horizontal = SIZE_EXPAND_FILL
	Art.primary(next,25)
	_refresh()
	next.grab_focus()

func _pack_shelf(parent: Control, first_time: bool) -> void:
	var shelf := PanelContainer.new()
	shelf.name = "StarterParcel"
	Art.panel(shelf, 12, Color("0b1e28e6"))
	parent.add_child(shelf)
	var stack := VBoxContainer.new()
	shelf.add_child(stack)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	stack.add_child(bar)
	var label := UI.label(bar, "阿墨的行囊", 24, Art.GOLD)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	mode_button = UI.button(bar,"看牌背",_toggle_backs)
	mode_button.name = "StarterBacks"
	Art.button(mode_button,17)
	var again := UI.button(bar, "重看开包", _show_page.bind(0, true))
	again.custom_minimum_size.x = 100
	Art.button(again, 17)
	var prev := UI.button(bar, "上页", _turn.bind(-1))
	Art.button(prev, 16)
	counter = UI.label(bar, "", 16, Art.PAPER)
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var next := UI.button(bar, "下页", _turn.bind(1))
	Art.button(next, 16)
	for button in [prev, next]:
		button.custom_minimum_size.x = 58
		button.disabled = cards.size() <= PAGE_SIZE
	table = Control.new()
	table.custom_minimum_size.y = 190
	table.clip_contents = true
	stack.add_child(table)
	table.resized.connect(_lay_cards)
	_show_page(0, first_time)

func _turn(direction: int) -> void:
	_show_page(posmod(page + direction, ceili(float(cards.size()) / PAGE_SIZE)), false)

func _toggle_backs() -> void:
	backs = not backs
	turned.clear()
	mode_button.text = "看正面" if backs else "看牌背"
	_show_page(page,false)

func _show_face(button: Button, card: Dictionary) -> void:
	button.accessibility_name = card.name
	button.accessibility_description = UI.Marks.description(card)
	button.tooltip_text = UI.Marks.tooltip(card)

func _lift_card(index: int, button: Button) -> void:
	var number := page*PAGE_SIZE+index
	if not backs or turned.has(number):
		return
	turned[number] = true
	_show_face(button,cards[number])
	peek.flip(index,cards[number])
	if not reduced:
		audio.play("pack_flip")

func _show_page(index: int, animate: bool) -> void:
	page = index
	counter.text = "%d / %d" % [page+1, ceili(float(cards.size()) / PAGE_SIZE)]
	for child in table.get_children():
		table.remove_child(child)
		child.queue_free()
	pack = Effect.new()
	pack.name = "StarterOpening"
	pack.mode = "open"
	pack.compact = true
	table.add_child(pack)
	pack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var first := index * PAGE_SIZE
	var faces := cards.slice(first,first+PAGE_SIZE)
	var targets: Array[Control] = []
	for i in faces.size():
		var tip := Button.new()
		tip.name = "StarterCard%d" % i
		tip.pressed.connect(_lift_card.bind(i,tip))
		if backs and not turned.has(first+i):
			tip.accessibility_name = "翻开第 %d 张牌" % (i+1)
			tip.accessibility_description = clues[first+i].caption
			faces[i] = {}
		else:
			_show_face(tip,faces[i])
		table.add_child(tip)
		targets.append(tip)
	pack.display_cards(faces)
	peek = Peek.new()
	pack.add_child(peek)
	pack.move_child(peek,0)
	peek.setup(targets,clues.slice(first,first+PAGE_SIZE),reduced,pack.table)
	peek.prompt = "轻点翻牌   ·   悬停或按住划过看线索" if backs else ""
	_lay_cards()
	pack.age = 0.0 if animate and not reduced else Effect.OPEN_TIME
	set_process(pack.age < Effect.OPEN_TIME)
	_interactive(not is_processing())
	if is_processing():
		audio.play("pack_charge")

func _interactive(ready_now: bool) -> void:
	peek.visible = ready_now
	for target in peek.slots:
		target.visible = ready_now

func _lay_cards() -> void:
	if not is_instance_valid(pack):
		return
	var count := table.get_child_count()-1
	var width := maxf(1.,minf((table.size.y-35) / 1.45, table.size.x / PAGE_SIZE - CARD_GAP))
	pack.targets.clear()
	for i in count:
		var center := table.size * 0.5 + Vector2((i - (count-1)*0.5)*(width+CARD_GAP),-7)
		var box := Rect2(center-Vector2(width,width*1.4)/2,Vector2(width,width*1.4))
		pack.targets.append(box)
		var tip := table.get_child(i+1) as Control
		tip.position = box.position
		tip.size = box.size
	pack.queue_redraw()

func _process(delta: float) -> void:
	if pack.age < Effect.IMPACT and pack.age + delta >= Effect.IMPACT:
		audio.play("pack_burst")
	pack.age = minf(Effect.OPEN_TIME, pack.age + delta)
	pack.queue_redraw()
	if pack.age >= Effect.OPEN_TIME:
		_interactive(true)
		set_process(false)

func _center(parent: Node, caption: String, pt: int, tint: Color) -> void:
	var label := UI.label(parent,caption,pt,tint)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_shadow_color",Color("07101e"))
	label.add_theme_constant_override("shadow_offset_y",3)

func _choices(parent: Control, caption: String, key: String, choices: Array) -> void:
	UI.label(parent,caption,23,Art.GOLD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	parent.add_child(row)
	options[key] = []
	for i in choices.size():
		var button := UI.button(row,choices[i],_choose.bind(key,i))
		button.name = key.capitalize()+str(i)
		button.toggle_mode = true
		button.custom_minimum_size.y = 46
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		Art.button(button,20)
		if key == "post":
			var stat: Vector3i = Profile.STATS[i]
			button.tooltip_text = "基础攻击 %d  ·  生命 %d  ·  护甲 %d" % [stat.x,stat.y,stat.z]
		elif key == "gift":
			button.tooltip_text = Profile.BENEFITS[i]
		else:
			var swatch := Panel.new()
			var circle := Art.River.box(Color(Profile.COLORS[i]), 9, 0, 0)
			circle.border_color = Color("dbd6c880")
			circle.set_border_width_all(1)
			swatch.add_theme_stylebox_override("panel",circle)
			swatch.mouse_filter = MOUSE_FILTER_IGNORE
			button.add_child(swatch)
			swatch.set_anchors_preset(PRESET_CENTER_LEFT)
			swatch.position = Vector2(18,-9)
			swatch.size = Vector2(18,18)
			swatch.offset_top = -9
			swatch.offset_bottom = 9
		options[key].append(button)

func _draft() -> Dictionary:
	draft.alias = alias_field.text.strip_edges()
	if draft.alias.is_empty():
		draft.alias = "无名客"
	return draft.duplicate(true)

func _choose(key: String, i: int) -> void:
	draft[key] = i
	_refresh()

func _refresh() -> void:
	for key in options:
		for i in options[key].size():
			options[key][i].set_pressed_no_signal(i==draft[key])
	var s := Profile.stats(draft)
	stats.text = "出战    攻击 %d     生命 %d     护甲 %d" % [s.x,s.y,s.z]
	note.text = Profile.BENEFITS[draft.gift]
	preview.dress(preview.courier_root,draft.coat)

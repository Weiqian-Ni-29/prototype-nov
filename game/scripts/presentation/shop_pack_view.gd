extends Control

signal returned(message: String)

const UI = preload("res://scripts/presentation/card_ui.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Packs = preload("res://scripts/domain/shop_packs.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")
const Effect = preload("res://scripts/presentation/shop_pack_effect.gd")
const Table = preload("res://scripts/presentation/card_table.gd")
const Preview = preload("res://scripts/presentation/pack_preview.gd")
const Sparks = preload("res://scripts/presentation/pack_sparks.gd")
const Art = preload("res://scripts/presentation/card_style.gd")
const TAVERN = preload("res://assets/story/tavern.png")

var run: RefCounted
var sound: Node
var reduced := false
var camera: Control
var title: Label
var detail: Label
var wallet: Label
var stage: Control
var actions: HBoxContainer
var error: Label
var effect: Control
var row: HBoxContainer
var cards: Array[Control]
var paintings: Array[Texture2D]
var cinematic := ""
var elapsed := 0.0
var impact_played := false
var dragging := false
var held_at := Vector2.ZERO
var preview: Preview

func setup(expedition: RefCounted, audio: Node, reduce_motion: bool) -> void:
	name = "ShopPackView"
	run = expedition
	sound = audio
	reduced = reduce_motion
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	clip_contents = true
	camera = Control.new()
	camera.name = "PackCamera"
	add_child(camera)
	camera.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	camera.mouse_filter = MOUSE_FILTER_IGNORE
	var tavern := TextureRect.new()
	tavern.texture = TAVERN
	tavern.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tavern.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tavern.modulate = Color("798077")
	tavern.mouse_filter = MOUSE_FILTER_IGNORE
	camera.add_child(tavern)
	tavern.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.042, 0.096, 0.077, 0.75)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	camera.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var frame := MarginContainer.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	camera.add_child(frame)
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 16)
	var content := VBoxContainer.new()
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 9)
	frame.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	title = UI.label(header, "", 27, UI.GOLD)
	title.name = "PackTitle"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	wallet = UI.label(header, "", 19, UI.GOLD)
	detail = UI.label(content, "", 15, UI.MUTED, true)
	stage = Control.new()
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	stage.gui_input.connect(_stage_input)
	stage.resized.connect(_layout_row)
	content.add_child(stage)
	actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	content.add_child(actions)
	error = UI.label(content, "", 15, UI.ORANGE, true)
	error.hide()
	set_process(false)
	_render()

func _receipt() -> Dictionary:
	return run.data.pending_pack

func _render() -> void:
	preview = null
	UI.clear(stage)
	UI.clear(actions)
	cards.clear()
	paintings.clear()
	var pack := _receipt()
	wallet.text = "%d 灯铢" % int(run.data.lamp_coins)
	if not pack.opened:
		_sealed(pack.type)
	elif pack.type == "relic":
		_relics(pack)
	else:
		_cards(pack)

func _sealed(kind: String) -> void:
	title.text = "灯火破封" if kind == "card" else "点灯启匣"
	detail.text = "把卡包拖到灯印上，或直接开包。" if kind == "card" else "打开铜匣，从候选遗器中选择一件。"
	effect = _effect()
	effect.show_package(kind)
	_button("稍后继续", "PausePack", _return_to_shop)
	_button("开包" if kind == "card" else "打开遗器包", "OpenPack", _open, true).grab_focus()

func _stage_input(event: InputEvent) -> void:
	var pack := _receipt()
	if pack.opened or pack.type != "card" or not is_instance_valid(effect):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and effect.parcel_bounds().grow(12).has_point(event.position):
			dragging = true
			held_at = event.position
			stage.accept_event()
		elif not event.pressed and dragging:
			dragging = false
			var dropped: bool = event.position.distance_to(effect.drop_point()) < 75 and event.position.distance_to(held_at) > 18
			effect.drag_offset = Vector2.ZERO
			effect.queue_redraw()
			if dropped:
				_open()
			stage.accept_event()
	if event is InputEventMouseMotion and dragging:
		effect.drag_offset = event.position - held_at
		effect.queue_redraw()
		stage.accept_event()

func _new_row() -> void:
	row = HBoxContainer.new()
	row.name = "PackRewards"
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 9)
	stage.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_HCENTER_WIDE)
	_layout_row()

func _layout_row() -> void:
	if not is_instance_valid(row) or row.get_parent() != stage:
		return
	var height := minf(stage.size.y, 404.0 if _receipt().type == "card" else 342.0)
	row.offset_top = -height * 0.5
	row.offset_bottom = height * 0.5

func _cards(pack: Dictionary) -> void:
	var all: bool = pack.revealed.size() == Packs.CARD_COUNT
	title.text = "卡包已入库" if all else "翻开行旅卡牌"
	var refunds: int = pack.entries.filter(func(entry): return entry.refund).size()
	detail.text = "已翻开 %d／5   ·   悬停或按住划过查看线索，轻点翻牌" % pack.revealed.size()
	if all:
		detail.text = "%d 张入库" % (Packs.CARD_COUNT - refunds)
		if refunds > 0:
			detail.text += " · 重复法术折现 +%d 灯铢" % refunds
	_new_row()
	for index in Packs.CARD_COUNT:
		var entry: Dictionary = pack.entries[index]
		cards.append(_face(entry, index, all) if index in pack.revealed else _back(index))
		paintings.append(null)
	if not reduced:
		_button("重看破封", "ReplayPack", _replay)
	if all:
		_button("回商店", "FinishPack", _finish, true).grab_focus()
	else:
		_button("稍后继续", "PausePack", _return_to_shop)
		_button("全部翻开", "FlipAllPackCards", _flip.bind([0, 1, 2, 3, 4]), true)
		for card in cards:
			if card is Button:
				card.grab_focus()
				break
		preview = Preview.new()
		stage.add_child(preview)
		preview.setup(cards,pack.entries.map(func(e): return Preview.hint(e.id,run.data)),reduced)

func _back(index: int) -> Button:
	var button := UI.button(row, "", _flip.bind([index]))
	button.name = "FlipPackCard%d" % index
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.size_flags_vertical = SIZE_EXPAND_FILL
	button.accessibility_name = "翻开压轴牌" if index == 4 else "翻开第 %d 张牌" % (index + 1)
	button.accessibility_description = Preview.hint(_receipt().entries[index].id,run.data).caption
	return button

func _face(entry: Dictionary, index: int, all: bool) -> Control:
	var def := Cards.owned_definition(entry.id, run.data)
	var body := UI.panel(row, Color("181f2c"), UI.GOLD if index == 4 else Color("596a80"))
	var frame := body.get_parent() as Control
	frame.name = "RevealedPackCard%d" % index
	Art.panel(frame,9)
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.resized.connect(func(): frame.pivot_offset = frame.size / 2.0)
	body.add_theme_constant_override("separation", 4)
	var scroll := UI.scroll(body)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 5)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(info)
	var image := UI.art(info, def, Vector2(0, 153)) as TextureRect
	image.name = "PackCardArt"
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UI.cost_badge(image, def.cost).position = Vector2(5, 5)
	UI.card_tag(image, def)
	frame.accessibility_description = UI.Marks.description(def)
	var hint := Preview.hint(entry.id,run.data)
	UI.label(info, def.name.get_slice(" · ",0), 18, UI.GOLD, true)
	UI.label(info,hint.caption,15,hint.color)
	UI.label(info, ("压轴 · " if index == 4 else "") + UI.Marks.effect(def), 14, Art.JADE, true)
	var extra := UI.Marks.condition(def)
	if not extra.is_empty():
		UI.label(info, extra, 14, UI.ORANGE, true)
	UI.label(info, def.trait, 14, UI.INK, true)
	var note := "已放入背包 · 本趟可用"
	if entry.refund:
		note = "同名已满 2 份 · 折 1 灯铢"
	elif entry.has("before"):
		note = "新法术 · 拥有 1 份" if int(entry.before) == 0 else "获得一份 · 共 %d 份" % (int(entry.before) + 1)
	UI.label(info, note, 13, UI.GOLD, true)
	if all and not entry.refund:
		var add := UI.button(body, "已加入卡组" if entry.added else "加入卡组", _add.bind(index))
		add.name = "AddPackCard%d" % index
		add.disabled = entry.added or run.card_deck().count(entry.id) >= Cards.limit(entry.id, run.data)
	return frame

func _relics(pack: Dictionary) -> void:
	title.text = "选一件遗器"
	detail.text = "候选遗器 %d 件，只能带走 1 件。" % pack.entries.size()
	_new_row()
	for id in pack.entries:
		var button := UI.button(row, "", _select.bind(id))
		button.name = "PackRelic_" + id
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.set_pressed_no_signal(pack.selected == id)
		button.accessibility_name = Relics.DATA[id].name
		button.accessibility_description = Relics.current_effect(id)
		button.add_theme_stylebox_override("pressed", UI.box(Color("3c424d"), UI.GOLD))
		var body := VBoxContainer.new()
		body.alignment = BoxContainer.ALIGNMENT_CENTER
		body.add_theme_constant_override("separation", 8)
		UI.button_body(button, body, 14)
		var art := UI.art(body, {"icon": id}, Vector2(0, 100)) as TextureRect
		paintings.append(art.texture)
		cards.append(button)
		UI.label(body, Relics.DATA[id].name, 21, UI.GOLD, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.label(body, "消耗型" if Relics.DATA[id].type == "C" else "常驻型", 14, UI.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.label(body, Relics.current_effect(id), 16, UI.INK, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not reduced:
		_button("重看开箱", "ReplayPack", _replay)
	_button("稍后继续", "PausePack", _return_to_shop)
	var confirm := _button("确认获得", "FinishPack", _finish, true)
	confirm.disabled = pack.selected.is_empty()
	if confirm.disabled:
		cards[0].grab_focus()
	else:
		confirm.grab_focus()

func _button(text: String, id: String, action: Callable, accent: bool = false) -> Button:
	var button := UI.button(actions, text, action)
	button.name = id
	if accent:
		Art.primary(button)
	else:
		Art.button(button)
	return button

func _apply(result: Dictionary) -> bool:
	error.visible = not result.ok
	if not result.ok:
		error.text = result.message
	return result.ok

func _open() -> void:
	if not cinematic.is_empty() or not _apply(run.open_pack(int(_receipt().id))):
		return
	_render()
	if not reduced:
		_play("open")

func _replay() -> void:
	if not reduced and cinematic.is_empty():
		_play("open")

func _flip(indices: Array) -> void:
	if not cinematic.is_empty():
		return
	var pack := _receipt()
	var newly := indices.filter(func(index): return index not in pack.revealed)
	if not _apply(run.reveal_pack_cards(int(pack.id), indices)):
		return
	_render()
	if reduced or newly.is_empty():
		return
	if newly.size() > 1 or newly[0] != 4:
		var table := Table.new()
		stage.add_child(table)
		table.setup()
		for index in newly:
			if index == 4:
				continue
			var card := cards[int(index)]
			card.modulate.a = 0.0
			var aura := TextureRect.new()
			aura.texture = Effect.glow_texture
			aura.name = "RevealLight"
			aura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
			aura.modulate = Preview.hint(pack.entries[index].id,run.data).color
			aura.modulate.a = 0.
			table.add_child(aura)
			table.move_child(aura,0)
			table.add_leaf(index,Cards.owned_definition(pack.entries[index].id,run.data),"unseal")
			var tween := table.create_tween()
			var delay := newly.find(index)*.055
			tween.tween_method(_turn_card.bind(card,table,index,aura),0.0,1.0,Preview.FLIP_TIME).set_delay(delay)
			tween.parallel().tween_callback(_burst.bind(index)).set_delay(delay+Preview.FLIP_TIME*.42)
			tween.tween_callback(_land_card.bind(card,table,index))
	if 4 in newly:
		_play("finale", newly.find(4) * .055)
	else:
		sound.play("pack_flip")

func _burst(index: int) -> void:
	var card := cards[index]
	var box := Preview.base_rect(Rect2(card.global_position-stage.global_position,card.size))
	box.position.y -= 26.
	var host := stage
	if index == 4:
		host = effect
		var height := minf(stage.size.y*.81,300.)
		box.size = Vector2(height*.665,height)
		box.position = stage.size*Vector2(.5,.48)-box.size*.5
	Sparks.new().light(host,box,Preview.hint(_receipt().entries[index].id,run.data),true)

func _turn_card(t: float, card: Control, table: Table, index: int, aura: TextureRect) -> void:
	var box := Preview.base_rect(Rect2(card.global_position-stage.global_position,card.size))
	var rise := sin(t*PI)
	aura.size = box.size*Vector2(2.1,1.65)
	aura.position = box.get_center()-aura.size*.5-Vector2(0,26*rise)
	aura.modulate.a = rise*rise*.82
	table.pose(index,box.get_center()-Vector2(0,26*rise),box.size.x*(1.+rise*.11),.05*rise,t)

func _land_card(card: Control, table: Table, index: int) -> void:
	card.modulate.a = 1.0
	table.discard(index)
	if table.leaves.is_empty():
		table.queue_free()

func _add(index: int) -> void:
	if not cinematic.is_empty():
		return
	if _apply(run.add_pack_card(int(_receipt().id), index)):
		_render()
		for offset in range(1, Packs.CARD_COUNT):
			var next := row.find_child("AddPackCard%d" % ((index + offset) % Packs.CARD_COUNT), true, false) as Button
			if next != null and not next.disabled:
				next.grab_focus()
				break

func _select(id: String) -> void:
	if not cinematic.is_empty():
		return
	if _apply(run.select_pack_relic(int(_receipt().id), id)):
		_render()

func _finish() -> void:
	var result: Dictionary = run.finish_pack(int(_receipt().id))
	if _apply(result):
		returned.emit(result.message)

func _return_to_shop() -> void:
	returned.emit("开包进度已保存。")

func _effect() -> Control:
	var fx := Effect.new()
	stage.add_child(fx)
	fx.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return fx

func _play(kind: String, delay: float = 0.0) -> void:
	cinematic = kind
	if preview != null:
		preview.set_process_input(false)
		preview.visible = kind == "finale"
	elapsed = -delay
	impact_played = false
	UI.clear(actions)
	_button("跳过演出", "SkipPackMotion", _stop).grab_focus()
	if kind == "open":
		row.modulate.a = 0.0
		title.text = "铜封开启" if _receipt().type == "card" else "匣中灯火"
		sound.play("pack_charge")
	else:
		cards[4].modulate.a = 0.0
		title.text = "压轴揭晓"
	for button in row.find_children("*", "Button", true, false):
		button.focus_mode = FOCUS_NONE
		button.mouse_filter = MOUSE_FILTER_IGNORE
	# Wait for the new containers to assign their final geometry.
	await get_tree().process_frame
	if cinematic != kind or not is_inside_tree():
		return
	effect = _effect()
	effect.mouse_filter = MOUSE_FILTER_STOP
	effect.mode = kind
	effect.type = _receipt().type
	effect.icons = paintings.duplicate()
	if kind == "open":
		for card in cards:
			var bounds := Rect2(card.global_position - stage.global_position, card.size)
			if effect.type == "card":
				bounds = Preview.base_rect(bounds)
			else:
				bounds = Rect2(bounds.get_center() - Vector2(45, 95), Vector2(90, 90))
			effect.targets.append(bounds)
		if effect.type == "card":
			effect.display_cards([{}, {}, {}, {}, {}])
	else:
		var card := cards[4]
		var entry: Dictionary = _receipt().entries[4]
		var definition := Cards.owned_definition(entry.id, run.data)
		effect.display_cards([definition])
		effect.from_rect = Preview.base_rect(Rect2(card.global_position - stage.global_position, card.size))
		effect.reveal_ink = Preview.hint(entry.id,run.data).color
	set_process(true)

func _process(delta: float) -> void:
	elapsed += delta
	effect.age = maxf(0.0, elapsed)
	effect.queue_redraw()
	var finale := cinematic == "finale"
	var impact := Effect.FINALE_IMPACT if finale else Effect.IMPACT
	if elapsed >= impact and not impact_played:
		impact_played = true
		if finale:
			_burst(4)
		sound.play("pack_finale" if finale else "pack_burst")
	var shake := elapsed - impact
	if shake >= 0.0 and shake <= (0.28 if finale else 0.36):
		var phase := shake / (0.28 if finale else 0.36)
		var amplitude := (10.0 if finale else 15.0) * pow(1.0 - phase, 2.2)
		camera.position = Vector2(sin(shake * 76.0), sin(shake * 89.0) * 0.53) * amplitude
		camera.rotation = sin(shake * 63.0) * amplitude * 0.00065
		camera.scale = Vector2.ONE * (1.0 + amplitude * 0.0023)
		camera.pivot_offset = size / 2.0
	else:
		_reset_camera()
	if elapsed >= (Effect.FINALE_TIME if finale else Effect.OPEN_TIME):
		_stop()

func _reset_camera() -> void:
	camera.position = Vector2.ZERO
	camera.rotation = 0
	camera.scale = Vector2.ONE

func _stop() -> void:
	cinematic = ""
	set_process(false)
	_reset_camera()
	_render()

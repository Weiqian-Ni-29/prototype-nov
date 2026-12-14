extends Control

const Journey = preload("res://scripts/domain/journey.gd")
const Weather = preload("res://scripts/presentation/atlas_weather.gd")
const Trail = preload("res://scripts/presentation/atlas_trail.gd")
const Lettering = preload("res://scripts/presentation/lettering.gd")
const Portrait = preload("res://scripts/presentation/story_portrait.gdshader")
const Stage = preload("res://scripts/presentation/journey_stage.gd")
const Choice = preload("res://scripts/presentation/journey_choice.gd")
const STAKE_COLORS = [Color("96e4ca"), Color("ffce7b"), Color("ff9476")]
var weather: Weather
var vignette: Stage
var layout: VBoxContainer

func set_reduced(enabled: bool) -> void:
	if weather:
		weather.set_reduced(enabled)
	if vignette:
		vignette.set_reduced(enabled)

func setup(game: Node) -> void:
	name = "JourneyScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_passage(game)

func _paint_scene(game: Node, passage: Dictionary, finished: bool) -> void:
	var journey: Dictionary = game.run.data.journey
	var step := int(journey.step)

	var illustration := TextureRect.new()
	var scene: String = passage.scene
	illustration.texture = game._story_texture(scene)
	illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(illustration)
	if finished:
		illustration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var chapter := Journey.chapter_index(step, journey)
		var width := Journey.span(journey)
		var stage := step % width
		var branch := 0 if chapter == 3 else Journey.roads(journey, chapter).find(journey.route[chapter * width + 1])
		var focus := Trail.landmark(chapter, stage, branch, width)
		var zoom := 1.0 if stage == 0 else 1.30 if Journey.BOSSES.has(Journey.node_id(game.run.data)) else 1.54

		illustration.size = illustration.texture.get_size()
		weather = Weather.new()
		illustration.add_child(weather)
		weather.setup(chapter,game.reduce_chess_movement)
		vignette = Stage.new()
		add_child(vignette)
		vignette.setup(game, illustration, passage, chapter, focus, zoom)

	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.11, 0.21, 0.585, 0.71, 0.81, 1.0])
	gradient.colors = PackedColorArray([Color("071226ea"), Color("0a14298a"), Color("101a2800"),
		Color("081c2a00"), Color("091729b3"), Color("081327ef"), Color("081221")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if finished and not passage.portrait.is_empty():
		var avatar := TextureRect.new()
		avatar.name = "JourneyPortrait"
		avatar.texture = game._story_portrait(passage.portrait)
		avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paint := ShaderMaterial.new()
		paint.shader = Portrait
		avatar.material = paint
		avatar.resized.connect(func(): paint.set_shader_parameter("portrait_height",avatar.size.y))
		add_child(avatar)
		var left := 0.58 if Journey.node_id(game.run.data) in ["hospital", "girl_berth", Journey.FINAL] else 0.035
		game._story_region(avatar, left, 0.115, left + 0.381, 0.72)

# Only replace the controls after a decision. Keep the same weather, audio,
# framing and prop animation through the instant the seal lands.
func show_passage(game: Node) -> void:
	var run: RefCounted = game.run
	var journey: Dictionary = run.data.journey
	var step := int(journey.step)
	var finished: bool = run.data.status != "exploring"
	var passage: Dictionary = game.narrative.main_ending() if finished else Journey.encounter(run.data)
	var entry := Journey.current(run.data)
	var hero: Dictionary = run.actor("hero")
	if layout:
		remove_child(layout)
		layout.queue_free()
	else:
		_paint_scene(game, passage, finished)
	layout = VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	game._story_region(layout, 0.04, 0.045, 0.96, 0.95)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 16)
	layout.add_child(top)
	var status := _panel(game, top)
	var progress_text := "远征记录" if finished else "第 %d / %d 段" % [step + 1, journey.route.size()]
	progress_text = Journey.district(step, journey).name + "  ·  " + progress_text
	var progress: Label = _line(game, status, progress_text, 23, Color("ffe1a0"))
	progress.name = "JourneyProgress"
	progress.theme_type_variation = &"BrushHeading"
	progress.add_theme_font_size_override("font_size",28)
	progress.autowrap_mode = TextServer.AUTOWRAP_OFF
	var resources: Label = _line(game, status, "生命 %d / %d     灯铢 %d" % [hero.hp, hero.hp_max, run.data.lamp_coins], 16, game.ink)
	resources.name = "JourneyResources"
	resources.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_spacer(false).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var navigation := HBoxContainer.new()
	navigation.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	navigation.add_theme_constant_override("separation", 8)
	top.add_child(navigation)
	if not finished:
		game._button(navigation, "卡组", game._deck_dialog)
		game._button(navigation, "背包", game._inventory_dialog.bind("hero"))
	game._button(navigation, "角色", game._show_character_codex)
	game._button(navigation, "地图", game._route_map).name = "JourneyMap"
	game._button(navigation, "旅途记录", game._journey_history)
	game._button(navigation, "设置", game._settings_dialog)
	game._button(navigation, "主菜单", game._to_menu)
	for button in navigation.get_children():
		button.add_theme_stylebox_override("normal",game._style(Color("0c1e32d9"),Color("d4af725c"),4))

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(gap)
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 22)
	layout.add_child(bottom)
	var story := _panel(game, bottom)
	story.alignment = BoxContainer.ALIGNMENT_CENTER
	story.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.get_parent().size_flags_stretch_ratio = 1.3
	if not passage.speaker.is_empty():
		_line(game, story, passage.speaker, 26, Color("9ae6d4"))
	elif not finished and Journey.STATIONS.has(Journey.node_id(run.data)):
		var station: Array = Journey.STATIONS[Journey.node_id(run.data)]
		_line(game, story, station[0] + "  ·  " + Journey.SIGNPOSTS[station[1]], 18, game.muted)
	_line(game, story, passage.title, 44, Color("ffda8a")).name = "JourneyStoryTitle"
	var words := _line(game, story, passage.summary if finished else passage.text, 22, Color("fff3d9"))
	words.name = "JourneyStoryBody"
	words.add_theme_constant_override("line_spacing",4)

	var actions := _panel(game, bottom, true)
	actions.name = "JourneyActions"
	actions.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if finished:
		_line(game, actions, "远征结束", 28, game.gold)
		_line(game, actions, "经历了 %d 场战斗" % int(run.data.battles), 18, game.ink)
		if run.data.status == "failed":
			_line(game, actions, run.data.flags.get("failure_reason", "本次旅途在这里中断。"), 18, game.muted)
		if entry.get("settled", false):
			_line(game, actions, settlement(entry), 16, game.gold)
		game._button(actions, "查看结局", game._ending_story)
	elif entry.is_empty():
		_heading(game, actions, "作出选择")
		for index in passage.choices.size():
			var choice: Dictionary = passage.choices[index]
			var stake: int = choice.stakes
			var button: Button = game._button(actions, choice.label if choice.scripted else "%s    ·    %s" % [choice.label, Journey.STAKES[stake]],
				game._choose_journey.bind(step, index))
			button.name = "JourneyChoice%d" % index
			button.disabled = choice.disabled
			button.tooltip_text = choice.reason
			var ribbon := Choice.new()
			ribbon.setup(button, index, STAKE_COLORS[stake])
			vignette.add_choice(ribbon)
			if choice.disabled:
				_line(game, actions, choice.reason, 14, game.muted)
	else:
		_heading(game, actions, Journey.LABELS[entry.kind], int(entry.choice))
		_line(game, actions, passage.choices[int(entry.choice)].label, 16, game.muted)
		if entry.settled:
			_line(game, actions, entry.text, 19, game.ink)
			_line(game, actions, settlement(entry), 16, game.gold)
			var way := "选择下一站" if Journey.at_fork(step, journey) else "前往下一章" if Journey.crosses_chapter(step, journey) else "继续前进"
			var advance: Button = game._button(actions, way + "  →", game._route_map)
			advance.name = "JourneyAdvance"
			advance.custom_minimum_size.y = 54
			Lettering.stroke(advance,Lettering.Paint.GOLD,26)
		elif entry.kind == "shop":
			_line(game, actions, "商贩打开货箱。", 19, game.ink)
			game._button(actions, "进入商店", game._shop_dialog).name = "JourneyEnter"
		else:
			var enemies := Journey.battle_enemies(run.data, run.data.pending_battle)
			var foe: Dictionary = preload("res://scripts/domain/catalog.gd").ENEMIES[enemies[0]]
			_line(game, actions, foe.name + "  ·  " + foe.role, 19, game.ink)
			game._button(actions, "准备战斗", game._show_encounter_intro).name = "JourneyEnter"

func _heading(game: Node, actions: VBoxContainer, title: String, choice: int = -1) -> void:
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 14)
	actions.add_child(head)
	var heading := _line(game, head, title, 28, game.gold)
	heading.size_flags_horizontal = SIZE_SHRINK_BEGIN
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	var stroke := TextureRect.new()
	var texture := AtlasTexture.new()
	texture.atlas = Lettering.STROKES
	texture.region = Lettering.SWATCHES[Lettering.Paint.GOLD]
	stroke.texture = texture
	stroke.modulate = Color("e6c38bb0")
	stroke.mouse_filter = MOUSE_FILTER_IGNORE
	stroke.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stroke.size_flags_horizontal = SIZE_EXPAND_FILL
	stroke.size_flags_vertical = SIZE_SHRINK_CENTER
	stroke.custom_minimum_size.y = 3
	head.add_child(stroke)
	if choice >= 0:
		var stamp := _line(game, head, "已选", 25, Color("ffdbaf"))
		stamp.name = "ChoiceStamp"
		stamp.size_flags_horizontal = SIZE_SHRINK_END
		stamp.autowrap_mode = TextServer.AUTOWRAP_OFF
		var frame: StyleBoxFlat = game._style(Color("a43120"), Color("ee805b"), 3)
		frame.set_content_margin_all(3)
		stamp.add_theme_stylebox_override("normal", frame)
		vignette.set_stamp(stamp, choice)

static func settlement(entry: Dictionary) -> String:
	var changes := PackedStringArray()
	if int(entry.hp_change) != 0:
		changes.append("生命 %+d" % int(entry.hp_change))
	if int(entry.coins_change) != 0:
		changes.append("灯铢 %+d" % int(entry.coins_change))
	return "  ·  ".join(changes) if not changes.is_empty() else "生命和灯铢无变化"

func _panel(game: Node, parent: Container, choices: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame: StyleBoxFlat = game._style(Color("09172ad9") if choices else Color.TRANSPARENT, Color.TRANSPARENT, 6)
	frame.set_content_margin_all(16 if choices else 0)
	if choices:
		frame.border_color = Color("e5b96473")
		frame.set_border_width_all(1)
		frame.shadow_color = Color("020b1c66")
		frame.shadow_size = 12
	panel.add_theme_stylebox_override("panel", frame)
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	return content

func _line(game: Node, parent: Container, text: String, size: int, color: Color) -> Label:
	var label: Label = game._text(parent, text, size, color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_shadow_color",Color("040d19ef"))
	label.add_theme_constant_override("shadow_offset_y",2)
	return label

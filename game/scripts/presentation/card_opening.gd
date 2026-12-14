extends ColorRect
## This is a view of an already granted receipt, or a local practice draw.
## Neither path consumes cards, coins or the expedition RNG.
const UI = preload("res://scripts/presentation/card_ui.gd")
const Art = preload("res://scripts/presentation/card_style.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Effect = preload("res://scripts/presentation/shop_pack_effect.gd")
var scene: Effect
var trial := false
var deck: Array
var state: Dictionary
var quiet: bool
var rng := RandomNumberGenerator.new()
var audio_player: Node
var title: Label
var subtitle: Label
var again: Button
var leave: Button
var elapsed := 0.0
var impact := false
var previous: Control
var amount := 0
var finished := false

func setup(ids: Array, data: Dictionary, practice: bool, reduced: bool, sound: Node = null) -> void:
	name = "CardOpening"
	previous = get_viewport().gui_get_focus_owner()
	top_level = true
	z_index = 80
	color = Color("05141d")
	var cloth := TextureRect.new()
	cloth.texture = preload("res://assets/ui/battle-hand-cloth-slate.png")
	cloth.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cloth.stretch_mode = TextureRect.STRETCH_SCALE
	cloth.modulate = Color("93bbcbbd")
	cloth.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cloth)
	cloth.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	deck = ids.duplicate()
	state = data
	quiet = reduced
	trial = practice
	audio_player = sound
	rng.randomize()
	title = UI.label(self,"试抽起手牌" if trial else "收到初始卡包",44,Art.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle = UI.label(self,"",19,Art.MIST)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	again = UI.button(self,"再抽一次" if trial else "重看开包",_play)
	again.name = "Again"
	Art.button(again)
	leave = UI.button(self,"返回卡组" if trial else "查看全部卡牌",close)
	leave.name = "CloseOpening"
	Art.primary(leave)
	leave.grab_focus()
	get_viewport().size_changed.connect(_layout)
	_play()

func _layout() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	title.size = Vector2(size.x,70)
	title.position = Vector2(0,size.y*0.1)
	subtitle.size = Vector2(size.x,39)
	subtitle.position = title.position+Vector2(0,76)
	for button in [again,leave]:
		button.size = Vector2(203,54)
		button.position = Vector2(size.x/2+(-213 if button==again else 10),size.y*0.82)
	if not is_instance_valid(scene):
		return
	scene.size = size
	var width := minf(247 if trial else 218, minf(size.y*0.319,size.x*0.85/amount))
	scene.targets.clear()
	for i in amount:
		var x := (i-(amount-1)*0.5)*(width+18)
		var center := Vector2(size.x*.5+x,size.y*.515)
		scene.targets.append(Rect2(center-Vector2(width,width*1.4)/2,Vector2(width,width*1.4)))
	scene.queue_redraw()

func _play() -> void:
	if is_instance_valid(scene):
		remove_child(scene)
		scene.queue_free()
	amount = mini(3 if trial else 5,deck.size())
	var pool := deck.duplicate()
	var faces := []
	var cost := 0
	for i in amount:
		var id: String = pool.pop_at(rng.randi_range(0,pool.size()-1) if trial else 0)
		var card := Cards.owned_definition(id,state)
		cost += card.cost
		faces.append(card)
	subtitle.text = "起手 %d 张   ·   合计 %d 费   ·   试抽不影响实战牌序" % [amount,cost] if trial else "阿墨交给你 %d 张牌   ·   先看看其中 %d 张" % [deck.size(),amount]
	scene = Effect.new()
	scene.mode = "open"
	scene.type = "card"
	add_child(scene)
	move_child(scene,1)
	_layout()
	scene.display_cards(faces)
	elapsed = Effect.OPEN_TIME if quiet else (0.43 if trial else 0.0)
	impact = quiet
	if not quiet and audio_player != null:
		audio_player.play("pack_charge")
	scene.age = elapsed
	scene.queue_redraw()
	set_process(not quiet)

func _process(delta: float) -> void:
	elapsed += delta
	scene.age = minf(elapsed,Effect.OPEN_TIME)
	scene.queue_redraw()
	if not impact and elapsed>=Effect.IMPACT:
		impact = true
		if audio_player != null:
			audio_player.play("deal_paper" if trial else "pack_burst")
	if elapsed>=Effect.OPEN_TIME:
		set_process(false)

func close() -> void:
	if finished:
		return
	finished = true
	if is_instance_valid(previous) and previous.is_visible_in_tree():
		previous.grab_focus()
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		get_viewport().set_input_as_handled()
		if leave.has_focus():
			again.grab_focus()
		else:
			leave.grab_focus()

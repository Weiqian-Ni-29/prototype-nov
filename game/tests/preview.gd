extends Control
## Run this scene (F6) to art-direct the real effects without creating a run.
const River = preload("res://scripts/presentation/river_ui.gd")
const Diorama = preload("res://scripts/presentation/atlas_diorama.gd")
const Weather = preload("res://scripts/presentation/atlas_weather.gd")
const Trail = preload("res://scripts/presentation/atlas_trail.gd")
const Shutter = preload("res://scripts/presentation/stage_shutter.gd")
const Impact = preload("res://scripts/presentation/chess_impact.gd")
const Peek = preload("res://scripts/presentation/pack_preview.gd")
const Gear = preload("res://scripts/domain/gear_catalog.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const CUES := ["近击", "远击", "术法", "格挡", "退场", "胜", "败"]
const GEAR := ["ember_warden_armor","tide_weaver_accessory","rime_path_armor","stone_vow_accessory","gale_runner_armor"]
var ui := Control.new()
var stage_transition := false
var run := {"data": {"traveler": {"coat": 0}}}
var city: Diorama
var weather: Weather
var cards := ColorRect.new()
var impact := Impact.new()
var site := 0

func _ready() -> void:
	theme = Theme.new()
	preload("res://scripts/presentation/lettering.gd").install(theme)
	River.theme(theme)
	ui.theme = theme
	for layer in [ui, cards, impact]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cards.color = Color("081623b9")
	cards.hide()
	ui.resized.connect(_frame)
	_city(0)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.add_theme_stylebox_override("panel", River.sheet(10))
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var top := _row(stack)
	for i in 4:
		_button(top, Journey.DISTRICTS[i].name, _city.bind(i))
	_button(top, "点机关", _touch)
	for i in 3:
		_button(top, ["渡船","缆车","飞舟"][i], _cross.bind(i))
	var bottom := _row(stack)
	_button(bottom,"入战",_gate)
	for i in CUES.size():
		_button(bottom,CUES[i],_strike.bind(i))
	_button(bottom,"翻牌",_pack)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM,PRESET_MODE_MINSIZE)
	panel.position.y -= 13

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	return row

func _button(row: Control, label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(button)
	button.pressed.connect(action)
	River.action(button,false,19,14)

func _clear() -> void:
	cards.hide()
	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	impact.hide()

func _city(index: int) -> void:
	_clear()
	for layer in ui.get_children():
		ui.remove_child(layer)
		layer.queue_free()
	city = Diorama.new()
	ui.add_child(city)
	city.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	weather = Weather.new()
	weather.diorama = true
	ui.add_child(weather)
	weather.setup(index,false)
	var route := Trail.new()
	route.hide()
	ui.add_child(route)
	route.setup(index,0,0,weather,false)
	city.setup(index,route,weather,false)
	city.dress(city.walker,run.data.traveler.coat)
	site = 0
	_frame()

func _frame() -> void:
	if city == null or ui.size.y < 1:
		return
	var extent := city.painting.get_size()
	var fit := minf(ui.size.x/extent.x,ui.size.y/extent.y)
	weather.scale = Vector2.ONE*fit
	weather.position = (ui.size - extent*fit)*.5
	city.frame(extent*city.units*.5,fit/city.units)

func _touch() -> void:
	_clear()
	city.activate_landmark(site)
	site = (site+1)%3

func _cross(index: int) -> void:
	_clear()
	var shutter := Shutter.new()
	add_child(shutter)
	shutter.cross(self,_city.bind(index+1),Journey.DISTRICTS[index+1].name,index)

func _gate() -> void:
	_clear()
	var shutter := Shutter.new()
	add_child(shutter)
	shutter.play(self,func(): pass,"守灯人",true)

func _strike(index: int) -> void:
	_clear()
	impact.preview(Impact.MODES[index])

func _pack() -> void:
	_clear()
	var row := HBoxContainer.new()
	cards.add_child(row)
	row.anchor_left = .08
	row.anchor_right = .92
	row.anchor_top = .16
	row.anchor_bottom = .78
	var peek := Peek.new()
	var info := []
	var data := {"gear_instances":{}}
	for i in GEAR.size():
		var id := "gear:" + str(i)
		data.gear_instances[str(i)] = {"definition_id":GEAR[i], "quality":Gear.QUALITIES[i]}
		info.append(Peek.hint(id,data))
		var slot := Button.new()
		row.add_child(slot)
		slot.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
		slot.accessibility_name = info[i].caption
		slot.size_flags_horizontal = SIZE_EXPAND_FILL
		slot.pressed.connect(_flip.bind(peek,i,slot,Cards.owned_definition(id,data)))
	cards.add_child(peek)
	cards.show()
	peek.setup(row.get_children(),info,false)

func _flip(peek: Peek, index: int, slot: Button, face: Dictionary) -> void:
	if not slot.disabled:
		slot.disabled = true
		slot.tooltip_text = face.name
		peek.flip(index,face)

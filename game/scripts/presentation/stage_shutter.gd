extends Control
## Lives above both the map and encounter so that a single closed frame covers the swap.
const DOOR = preload("res://assets/atlas/gate.png")
const LATCH = preload("res://assets/audio/atlas_latch.wav")
const HISS = preload("res://assets/audio/atlas_steam.wav")
var closure := 0.0
var game: Node
var caption: String
var sound := AudioStreamPlayer.new()

func play(host: Node, action: Callable, destination: String) -> void:
	game = host
	name = "StageShutter"
	caption = destination
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = game.ui.theme
	z_index = 96
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sound)
	sound.stream = LATCH
	sound.volume_db = -9
	sound.play()
	var tween := create_tween()
	tween.tween_method(_slide, 0.0, 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.10)
	tween.tween_callback(action)
	tween.tween_interval(0.23)
	tween.tween_callback(func():
		sound.stream = HISS
		sound.volume_db = -14
		sound.play())
	tween.tween_method(_slide, 1.0, 0.0, 0.54).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		game.stage_transition = false
		queue_free())

func _exit_tree() -> void:
	sound.stop()
	sound.stream = null

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()

func _slide(value: float) -> void:
	closure = value
	queue_redraw()

func _draw() -> void:
	var half := size.x / 2.0
	var width := half * closure
	for side in 2:
		var x := width - half if side == 0 else size.x - width
		draw_texture_rect_region(DOOR, Rect2(x,0,half,size.y), Rect2(side * 836,0,836,941))
	if closure > 0.98:
		var font := get_theme_font("font","BrushHeading")
		var y := size.y * 0.47
		draw_string(font, Vector2(0,y - 19), "砂  港  邮  政", HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color("ffd384"))
		draw_string(font, Vector2(0,y + 32), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 42, Color("fff0d6"))

extends Control
## A single opaque frame owns the handoff. Timers and ambient sound are
## independent of the destination scene, which can replace the entire UI.
const DOOR = preload("res://assets/atlas/gate.png")
const LATCH = preload("res://assets/audio/atlas_latch.wav")
const HISS = preload("res://assets/audio/atlas_steam.wav")
const SLAM = preload("res://assets/audio/atlas_iron.wav")
const FIRE = preload("res://assets/audio/atlas_embers.wav")
const CROSSINGS = [preload("res://assets/audio/atlas_ferry.wav"),
	preload("res://assets/audio/atlas_cable.wav"),preload("res://assets/audio/atlas_glider.wav")]
var closure := 0.0
var game: Node
var caption: String
var battle := false
var elapsed := -1.0
var flame: ShaderMaterial
var sparks: Node2D
var audio: Array[AudioStreamPlayer] = []

func _mount(host: Node, destination: String) -> void:
	game = host
	game.stage_transition = true
	name = "StageShutter"
	caption = destination
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = game.ui.theme
	z_index = 96
	mouse_filter = Control.MOUSE_FILTER_STOP

func play(host: Node, action: Callable, destination: String, clash := false) -> void:
	_mount(host,destination)
	battle = clash
	if battle:
		var fire := ColorRect.new()
		fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flame = ShaderMaterial.new()
		flame.shader = preload("res://scripts/presentation/gate_flame.gdshader")
		fire.material = flame
		fire.hide()
		add_child(fire)
		fire.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sparks = Node2D.new()
		add_child(sparks)
		sparks.draw.connect(_draw_sparks)
		# Visible only once the leaves touch.
		fire.name = "Draft"
	_cue(LATCH,-11,0.86 if battle else 1.0)
	var tween := create_tween()
	tween.tween_method(_slide,0.0,1.0,0.36 if battle else 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_impact)
	tween.tween_interval(.32 if battle else .10)
	tween.tween_callback(action)
	tween.tween_interval(.09 if battle else .23)
	tween.tween_callback(func(): _cue(FIRE if battle else HISS,-12 if battle else -15))
	tween.tween_method(_slide,1.0,0.0,.66 if battle else .54).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_release)

func cross(host: Node, action: Callable, destination: String, district: int) -> void:
	_mount(host,destination)
	var passage := preload("res://scripts/presentation/chapter_crossing.gd").new()
	add_child(passage)
	passage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	passage.setup(district,destination,int(game.run.data.get("traveler",{}).get("coat",0)))
	passage.present(0.0)
	passage.modulate.a = 0
	_cue(CROSSINGS[district],-8)
	var tween := create_tween()
	tween.tween_property(passage,"modulate:a",1.0,.21)
	tween.parallel().tween_method(passage.present,0.0,.85,1.58)
	tween.tween_callback(action)
	tween.tween_method(passage.present,.85,1.0,.28)
	tween.parallel().tween_property(passage,"modulate:a",0.0,.28)
	tween.tween_callback(_release)

func _cue(clip: AudioStream, db: float, pitch := 1.0) -> void:
	var player := AudioStreamPlayer.new()
	audio.append(player)
	add_child(player)
	player.stream = clip
	player.volume_db = db
	player.pitch_scale = pitch
	player.play()

func _impact() -> void:
	elapsed = 0.0
	_cue(SLAM, -5.0 if battle else -14.0, 1.0 if battle else 1.14)
	if battle:
		get_node("Draft").show()
		_cue(FIRE, -16, 1.13)

func _release() -> void:
	game.stage_transition = false
	queue_free()

func _exit_tree() -> void:
	for player in audio:
		player.stop()
		player.stream = null

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if battle and elapsed >= 0:
		elapsed += delta
		flame.set_shader_parameter("elapsed",elapsed)
		flame.set_shader_parameter("closure",closure)
		sparks.queue_redraw()
		queue_redraw()

func _slide(value: float) -> void:
	closure = value
	queue_redraw()

func _draw_sparks() -> void:
	for i in 90:
		var t := elapsed - (i%13)*.012
		var life := .42 + .027*(i%19)
		if t <= 0 or t > life:
			continue
		var start := Vector2(.5, .16+fposmod(i*.3819,.75))*size
		var v := Vector2((1 if i%2 else -1)*(90+(i*137)%630),-70-(i*71)%520)
		var at := start + v*t + Vector2.DOWN * 421*t*t
		var trail := (v + Vector2.DOWN*842*t)*.014
		var tint := Color("ffd28a").lerp(Color("b44d26"),t/life)
		tint.a = 1.0 - pow(t/life,2.0)
		sparks.draw_line(at,at-trail,tint,1.3+i%3*.5,true)

func _draw() -> void:
	if closure <= 0:
		return
	var half := size.x*.5
	var width := half * closure
	var jolt := 0.0
	if battle and elapsed >= 0:
		jolt = 8.0*sin(elapsed*90)*exp(-elapsed*12)
	for side in 2:
		var x := width-half if side==0 else size.x-width
		var part := Rect2(x,-9+jolt,half,size.y+18)
		draw_texture_rect_region(DOOR,part,Rect2(side*836,0,836,941),Color("d5cebf"))
	if closure > .98:
		var font := get_theme_font("font","BrushHeading")
		var y := size.y*.47+jolt
		draw_string(font,Vector2(0,y-19),"砂 港 对 局" if battle else "砂  港  邮  政",HORIZONTAL_ALIGNMENT_CENTER,size.x,19,Color("e2b476"))
		draw_string(font,Vector2(0,y+32),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x,42,Color("f0dcbc"))

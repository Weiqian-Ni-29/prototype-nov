extends "res://scripts/presentation/sculta_stage.gd"
## The same model, clothes and idle clip are used in the field.
var courier_root := Node3D.new()
var ring: AnimationPlayer
var last_x := 0.0
var held := false

func setup_portrait(coat: int) -> void:
	name = "TravelerPortrait"
	custom_minimum_size = Vector2(54, 46)
	start_stage(7, Color("24425a"), Color("fff0ce"), Color("e8e5ff"), 0)
	viewport_3d.transparent_bg = true
	for light in space.get_children():
		if light is DirectionalLight3D:
			light.shadow_enabled = false
	center_view(Vector3(0, 1.36, 0), 1.58)
	space.add_child(courier_root)
	courier_root.rotation.y = 0.31
	animated("courier", Vector3.ZERO, "idle", courier_root).pause()
	dress(courier_root, coat)
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_ONCE
	resized.connect(func(): viewport_3d.render_target_update_mode = SubViewport.UPDATE_ONCE)

func setup(quiet: bool) -> void:
	start_stage(13,Color("24425a"),Color("fff0ce"),Color("e8e5ff"),68)
	viewport_3d.transparent_bg = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	center_view(Vector3(0,0.99,0),3.52)
	space.add_child(courier_root)
	courier_root.rotation.y = -0.25
	var player := animated("courier",Vector3.ZERO,"idle",courier_root)
	var foot := prop("base_jade",Vector3(0,-0.288,0))
	foot.scale = Vector3(1.4,1,1.4)
	prop("halo",Vector3(0,-0.083,0))
	for k in [-1,1]:
		var lamp := prop("lightpost",Vector3(k*0.91,-0.18,-0.57))
		lamp.scale = Vector3.ONE*0.92
		prop("finial",Vector3(k*0.91,0.845,-0.57)).scale = Vector3.ONE*0.3
	ring = animated("mill",Vector3(0,1.03,-1.17),"turn")
	ring.get_parent().scale = Vector3.ONE*1.207
	ring.speed_scale = 0.18
	if quiet:
		player.pause()
		ring.pause()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		held = event.pressed
		last_x = event.position.x
	if event is InputEventMouseMotion and held:
		courier_root.rotate_y((event.position.x-last_x)*0.013)
		last_x = event.position.x

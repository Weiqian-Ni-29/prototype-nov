extends "res://scripts/presentation/sculta_stage.gd"
## A mechanical tray behind the top card. The two pawls release together.
var cogs: Array[AnimationPlayer] = []

func setup() -> void:
	name = "DeckFeeder"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	start_stage(0,Color("142131"),Color("ffddad"),Color("d9e7ff"),72)
	viewport_3d.transparent_bg = true
	center_view(Vector3.ZERO,3.35)
	prop("dispenser",Vector3.ZERO)
	for k in [-1,1]:
		var motor := animated("feed",Vector3(1.206*k,-0.64,0.27),"feed")
		motor.get_parent().scale = Vector3.ONE*0.76
		motor.pause()
		cogs.append(motor)
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_ONCE
	resized.connect(func(): viewport_3d.render_target_update_mode = SubViewport.UPDATE_ONCE)
	cogs[0].animation_finished.connect(func(_clip): viewport_3d.render_target_update_mode = SubViewport.UPDATE_ONCE)

func eject() -> void:
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	for cog in cogs:
		cog.stop()
		cog.play("feed")

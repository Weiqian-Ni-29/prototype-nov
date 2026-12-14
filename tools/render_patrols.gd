extends SceneTree
## Render the same Sculta rigs used at the board into the enemy card portraits.
const Stage = preload("res://scripts/presentation/sculta_stage.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Catalog = preload("res://scripts/domain/catalog.gd")

func _initialize() -> void:
	call_deferred("render_portraits")

func render_portraits() -> void:
	for group in Journey.PATROLS:
		for id in group:
			var stage := Stage.new()
			root.add_child(stage)
			stage.size = Vector2(384,384)
			stage.start_stage(14, Color(Catalog.ENEMIES[id].color).darkened(.67), Color("ffdfa8"), Color("c8ddff"), 0)
			var animal: bool = id in ["dock_crab", "coal_beetle", "cloud_hound"]
			var elite: bool = id.ends_with("_elite")
			stage.center_view(Vector3(0, .86 if animal else 1.26, .21 if animal else 0), 2.3 if animal else 2.17 if elite else 1.96)
			var actor := Node3D.new()
			stage.space.add_child(actor)
			actor.rotation.y = -.22 if animal else .28
			var rig := stage.animated(id, Vector3.ZERO, "idle", actor)
			rig.pause()
			stage.prop("halo", Vector3(0,.94,-.98)).rotation.x = PI*.5
			await process_frame
			await process_frame
			RenderingServer.force_draw()
			var image := stage.viewport_3d.get_texture().get_image()
			if image == null or image.get_width() != 384 or image.save_png("res://assets/portraits/enemies/%s.png" % id) != OK:
				push_error("Portrait render failed for " + id)
				quit(1)
				return
			stage.queue_free()
			await process_frame
	print("Rendered all four patrols.")
	quit()

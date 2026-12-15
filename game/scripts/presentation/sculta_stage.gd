extends SubViewportContainer
## Orthographic stage under the game's regular controls. Camera sizing uses
## canvas units so HIDPI and a resized window obey the same projection.
var viewport_3d := SubViewport.new()
var space := Node3D.new()
var camera := Camera3D.new()
var pitch: float
var meshes := {}
var batches := {}
var finishes := {}

func start_stage(angle: float, sky: Color, sun: Color, ambient: Color, shadow_range: float) -> void:
	pitch = deg_to_rad(angle)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	viewport_3d.own_world_3d = true
	# SubViewports own their MSAA state, independent of the main window.
	viewport_3d.msaa_3d = Viewport.MSAA_4X
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport_3d)
	viewport_3d.gui_disable_input = true
	viewport_3d.add_child(space)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = 0.53
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.rotation.x = -pitch
	camera.far = 140.0
	space.add_child(camera)
	center_view(Vector3.ZERO, 18.0)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-51, -37, 0)
	key.light_color = sun
	key.light_energy = 0.89
	key.shadow_enabled = true
	key.shadow_opacity = 0.74
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = shadow_range
	space.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28, 144, 0)
	rim.light_color = sky.lightened(0.55)
	rim.light_energy = 0.37
	space.add_child(rim)

func center_view(target: Vector3, height: float) -> void:
	camera.position = target + camera.basis.z * 55.0
	camera.size = maxf(0.1, height)

func scene_for(id: String) -> Node3D:
	var packed: PackedScene = load("res://assets/sculta/" + id + ".glb")
	var instance: Node3D = packed.instantiate()
	# All surfaces share three finishes, including animated parts. Do not
	# depend on the importer's per-surface vertex color switch.
	for part in instance.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var original: Material = part.mesh.surface_get_material(i)
			if original is ShaderMaterial:
				continue
			var key := original.resource_name
			if not finishes.has(key):
				var finish := ShaderMaterial.new()
				finish.shader = preload("res://scripts/presentation/lacquer.gdshader")
				finish.set_shader_parameter("brass",key.begins_with("metal"))
				finish.set_shader_parameter("lantern",key.begins_with("light"))
				finishes[key] = finish
			part.mesh.surface_set_material(i,finishes[key])
	return instance

func geometry(id: String) -> Mesh:
	if not meshes.has(id):
		var source := scene_for(id)
		var part: MeshInstance3D = source.find_children("*","MeshInstance3D",true,false)[0]
		meshes[id] = part.mesh
		source.free()
	return meshes[id]

func dress(actor: Node3D, coat: int) -> void:
	var dye := Color(preload("res://scripts/domain/traveler.gd").COLORS[coat])
	for mesh in actor.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(i) as ShaderMaterial
			# Several parts of the rig share the same base material. Hold each
			# dye until the viewport is gone, including during a wardrobe swap.
			var key := "coat_%d_%d" % [coat,original.get_instance_id()]
			if not finishes.has(key):
				var finish := original.duplicate() as ShaderMaterial
				finish.set_shader_parameter("livery",dye)
				finishes[key] = finish
			mesh.set_surface_override_material(i,finishes[key])

func prop(id: String, at: Vector3, parent: Node3D = space) -> MeshInstance3D:
	var child := MeshInstance3D.new()
	child.mesh = geometry(id)
	child.position = at
	parent.add_child(child)
	return child

func place(id: String, at: Vector3, dimensions := Vector3.ONE, orientation := Basis.IDENTITY) -> void:
	if not batches.has(id):
		batches[id] = []
	batches[id].append(Transform3D(orientation * Basis.from_scale(dimensions), at))

func finish_batches() -> void:
	for id in batches:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = geometry(id)
		batch.instance_count = batches[id].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, batches[id][i])
		var group := MultiMeshInstance3D.new()
		group.name = id
		group.multimesh = batch
		space.add_child(group)
	batches.clear()

func animated(id: String, at: Vector3, clip: String, parent: Node3D = space) -> AnimationPlayer:
	var rig := scene_for(id)
	rig.position = at
	parent.add_child(rig)
	var player: AnimationPlayer = rig.find_children("*","AnimationPlayer",true,false)[0]
	for action in ["idle","walk","turn"]:
		if player.has_animation(action):
			player.get_animation(action).loop_mode = Animation.LOOP_LINEAR
	player.play(clip)
	player.advance(0.0)
	return player

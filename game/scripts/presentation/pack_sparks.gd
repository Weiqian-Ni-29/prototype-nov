extends CPUParticles2D
## Small flecks of foil. The emitter is local to the card row so a skipped
## animation, page change or closed shop also disposes of its particles.
static var fleck: Texture2D

static func _texture() -> Texture2D:
	if fleck == null:
		var pixels := Image.create(11,15,false,Image.FORMAT_RGBA8)
		for y in 15:
			for x in 11:
				var d := absf(x-5.)/4. + absf(y-7.)/6.
				var alpha := 1. if d<.55 else .36 * maxf(0.,1.6-d)
				pixels.set_pixel(x,y,Color(1,1,1,alpha))
		fleck = ImageTexture.create_from_image(pixels)
	return fleck

func light(host: CanvasItem, bounds: Rect2, clue: Dictionary, burst: bool) -> void:
	name = "FoilBurst" if burst else "EdgeDust"
	var small := bounds.size.x < 138.
	var factor := .66 if small else 1.
	var tier := int(clue.get("quality",0))
	texture = _texture()
	position = bounds.get_center()
	z_index = 1
	one_shot = burst
	amount = (12 + tier*3) if burst else (5 + tier)
	lifetime = .39 if burst else .83
	preprocess = 0. if burst else .48
	explosiveness = .94 if burst else 0.
	local_coords = not burst
	emission_shape = EMISSION_SHAPE_POINTS
	var points := PackedVector2Array()
	var edge := bounds.size.x*.5
	if not burst:
		edge *= 1.04 if small else 1.09
	edge += 2. if small else 5.
	for side in [-1,1]:
		for i in 12:
			var y := bounds.size.y * (float(i)/11.-.5)
			points.append(Vector2(side*edge,y))
	emission_points = points
	direction = Vector2.UP
	spread = 62. if burst else 12.
	gravity = Vector2(0,295.*factor) if burst else Vector2.ZERO
	initial_velocity_min = factor * (110. if burst else 25.)
	initial_velocity_max = factor * (218. if burst else 55.)
	damping_min = factor * (30. if burst else 2.)
	damping_max = factor * (72. if burst else 8.)
	angular_velocity_min = -165. if burst else -28.
	angular_velocity_max = -angular_velocity_min
	scale_amount_min = factor*.44
	scale_amount_max = factor*(1.12 if burst else .84)
	color = clue.color
	color_ramp = Gradient.new()
	color_ramp.offsets = PackedFloat32Array([0.,.16,.48,1.])
	color_ramp.colors = PackedColorArray([Color(1,1,1,1. if burst else 0.), Color.WHITE,
		Color(1,1,1,.87), Color(1,1,1,0.)])
	var foil := CanvasItemMaterial.new()
	foil.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = foil
	if burst:
		finished.connect(queue_free)
	host.add_child(self)
	emitting = true

func settle() -> void:
	emitting = false
	if not is_visible_in_tree():
		queue_free()
		return
	var fade := create_tween()
	fade.tween_property(self,"modulate:a",0.,.19)
	fade.tween_callback(queue_free)

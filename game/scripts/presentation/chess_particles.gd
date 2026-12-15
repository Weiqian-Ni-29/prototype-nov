extends CPUParticles2D
## One local burst. The attack owns its particles, including during cancellation.
const HIT_TIME := 0.29
static var _fleck: ImageTexture

func burst(kind: String, tint: Color, heading: Vector2, secondary := false) -> void:
	emitting = false
	one_shot = true
	local_coords = true
	use_fixed_seed = true
	seed = 137 if secondary else 317
	texture = _brush_tip()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	explosiveness = 0.93
	lifetime_randomness = 0.22
	particle_flag_align_y = true
	direction = heading
	scale_amount_min = 0.36
	scale_amount_max = 0.83
	color_ramp = Gradient.new()
	color_ramp.set_color(0, tint.lerp(Color.WHITE, 0.52))
	color_ramp.set_color(1, Color(tint, 0.0))
	color_ramp.add_point(0.63 if kind in ["victory", "defeat"] else 0.46, tint)
	match kind:
		"cast":
			# Pull motes from a ring into the caster's hand during the wind-up.
			name = "CastMotes"
			amount = 8
			lifetime = 0.20
			gravity = Vector2.ZERO
			emission_shape = EMISSION_SHAPE_SPHERE_SURFACE
			emission_sphere_radius = 39
			radial_accel_min = -2600
			radial_accel_max = -2200
			tangential_accel_min = 620
			tangential_accel_max = 810
			scale_amount_max = 0.56
		"minor", "victory", "defeat":
			name = "FallingInk"
			_fall(kind)
		_:
			name = "StrikeSparks"
			amount = 10 if kind == "melee" else 6 if kind == "block" else 12
			lifetime = HIT_TIME
			direction = -heading if kind == "block" else heading.rotated(0.88) if kind == "melee" else heading
			spread = 180 if kind == "spell" else 27 if kind == "ranged" else 54
			emission_shape = EMISSION_SHAPE_SPHERE
			emission_sphere_radius = 13
			initial_velocity_min = 285
			initial_velocity_max = 525
			damping_min = 380
			damping_max = 520
			gravity = Vector2.DOWN * 310 if kind != "spell" else Vector2.ZERO
	if secondary:
		amount = ceili(amount * 0.5)
	emitting = true

func _fall(kind: String) -> void:
	var last := kind != "minor"
	if last:
		# Keep the commander fragments below the verdict and its dark wash.
		show_behind_parent = true
		self_modulate = Color(1.6, 1.6, 1.6)
	amount = 22 if last else 10
	lifetime = 0.83 if last else 0.34
	explosiveness = 0.84
	direction = Vector2.DOWN if kind == "defeat" else Vector2.UP
	spread = 134
	emission_shape = EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 24
	initial_velocity_min = 85 if last else 145
	initial_velocity_max = 198 if last else 265
	gravity = direction * (110 if last else 240)
	particle_flag_align_y = false
	angle_min = -180
	angle_max = 180
	angular_velocity_min = -390
	angular_velocity_max = 390
	# Folds of dark paper mixed in with the lit faces.
	color_initial_ramp = Gradient.new()
	color_initial_ramp.set_color(0, Color("081826"))
	color_initial_ramp.add_point(0.29, Color("142434"))
	color_initial_ramp.add_point(0.31, Color.WHITE)

static func _brush_tip() -> ImageTexture:
	if _fleck == null:
		var ink := Image.create_empty(10, 24, false, Image.FORMAT_RGBA8)
		for y in 24:
			var t := y / 23.0
			var width := 4.0 * minf(t / 0.32, (1.0 - t) / 0.68)
			for x in 10:
				var offset := x - (3.5 + 2.0 * t)
				var alpha := clampf(width - absf(offset) + 0.5, 0, 1)
				ink.set_pixel(x, y, Color(1, 1, 1, alpha * (0.68 if offset < 0 else 1.0)))
		_fleck = ImageTexture.create_from_image(ink)
	return _fleck

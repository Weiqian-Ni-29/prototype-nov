extends Node3D
## Chart coordinates are in the original painting, including on double-size
## routes. Keep the emitters in the stage so roofs can occlude distant drift.
const FLASH := [Color("ffdb87"),Color("b4efe7"),Color("ffb36a"),Color("fff1bc")]
var currents: Array[CPUParticles3D] = []
var burst: CPUParticles3D
var soft := GradientTexture2D.new()
var material := StandardMaterial3D.new()
var haze: StandardMaterial3D

func setup(city) -> void:
	name = "DistrictAir"
	var radial := Gradient.new()
	radial.offsets = PackedFloat32Array([0,.20,.56,1])
	radial.colors = PackedColorArray([Color.WHITE,Color("ffffffee"),Color("ffffff47"),Color("ffffff00")])
	soft.gradient = radial
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(.5,.5)
	soft.fill_to = Vector2(1,.5)
	material.albedo_texture = soft
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	haze = material.duplicate()
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	var u: float = city.units
	match city.chapter:
		0:
			_flow("LanternFlies",city.point(Vector2(403,349),5),u,42,4.3,
				Vector2(248,42),Vector2(8,9),Color("ffcb71d9"),Vector3(.39,.86,.08),31)
			_flow("Brine",city.point(Vector2(1118,638),2),u,22,6.2,
				Vector2(350,122),Vector2(188,61),Color("bedbdc25"),Vector3(-.97,.22,0),14)
		1:
			# A sloping sheet crosses the whole canyon. Start high enough
			# that the fade-in stays above the visible area.
			var rain := _flow("Rain",city.point(Vector2(1011,-135),28),u,438,1.68,
				Vector2(1100,85),Vector2(3.4,33),Color("cfeeea91"),Vector3(-4.3,-19.9,0),1.6)
			rain.initial_velocity_min = 18.8*u
			rain.initial_velocity_max = 23.5*u
			rain.angle_min = 12
			rain.angle_max = 16
			for at in [Vector2(952,454),Vector2(436,899)]:
				_flow("Falls",city.point(at,-.35),u,22,2.2,
					Vector2(66,11),Vector2(117,74),Color("c6e1da20"),Vector3(.56,.73,0),46)
		2:
			for at in [Vector2(255,219),Vector2(715,714),Vector2(1589,528)]:
				var ash := _flow("Cinders",city.point(at,4),u,30,2.75,
					Vector2(85,14),Vector2(6,12),Color("ffb566eb"),Vector3(.24,1.94,0),22)
				ash.gravity = Vector3(.19,-.24,0)*u
				ash.angular_velocity_min = -105
				ash.angular_velocity_max = 105
		3:
			_flow("StarDust",city.point(Vector2(837,489),6),u,111,6.8,
				Vector2(856,430),Vector2(9,9),Color("ffe6a5cd"),Vector3(.24,.28,.03),39)
			_flow("ClockDust",city.point(Vector2(1338,307),7),u,43,3.7,
				Vector2(173,147),Vector2(5,12),Color("ffdc8faf"),Vector3(-.35,.86,0),29)
	burst = _flow("Touch",Vector3.ZERO,u,24,.89,Vector2(7,4),Vector2(9,13),
		FLASH[city.chapter],Vector3(0,3.85,0),68,true)
	burst.explosiveness = .91
	burst.gravity = Vector3(0,-8.7,0)*u
	active(not city.reduced)

func _flow(id: String, origin: Vector3, u: float, count: int, duration: float, area: Vector2,
		size_px: Vector2, tint: Color, velocity: Vector3, spread: float, once := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = id
	p.emitting = false
	p.one_shot = once
	p.position = origin
	p.amount = count
	p.lifetime = duration
	p.local_coords = true
	p.preprocess = 0 if once else duration
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(area.x,area.y,area.y*.55)*u/48.0
	p.gravity = Vector3.ZERO
	p.direction = velocity.normalized()
	p.spread = spread
	p.initial_velocity_min = velocity.length()*u*.68
	p.initial_velocity_max = velocity.length()*u*1.28
	p.scale_amount_min = .61
	p.scale_amount_max = 1.28
	p.color_ramp = Gradient.new()
	p.color_ramp.offsets = PackedFloat32Array([0,.12,.49,1])
	p.color_ramp.colors = PackedColorArray([Color(tint,0),tint,Color(tint,tint.a*.8),Color(tint,0)])
	var quad := QuadMesh.new()
	quad.size = size_px*u/48.0
	quad.material = haze if id in ["Falls","Brine"] else material
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	if not once:
		currents.append(p)
	return p

func active(enabled: bool) -> void:
	visible = enabled
	for layer in currents:
		layer.emitting = enabled
	if not enabled:
		burst.emitting = false
		burst.hide()

func pulse(origin: Vector3) -> void:
	if visible:
		burst.position = origin
		burst.show()
		burst.restart()

extends Control
## A short tracking shot between districts. The shutter owns time, input and
## audio. Sampling here includes each imported clip, even on a skipped frame.
const Stage = preload("res://scripts/presentation/sculta_stage.gd")
const Type = preload("res://scripts/presentation/lettering.gd")
const SKY := ["mud", "canopy", "clock"]
const ORIGINS := ["退潮船坞", "悬瀑疗城", "悬秤矿都"]
const TRAVEL := ["乘船前往", "乘缆车前往", "乘飞舟前往"]
const COPPER := Color("9a6842")
const WOOD := Color("512e24")
const IRON := Color("29313b")
const CREAM := Color("dbc593")
var district: int
var caption: String
var progress := 0.0
var stage := Stage.new()
var craft := Node3D.new()
var cabin: Node3D
var coast := Node3D.new()
var near := Node3D.new()
var air := Node2D.new()
var clips: Array[AnimationPlayer] = []
var jets: Array[CPUParticles3D] = []
var water: ShaderMaterial
var returning: MeshInstance3D
var pulley: AnimationPlayer
var ribbons: ImmediateMesh
var exhaust: StandardMaterial3D
var frame: TextureRect
var shade := GradientTexture2D.new()
var finishes := {}

func setup(chapter: int, destination: String, coat: int) -> void:
	name = "ChapterCrossing"
	district = chapter
	caption = destination
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame = TextureRect.new()
	frame.texture = load("res://assets/atlas/%s.png" % SKY[district])
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.modulate = [Color("9e9ba1"),Color("82989c"),Color("a7a5ae")][district]
	add_child(frame)
	add_child(stage)
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.start_stage(9,Color("364154"),Color("ffe1b0"),Color("adc0de"),18)
	stage.viewport_3d.transparent_bg = true
	# Grade this viewport alone. The meshes are also used on the map.
	var wash := ShaderMaterial.new()
	wash.shader = Shader.new()
	wash.shader.code = """
shader_type canvas_item;
uniform float saturation = .68;
void fragment() {
	float light = dot(COLOR.rgb,vec3(.22,.68,.10));
	COLOR.rgb = mix(vec3(light),COLOR.rgb,saturation) * vec3(.91,.89,.91) + vec3(.019,.025,.032);
}
"""
	stage.material = wash
	if district == 2:
		var dusk := ShaderMaterial.new()
		dusk.shader = wash.shader
		dusk.set_shader_parameter("saturation",.42)
		frame.material = dusk
	stage.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	stage.camera.fov = 36
	stage.camera.position = [Vector3(0,2.29,7.56),Vector3(0,.73,8.96),Vector3(0,2.59,6.7)][district]
	stage.camera.look_at([Vector3(0,1.14,0),Vector3(0,-.17,0),Vector3(0,.57,0)][district])
	stage.space.add_child(craft)
	cabin = craft
	stage.space.add_child(coast)
	stage.space.add_child(near)
	match district:
		0: _ferry()
		1: _cable()
		2: _glider()
	_particles()
	var rider := Node3D.new()
	cabin.add_child(rider)
	rider.position = [Vector3(1.11,.534,.216),Vector3(1.38,-2.431,.16),Vector3.ZERO][district]
	rider.scale = Vector3.ONE * [.443,.735,.773][district]
	rider.rotation.y = [.77,.64,.65][district]
	_clip("courier","idle",rider)
	stage.dress(rider,coat)
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0,.19,.57,.79,1])
	shade.gradient.colors = PackedColorArray([Color("0d172685"),Color("17233108"),Color("18203500"),Color("0e1b3055"),Color("091324fa")])
	shade.fill_to = Vector2(0,1)
	shade.width = 4
	shade.height = 120
	add_child(air)
	air.draw.connect(_draw_air)
	resized.connect(_frame_shot)
	present(0)

func _clip(model: String, motion: String, owner: Node3D) -> AnimationPlayer:
	var clip := stage.animated(model,Vector3.ZERO,motion,owner)
	clip.pause()
	clips.append(clip)
	return clip

func _particles() -> void:
	match district:
		0:
			# A low band of spray breaks off the near side of the bow.
			_jet(Vector3(1.41,.205,.32),Vector3(-1.87,2.12,1.04),Vector3(-.4,-7.4,.1),
				54,.73,.055,Color("def4f5e5"))
			var mist := _jet(Vector3(1.05,.21,.43),Vector3(-2.2,.51,.45),Vector3(0,-.95,0),
				27,.94,.274,Color("d4edf037"))
			mist.spread = 9
		1:
			# A few warm filings flick off the wheel at the running cable.
			var flecks := _jet(Vector3(-.154,-.044,.796),Vector3(-2.18,.34,.3),Vector3(0,-5.2,0),
				13,.49,.048,Color("ffd596fa"))
			flecks.randomness = .87
		2:
			for side in [-1,1]:
				var dust := _jet(Vector3(-1.43,-.02,.72*side),Vector3(-2.45,.15,.37*side),
					Vector3(.65,1.54,0),31,1.08,.054,Color("ffe1abde"))
				dust.tangential_accel_min = -.81
				dust.tangential_accel_max = .81

func _jet(at: Vector3, velocity: Vector3, gravity: Vector3, count: int, seconds: float,
		diameter: float, tint: Color) -> CPUParticles3D:
	# Local flow follows the model independently of the changing camera.
	# No collision, per-particle scene nodes or shadow maps are needed.
	var jet := CPUParticles3D.new()
	jet.position = at
	jet.local_coords = true
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.use_fixed_seed = true
	jet.seed = 2711 + jets.size()
	jet.speed_scale = 0
	jet.amount = count
	jet.lifetime = seconds
	jet.lifetime_randomness = .27
	jet.direction = velocity.normalized()
	jet.initial_velocity_min = velocity.length()*.67
	jet.initial_velocity_max = velocity.length()*1.19
	jet.gravity = gravity
	jet.spread = 17
	jet.scale_amount_min = .42
	jet.scale_amount_max = 1.18
	jet.color_ramp = Gradient.new()
	jet.color_ramp.offsets = PackedFloat32Array([0,.1,.35,1])
	jet.color_ramp.colors = PackedColorArray([Color(tint,0),tint,tint,Color(tint,0)])
	var dot := GradientTexture2D.new()
	dot.width = 24
	dot.height = 24
	dot.gradient = Gradient.new()
	dot.gradient.offsets = PackedFloat32Array([0,.43,1])
	dot.gradient.colors = PackedColorArray([Color.WHITE,Color("ffffffec"),Color("ffffff00")])
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(.5,.5)
	dot.fill_to = Vector2(1,.5)
	var surface := StandardMaterial3D.new()
	surface.albedo_texture = dot
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	surface.billboard_keep_scale = true
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.vertex_color_use_as_albedo = true
	jet.mesh = QuadMesh.new()
	jet.mesh.size = Vector2.ONE * diameter
	jet.mesh.material = surface
	craft.add_child(jet)
	jets.append(jet)
	return jet

func _prop(owner: Node3D, model: String, at: Vector3, factor: float) -> MeshInstance3D:
	var mesh := stage.prop(model,at,owner)
	mesh.scale = Vector3.ONE * factor
	return mesh

# All rigging and bearings use the same few small meshes and matte finishes.
func _rod(owner: Node3D, start: Vector3, end: Vector3, radius: float, tint: Color) -> void:
	var bar := MeshInstance3D.new()
	if not finishes.has(tint):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = tint
		surface.roughness = .77
		var tube := CylinderMesh.new()
		tube.radial_segments = 10
		tube.rings = 0
		tube.top_radius = 1.0
		tube.bottom_radius = 1.0
		tube.height = 1.0
		tube.material = surface
		finishes[tint] = tube
	bar.mesh = finishes[tint]
	bar.position = (start+end)*.5
	bar.quaternion = Quaternion(Vector3.UP,start.direction_to(end))
	bar.scale = Vector3(radius,start.distance_to(end),radius)
	owner.add_child(bar)

func _ferry() -> void:
	var boat := _clip("junk","turn",craft)
	# Keep the deck, passenger and rigging parented to the rocking hull.
	var hull := boat.get_parent().find_child("Hull",true,false) as Node3D
	cabin = hull
	for side in [-1,1]:
		_rod(hull,Vector3(.59,2.16,0),Vector3(-1.41,.59,.32*side),.009,WOOD)
		_rod(hull,Vector3(.59,2.16,0),Vector3(1.53,.607,-.178*side),.008,WOOD)
		_rod(hull,Vector3(-1.4,.568,.367*side),Vector3(1.36,.554,.367*side),.022,COPPER)
		for i in 7:
			var foot := Vector3(-1.19+i*.4,.466,.38*side)
			_rod(hull,foot,foot+Vector3.UP*.146,.019,WOOD)
	_prop(hull,"quay_cargo",Vector3(-1.11,.489,.113),.29)
	_prop(hull,"red_pennant",Vector3(.592,2.033,0),.25)
	for i in 4:
		var base := Vector3(-.686+.293*i,.58,.381)
		_rod(hull,base,base+Vector3.UP*.22,.023,WOOD)
		if i < 3:
			_rod(hull,base+Vector3(.14,.095,0),base+Vector3(.14,.095,.024),.083,COPPER)
			_rod(hull,base+Vector3(.14,.095,.024),base+Vector3(.14,.095,.048),.063,CREAM)
	for i in 4:
		var base := Vector3(.61,1.10+i*.247,.035)
		_rod(hull,base,base+Vector3(.84-i*.216,.092,0),.009,COPPER)
	for i in 7:
		_rod(hull,Vector3(-1.15+i*.352,.306,.365),Vector3(-1.15+i*.352,.306,.398),.028,COPPER)
	for i in 9:
		var p := Vector3(-8+2*i,0,-4.93)
		_prop(coast,"pier",p+Vector3.UP*.55,.66)
		_prop(coast,"boardwalk",p+Vector3.UP*.53,1).scale = Vector3(2.01,.43,.78)
		if i%3 == 1:
			_prop(coast,"lightpost",p+Vector3.UP*.52,.53)
		elif i % 3 == 0:
			_prop(coast,"quay_cargo",p+Vector3.UP*.54,.44)
	_prop(near,"pier",Vector3(0,.47,3.67),1.11)
	_prop(near,"mooring_chain",Vector3(0,.36,3.67),.78)
	_sea()

func _sea() -> void:
	# A real waterline cuts the hull. The sun glints between two moving
	# wave trains and the wake follows the boat in world space.
	var surface := MeshInstance3D.new()
	surface.mesh = PlaneMesh.new()
	surface.mesh.size = Vector2(40,18)
	surface.mesh.subdivide_width = 92
	surface.mesh.subdivide_depth = 70
	surface.position = Vector3(0,.179,3.24)
	water = ShaderMaterial.new()
	water.shader = Shader.new()
	water.shader.code = """
shader_type spatial;
render_mode unshaded;
uniform float phase;
uniform vec2 boat;
varying vec2 p;
void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	VERTEX.y += .026*sin(p.x*4.2 + p.y*2.8 + phase*5.) + .014*cos(p.y*5.2-phase*7.);
}
void fragment(){
	vec2 local = p - boat;
	float b = sin(p.y*48. + p.x*3. + phase*9.) + .7*sin(p.x*8.-phase*4.+sin(20.*p.y));
	float light = smoothstep(.56,1.45,b) * exp(-abs(p.x-3.6+.29*p.y)*.72);
	float distance_back = 1.33 - local.x;
	float trail = abs(abs(local.y)-(.32+.22*distance_back+.114*b));
	float foam = (1.-smoothstep(.033,.24,trail)) * smoothstep(0.,.62,distance_back) *
		(1.-smoothstep(1.54,5.,distance_back)) * (.54+.25*b);
	foam += .31*(1.-smoothstep(.01,.3,abs(abs(local.y)-.48+.05*b))) *
		(1.-smoothstep(1.1,2.6,abs(local.x)));
	vec3 color = mix(vec3(.09,.16,.20),vec3(.43,.37,.31),1.-smoothstep(-9.,2.,p.y));
	color *= .98+.08*b;
	color += vec3(.53,.29,.11)*light;
	ALBEDO = mix(color,vec3(.98,.87,.69),clamp(foam,0.,1.));
}
"""
	surface.material_override = water
	stage.space.add_child(surface)

func _cable() -> void:
	_prop(craft,"cable_car",Vector3.ZERO,2.09)
	# Open observation deck, supported from the lower frame of the car.
	for side in [-1,1]:
		var base := Vector3(1.844,-2.472,.61*side)
		_rod(craft,base,base+Vector3.UP*.597,.037,WOOD)
		_rod(craft,base+Vector3.UP*.579,Vector3(.875,-1.893,.61*side),.026,COPPER)
		_rod(craft,base,Vector3(.856,-2.44,.61*side),.055,IRON)
		_rod(craft,Vector3(0,0,.46*side),Vector3(.953,-.768,.623*side),.029,IRON)
	_rod(craft,Vector3(1.844,-1.895,-.62),Vector3(1.844,-1.895,.62),.029,COPPER)
	var deck := _prop(craft,"boardwalk",Vector3(1.323,-2.426,0),1.0)
	deck.scale = Vector3(1.14,.68,1.4)
	for side in [-1,1]:
		for x in [-.963,.963]:
			_rod(craft,Vector3(x,-2.34,.706*side),Vector3(x,-.737,.706*side),.049,WOOD)
		_rod(craft,Vector3(-1.022,-.887,.698*side),Vector3(1.022,-.887,.698*side),.06,WOOD)
		_rod(craft,Vector3(-1.045,-.818,.764*side),Vector3(1.045,-.818,.764*side),.019,COPPER)
		_rod(craft,Vector3(.13,.003,.49*side),Vector3(-.96,-.769,.623*side),.032,IRON)
	_rod(craft,Vector3(0,0,.509),Vector3(0,0,.568),.124,IRON)
	_rod(craft,Vector3(0,0,.564),Vector3(0,0,.596),.089,COPPER)
	_rod(craft,Vector3(0,0,.592),Vector3(0,0,.614),.034,CREAM)
	var spindle := Node3D.new()
	craft.add_child(spindle)
	spindle.position.z = .733
	spindle.scale = Vector3.ONE*.193
	pulley = _clip("mill","turn",spindle)
	for i in 7:
		var x := i*.276-.82
		_rod(craft,Vector3(x,-1.921,.718),Vector3(x,-1.921,.747),.027,CREAM)
	for depth in [-.46,.46]:
		_rod(stage.space,Vector3(-16,-2.8,depth),Vector3(16,5.2,depth),.021,IRON)
		_rod(stage.space,Vector3(-16,-4.54,-4+depth*.66),Vector3(16,3.46,-4+depth*.66),.016,IRON)
	returning = _prop(stage.space,"cable_car",Vector3.ZERO,1.39)
	_prop(near,"hanging_fern",Vector3(0,3.32,3.08),.84)

func _glider() -> void:
	_clip("skiff","glide",craft).get_parent().rotation.y = 1.18
	for side in [-1,1]:
		_rod(craft,Vector3(.21,-.121,.31*side),Vector3(-1.23,-.043,.67*side),.043,COPPER)
		_rod(craft,Vector3(-1.23,-.043,.67*side),Vector3(-1.37,.235,.74*side),.026,CREAM)
		_prop(craft,"finial",Vector3(-1.23,-.03,.67*side),.45).rotation.y = PI*.5
		_rod(craft,Vector3(.2,-.118,.31*side),Vector3(1.09,.04,.03*side),.062,COPPER)
		_rod(craft,Vector3(-1.06,-.084,.58*side),Vector3(-1.39,-.023,.71*side),.099,IRON)
		_rod(craft,Vector3(-1.39,-.023,.71*side),Vector3(-1.42,-.018,.72*side),.076,CREAM)
	_prop(craft,"finial",Vector3(1.02,.014,0),.49).rotation.y = PI*.5
	_prop(coast,"wind_gallery",Vector3(-6.22,-4.16,-3.6),1.16)
	_prop(near,"meridian_ring",Vector3(0,-2.32,2.81),1.72)
	var streams := MeshInstance3D.new()
	ribbons = ImmediateMesh.new()
	streams.mesh = ribbons
	exhaust = StandardMaterial3D.new()
	exhaust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	exhaust.vertex_color_use_as_albedo = true
	exhaust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	exhaust.cull_mode = BaseMaterial3D.CULL_DISABLED
	streams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	craft.add_child(streams)

func _slipstream(t: float) -> void:
	# Attach thin, tapering ribbons in the local space of the two brass hubs.
	ribbons.clear_surfaces()
	for side in [-1,1]:
		ribbons.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,exhaust)
		for i in 25:
			var u := i/24.0
			var p := Vector3(-1.414-u*2.27,-.018-u*.22+u*.087*sin(t*22-14*u),side*(.72+.31*u))
			var span := Vector3.UP*(.064+.017*sin(41*u-19*t))*(1-u)
			ribbons.surface_set_color(Color("ffda94",.86*(1-u)))
			ribbons.surface_add_vertex(p-span)
			ribbons.surface_add_vertex(p+span)
		ribbons.surface_end()

func _frame_shot() -> void:
	frame.size = size * 1.09
	frame.position = Vector2(-size.x*(.015+.056*progress),-size.y*(.069-.046*progress))

func present(fraction: float) -> void:
	var last := progress
	progress = clampf(fraction,0,1)
	var t := progress
	for jet in jets:
		if t < last:
			jet.restart(true)
		jet.request_particles_process((t-last if t >= last else t)*1.8)
	for clip in clips:
		clip.seek(fposmod(t*(9.0 if clip == pulley else 1.8),clip.current_animation_length),true)
	_frame_shot()
	coast.position.x = lerpf(1.17,-1.17,t)
	near.position.x = lerpf(4.66,-4.66,t)
	match district:
		0:
			craft.position = Vector3(lerpf(-1.07,1.43,t),0,.29*sin(t*PI))
			water.set_shader_parameter("phase",t*1.8)
			water.set_shader_parameter("boat",Vector2(craft.position.x,craft.position.z))
		1:
			var x := lerpf(-2.22,1.49,t)
			craft.position = Vector3(x,1.2+.25*x,0)
			craft.rotation.z = .046*sin(t*TAU*1.3)
			var other := lerpf(5.7,-5.6,t)
			returning.position = Vector3(other,-.54+.25*other,-4)
			returning.rotation.z = .06*cos(t*TAU)
		2:
			_slipstream(t)
			craft.position = Vector3(lerpf(-1.63,1.73,t),lerpf(-.69,.71,t)+.12*sin(t*TAU),.87*sin(t*PI)-.54)
			craft.rotation = Vector3(.11*sin(t*TAU),.18+.19*cos(t*PI),.10+.06*cos(t*TAU))
	air.queue_redraw()

func _draw_air() -> void:
	air.draw_texture_rect(shade,Rect2(Vector2.ZERO,size),false)
	if district > 0:
		for i in (74 if district == 1 else 28):
			var p := Vector2(fposmod(i*131.7-progress*(168 if district == 1 else 602),size.x),
				fposmod(i*79.72+progress*(909 if district == 1 else 182),size.y))
			if district == 1:
				air.draw_line(p,p+Vector2(-3,16),Color("ecf9ff36"),1.2,true)
			else:
				air.draw_circle(p,1.6+.65*sin(i+progress*TAU),Color("ffe5ad96"),true,-1,true)
	var left := Vector2(size.x*.063,size.y*.862)
	var small: String = ORIGINS[district] + "    ·    " + TRAVEL[district]
	air.draw_string_outline(Type.WRITING,left+Vector2(0,-32),small,HORIZONTAL_ALIGNMENT_LEFT,-1,22,5,Color("0c14248a"))
	air.draw_string_outline(Type.BRUSH,left+Vector2(0,36),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,58,6,Color("0c14248a"))
	air.draw_string(Type.WRITING,left+Vector2(0,-32),small,HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("f3cb87"))
	air.draw_string(Type.BRUSH,left+Vector2(0,36),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,58,Color("fff1cf"))

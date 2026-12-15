extends Node2D
## Draw in the painting's own coordinates. Only the air, hanging drops and
## reflected light change. The cover stays intact under the menu controls.
const FRAME := Vector2(1672,941)
const WARM := Color("ffbd67")
const FOAM := Color("c7ebff")
const DRIPS := [Vector2(585,52),Vector2(653,20),Vector2(691,24),Vector2(704,19),
	Vector2(605,862),Vector2(638,843),Vector2(662,842),Vector2(735,803),Vector2(755,786)]
const POOLS := [Vector2(356,863),Vector2(396,818),Vector2(425,839),Vector2(442,795),
	Vector2(491,756),Vector2(525,775),Vector2(551,728),Vector2(577,750),Vector2(617,733),
	Vector2(661,691),Vector2(681,720),Vector2(723,708),Vector2(782,655),Vector2(825,672),
	Vector2(853,655),Vector2(885,672),Vector2(944,662)]
const LIGHTS := [Vector2(1000,108),Vector2(773,488),Vector2(898,330),Vector2(1061,195),
	Vector2(605,657),Vector2(882,624)]
var cover: TextureRect
var modal: Control
var time := 0.0
var guard: Rect2
var drops: Array[Vector4] = []
var lines := PackedVector2Array()
var glow := GradientTexture2D.new()

static func install(image: TextureRect, quiet: bool, overlay: Control = null) -> void:
	var rain := new()
	rain.name = "HarborRain"
	rain.cover = image
	rain.modal = overlay
	image.add_child(rain)
	rain._prepare()
	image.resized.connect(rain._fit)
	if overlay:
		overlay.child_order_changed.connect(rain._sync)
		overlay.visibility_changed.connect(rain._sync)
	rain.visibility_changed.connect(rain._sync)
	rain.set_reduced(quiet)

func _prepare() -> void:
	glow.width = 72
	glow.height = 72
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0,0.27,0.61,1])
	glow.gradient.colors = PackedColorArray([Color.WHITE,Color("ffffffbd"),Color("ffffff38"),Color("ffffff00")])
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5,.5)
	glow.fill_to = Vector2(1,.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2709
	for i in 226:
		var depth := rng.randf_range(.62,1.0) * (1.0 if i < 176 else 1.86)
		drops.append(Vector4(rng.randf_range(70,1250),rng.randf()*1000,350*depth,14*depth))
	_fit()

func _fit() -> void:
	var factor := maxf(cover.size.x / FRAME.x, cover.size.y / FRAME.y)
	if factor <= 0:
		return
	scale = Vector2.ONE * factor
	position = (cover.size - FRAME * factor) * .5
	guard = Rect2((cover.size * Vector2(.04,.17) - position) / factor,
		cover.size * Vector2(.37,.55) / factor)
	queue_redraw()

func set_reduced(quiet: bool) -> void:
	visible = not quiet
	_sync()

func _sync() -> void:
	set_process(is_visible_in_tree() and not (modal and modal.visible and modal.get_child_count() > 0))

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _draw() -> void:
	# Two depths of rain, each submitted in one batch. The wet left bank is
	# sheltered by the gantry. The letter and the courier are on the dry side.
	for layer in 2:
		lines.clear()
		for i in range(0 if layer == 0 else 176,176 if layer == 0 else drops.size()):
			var drop := drops[i]
			var y := fposmod(drop.y + time*drop.z,1000.0) - 38
			var p := Vector2(drop.x - .21*y, y)
			if p.x > (1110 if y < 208 else 945) or p.y < 292 - .42*p.x or guard.has_point(p):
				continue
			lines.append(p)
			lines.append(p + Vector2(-.21,1)*drop.w)
		if not lines.is_empty():
			draw_multiline(lines,Color(FOAM,.105 if layer == 0 else .17),.96 if layer == 0 else 1.45,true)
	_water()
	for i in LIGHTS.size():
		var at: Vector2 = LIGHTS[i]
		if guard.has_point(at):
			continue
		var radius := 37 if i < 2 else 23
		var pulse := .22 + .084*sin(time*3+i*7) + .035*sin(time*9.2+i)
		draw_texture_rect(glow,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(WARM,pulse))
	for i in DRIPS.size():
		var at: Vector2 = DRIPS[i]
		var t := fposmod(time - .15*i, 1.44 + .31*(i%4))
		if t > 1.1:
			continue
		# The bead gathers under the iron, then accelerates as it falls.
		var fall := maxf(0,t-.68)
		var p := at + Vector2(-42,737)*fall*fall + Vector2(0,minf(t,.68)*7.0)
		if not guard.has_point(p):
			draw_line(p-Vector2(0,3+fall*26),p,Color(FOAM,.47),1.3,true)
			draw_circle(p,1.95*smoothstep(0,.56,t),Color("fff2d3b5"),true,-1,true)

func _water() -> void:
	# Keep the rings on exposed water, clear of the boats and iron rail.
	for i in POOLS.size():
		var pos: Vector2 = POOLS[i]
		if guard.has_point(pos):
			continue
		var phase := fposmod(time*(.69+(i%5)*.11) + i*.683,1.0)
		var r := lerpf(2,27 if pos.y>740 else 16,phase)
		draw_set_transform(pos,0,Vector2(1,.225))
		draw_arc(Vector2.ZERO,r,.1,TAU-.2,22,Color(FOAM,.33*sin(phase*PI)),2.7,true)
	draw_set_transform(Vector2.ZERO)
	for base in [Vector2(604,692),Vector2(818,615),Vector2(920,663)]:
		for k in 8:
			var t: float = 2.9*time + base.x + 4.7*k
			var p: Vector2 = base + Vector2(sin(t)*(.8*k+2),5*k+sin(.78*t))
			if not guard.has_point(p):
				var half_line := Vector2(2 + 8*absf(sin(t*.65)),0)
				draw_line(p-half_line,p+half_line,Color(WARM,.23+.18*cos(t)),2.2,true)

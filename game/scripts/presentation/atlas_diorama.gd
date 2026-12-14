extends "res://scripts/presentation/sculta_stage.gd"
## The authored curves and sound cues are a map in canvas pixels. Invert the
## projection at different elevations to connect them with a walkable 3D deck.
const Trail = preload("res://scripts/presentation/atlas_trail.gd")
const Weather = preload("res://scripts/presentation/atlas_weather.gd")
const Sea = preload("res://scripts/presentation/district_sea.gdshader")
const SCALE := 48.0
const ORIGIN := Vector2(836,470.5)
const SEA_LEVEL := -2.25
const MOODS := [
	["124962","36aaa0","fbf1bf","ffda9a","c2dafa"],
	["103c4e","56aaa3","dbffef","ffe1bc","a8dbe4"],
	["341d35","b43f22","ff9231","ffb971","d6b1d6"],
	["293566","848ada","ffecdc","ffe0c9","ceccff"]
]
var chapter: int
var trail: Trail
var weather: Weather
var sea := ShaderMaterial.new()
var courier: AnimationPlayer
var walker: Node3D
var skiff: Node3D
var landing_light: Node3D
var mechanisms: Array[AnimationPlayer] = []
var falls: Array[ShaderMaterial] = []
var valve: AnimationPlayer
var reduced := false
var random := RandomNumberGenerator.new()

func setup(index: int, route: Trail, air: Weather, quiet: bool) -> void:
	chapter = index
	trail = route
	weather = air
	reduced = quiet
	random.seed = 7683+chapter
	var palette: Array = MOODS[index]
	start_stage(37, Color(palette[0]), Color(palette[3]), Color(palette[4]), 90.0)
	sea.shader = Sea
	sea.set_shader_parameter("district", index)
	for i in 3:
		sea.set_shader_parameter(["deep","shallow","foam"][i],Color(palette[i]))
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2(180,120)
	plane.position.y = SEA_LEVEL
	plane.material_override = sea
	space.add_child(plane)
	_skyline()
	_bridges()
	match chapter:
		0: _harbor()
		1: _cliffs()
		2: _foundry()
		3: _heavens()
	finish_batches()
	walker = Node3D.new()
	space.add_child(walker)
	walker.scale = Vector3.ONE * 1.33
	courier = animated("courier",Vector3.ZERO,"idle",walker)
	skiff = Node3D.new()
	space.add_child(skiff)
	var wings := animated("skiff",Vector3.ZERO,"glide",skiff)
	wings.get_animation("glide").loop_mode = Animation.LOOP_LINEAR
	mechanisms.append(wings)
	landing_light = prop("halo",deck(trail.walker))
	landing_light.scale = Vector3.ONE*0.74
	_update_courier(0.0)
	if quiet:
		courier.pause()
		for motor in mechanisms:
			motor.pause()
		set_process(false)

func point(p: Vector2, height: float = 0.0) -> Vector3:
	var delta := (p - ORIGIN) / SCALE
	return Vector3(delta.x,height,(delta.y + height*cos(pitch))/sin(pitch))

func deck(p: Vector2) -> Vector3:
	var h := (700.0-p.y)*0.0035 + sin(p.x/190.0)*0.24
	return point(p,h + (1.9 if chapter == 3 else 0.42))

func frame(center: Vector2, zoom: float) -> void:
	center_view(point(center), size.y / (SCALE*zoom))

func _drop(id: String, at: Vector3, factor := 1.0, yaw := 0.0) -> void:
	place(id,at,Vector3.ONE*factor,Basis(Vector3.UP,yaw))

func _rock(p: Vector3, width: float, depth: float) -> void:
	var h := (p.y-SEA_LEVEL+0.7)/3.12 if chapter < 3 else minf(width,depth)*0.46
	place("karst"+str(chapter), p, Vector3(width,h,depth),Basis(Vector3.UP,random.randf_range(-0.17,0.17)))

func _land(index: int, id: String, s: float, back: float, width: float, yaw: float = 0.0) -> Vector3:
	var landing := deck(trail.stops[index])
	var p := landing + Vector3(0,-0.09,-back)
	_rock(p,width,back+0.62)
	if id == "press":
		_mechanism(id,p,s)
	else:
		_drop(id,p,s,yaw)
	for k in [-1,1]:
		_drop("lightpost",landing+Vector3(0.82*k,-0.03,-0.35),0.84)
		_drop("pier",landing+Vector3(0.68*k,0,0.45),1.05)
	place("boardwalk",landing,Vector3(2.1,1.0,1.25))
	if chapter < 3:
		var side := -1.0 if chapter == 1 else 1.0
		_drop("red_pennant" if chapter!=2 else "green_pennant",p+Vector3(side*(width-0.39),0.0,back*0.45),0.92,0.17 if side>0 else PI-0.28)
	return p

func _skyline() -> void:
	# Distinct silhouettes at the top edge and beyond the sides at wide zoom.
	for i in range(-7,23):
		var x := i*112.0+random.randf_range(-25,25)
		var p := point(Vector2(x,random.randf_range(-125,58)),random.randf_range(-0.6,2.2))
		var width := random.randf_range(1.05,2.25)
		_rock(p,width,random.randf_range(1.2,2.6))
		var kind: String = [["teahouse","bazaar","beacon"],["pine","pagoda","pine"],["kilns","kilns","pagoda"],["plum","pagoda","pine"]][chapter][i%3]
		_drop(kind,p,random.randf_range(0.61,1.32),random.randf_range(-0.51,0.51))
	for k in [-1,1]:
		for i in 12:
			var x: float = 836 + k*random.randf_range(954,1330)
			var p := point(Vector2(x,-65+i*95), random.randf_range(-1,1.6))
			_rock(p,2.33,2.8)
			_drop(["teahouse","pine","kilns","plum"][chapter],p,1.19)
			_drop("pagoda",p+Vector3(1.02,0,-0.85),0.67)

func _bridges() -> void:
	for i in trail.paths.size():
		if not trail.shown(i):
			continue
		var path := trail.paths[i]
		var steps := ceili(path.get_baked_length()/15.5)
		var last := deck(path.sample_baked(0))
		for j in range(1,steps+1):
			var p := deck(path.sample_baked(path.get_baked_length()*j/steps,true))
			var basis := Basis.looking_at(p-last)
			var midpoint := (last+p)*0.5
			place("boardwalk",midpoint,Vector3(1.04,1.0,p.distance_to(last)+0.036),basis)
			if j%5 == 2:
				for k in [-1,1]:
					var side: Vector3 = midpoint + basis.x*k*0.443
					place("pier",side,Vector3(0.94, (p.y-SEA_LEVEL+0.25)/1.64 if chapter<3 else 1.05, 0.94))
					if j%10 == 2 and k == 1:
						_drop("lightpost",side,0.59)
			last = p

func _mechanism(id: String, p: Vector3, factor := 1.0, speed := 1.0, yaw := 0.0) -> AnimationPlayer:
	var pivot := Node3D.new()
	pivot.position = p
	pivot.rotation.y = yaw
	pivot.scale = Vector3.ONE*factor
	space.add_child(pivot)
	var motor := animated(id,Vector3.ZERO,"turn",pivot)
	motor.speed_scale = speed
	mechanisms.append(motor)
	return motor

func _vent() -> void:
	var p := point(weather.vent_point(), 2.24)
	valve = _mechanism("mill",p,0.57,0.18)
	var column := p+Vector3(0,-1.34,-0.47)
	_rock(column,0.75,0.78)
	place("girder",column+Vector3.UP*0.65,Vector3(0.45,1.63,0.47))

func _boat(x: float, y: float, s: float, yaw: float) -> void:
	_mechanism("junk",point(Vector2(x,y),SEA_LEVEL),s,random.randf_range(0.86,1.24),yaw).seek(random.randf_range(0,4.1))

func _harbor() -> void:
	_land(0,"teahouse",1.13,1.89,2.25,-0.23)
	_land(1,"bazaar",1.14,2.42,2.79,0.17)
	_land(2,"teahouse",1.04,1.84,2.08,-0.17)
	_land(3,"whale_gate",1.18,2.04,3.47)
	_land(4,"beacon",1.03,1.21,1.33,0.18)
	var lighthouse := point(Weather.BELLS[0],3.3)-Vector3.UP*3.02
	_rock(lighthouse,1.48,1.26)
	_drop("beacon",lighthouse)
	for v in [[-16,611,1.0],[62,464,1.34],[211,397,0.84],[322,221,1.32],[527,181,0.84],[701,240,1.25],[1451,268,1.12],[1633,322,0.88],[937,936,0.87],[1112,972,1.1]]:
		var p := point(Vector2(v[0],v[1]),0.1)
		_rock(p,1.66*v[2],1.64*v[2])
		_drop("bazaar" if v[2]>1.17 else "teahouse",p,v[2],random.randf_range(-0.35,0.35))
		_drop("plum",p+Vector3(-1.23,0,-0.45),0.74)
	_boat(474,627,0.65,0.18)
	_drop("lanterns",deck(trail.stops[1])+Vector3(0,-0.04,-0.26),0.86,0.06)
	_drop("lanterns",deck(trail.stops[2])+Vector3(0,-0.04,-0.37),0.67,-0.15)
	_boat(554,909,1.19,-0.31)
	_boat(1442,811,1.33,0.2)
	_boat(1058,265,0.83,-0.21)
	_vent()

func _cliffs() -> void:
	_land(0,"bazaar",0.97,2.05,2.05,-0.19)
	_land(1,"pagoda",0.77,1.25,1.7)
	_land(2,"teahouse",1.06,1.81,2.17,0.23)
	_land(3,"conservatory",1.09,2.39,2.93)
	_land(4,"teahouse",0.93,1.72,1.95)
	for v in [[29,330,2.0],[203,292,1.1],[288,114,1.52],[708,216,1.27],[947,122,1.65],[1469,137,1.48],[1644,377,1.5],[1245,494,0.86],[411,744,1.27],[644,828,1.52],[840,892,1.13],[1239,944,1.6],[1604,934,0.89]]:
		var p := point(Vector2(v[0],v[1]),random.randf_range(1.02,3.02))
		_rock(p,v[2],1.42*v[2])
		for i in 6:
			var offset: Vector3 = Vector3(sin(i*2.4),0,cos(i*2.4))*v[2]*0.68
			_drop("plum" if i == 1 else "pine",p+offset,random.randf_range(0.51,1.1))
		if v[2] > 1.46:
			_drop("pagoda",p,0.83)
		if v[0] in [947,411,1469,29]:
			_waterfall(p+Vector3(0,0,v[2]*1.39))
	var bell := point(Weather.BELLS[1],3.84)-Vector3.UP*3.48
	_rock(bell,1.53,1.49)
	_drop("pagoda",bell,0.85)
	_vent()

func _waterfall(p: Vector3) -> void:
	var curtain := MeshInstance3D.new()
	var height := p.y-SEA_LEVEL
	curtain.mesh = BoxMesh.new()
	curtain.mesh.size = Vector3(1.28,height,0.52)
	curtain.position = p - Vector3.UP * (height/2-0.04)
	var water := ShaderMaterial.new()
	water.shader = preload("res://scripts/presentation/cascade.gdshader")
	curtain.material_override = water
	space.add_child(curtain)
	falls.append(water)

func _foundry() -> void:
	_land(0,"teahouse",1.11,1.8,1.83)
	_land(1,"kilns",1.21,1.68,2.53)
	_land(2,"bazaar",0.93,1.94,2.2)
	var mint := _land(3,"mint",1.04,2.67,3.0)
	_mechanism("pendulum",mint+Vector3.UP*4.59,1.11)
	_land(4,"kilns",0.87,1.46,1.8)
	for v in [[147,734,1.1],[263,948,0.89],[820,124,1.1],[1478,208,1.2],[1121,868,1.36],[1632,872,0.74]]:
		var p := point(Vector2(v[0],v[1]),0.46)
		_rock(p,2.09*v[2],1.8*v[2])
		_drop("kilns",p,v[2],0.29)
		_mechanism("mill",p+Vector3(0,0.33,1.38*v[2]),0.9*v[2],-0.69)
	_vent()

func _heavens() -> void:
	_land(0,"press",1.25,2.05,2.97)
	var base := _land(1,"pagoda",0.7,2.65,3.4)
	var core := point(weather.bell_point(),base.y+3.16)
	_drop("clock",core,1.21)
	_mechanism("dial",core+Vector3.BACK*0.51,1.14,1)
	_mechanism("dial",core+Vector3.BACK*0.62,0.73,0.0833).seek(40)
	for v in [[46,471,1.03],[679,389,0.85],[889,183,1.13],[1103,335,0.62],[1364,797,1.21],[1551,653,0.86],[832,978,1.09],[130,920,0.67]]:
		var p := point(Vector2(v[0],v[1]),1.83)
		_rock(p,2.17*v[2],2.01*v[2])
		_drop("pagoda" if v[2]>1 else "plum",p,v[2])
		_mechanism("mill",p+Vector3(-1.32,-0.67,2.12)*v[2],1.12*v[2],v[2]*0.44)
	_vent()

func _update_courier(delta: float) -> void:
	var p := trail.walker
	walker.position = deck(p) + Vector3.UP*0.04
	skiff.visible = trail.afloat
	landing_light.visible = not (trail.afloat or trail.roaming or trail.travelling)
	landing_light.position = deck(p)
	if trail.afloat:
		# Keep the kite above the tallest roof without changing its projected destination.
		walker.position = point(p,9.6)+Vector3.UP*(0.03+sin(weather.time*3)*0.067)
		skiff.position = walker.position
		skiff.rotation.z = sin(weather.time*2.1)*0.06
	var yaw := 0.38*trail.facing
	if trail.travelling or trail.roaming:
		yaw = atan2(trail.heading.x,trail.heading.y/sin(pitch))
	walker.rotation.y = lerp_angle(walker.rotation.y,yaw,1.0 if delta==0 else 1.0-exp(-17*delta))
	var clip := "walk" if (trail.travelling or trail.roaming) and not trail.afloat else "idle"
	if courier.current_animation != clip:
		courier.play(clip,0.1)
	if clip == "walk":
		courier.seek(fposmod(trail.stride / 148.0,1.0)*courier.current_animation_length,true)

func _process(delta: float) -> void:
	if not is_instance_valid(walker):
		return
	_update_courier(delta)
	var t := weather.time
	landing_light.rotation.y = t*0.6
	sea.set_shader_parameter("clock",t)
	for water in falls:
		water.set_shader_parameter("clock",t)
	valve.speed_scale = 0.18 + 5.0*weather.steam

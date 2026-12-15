extends "res://scripts/presentation/sculta_stage.gd"
## The authored curves and sound cues are a map in canvas pixels. Invert the
## projection at different elevations to connect them with a walkable 3D deck.
const Trail = preload("res://scripts/presentation/atlas_trail.gd")
const Weather = preload("res://scripts/presentation/atlas_weather.gd")
const Sights = preload("res://scripts/presentation/atlas_landmarks.gd")
const Dust = preload("res://scripts/presentation/atlas_particles.gd")
const Sea = preload("res://scripts/presentation/district_sea.gdshader")
const SCALE := 48.0
const ORIGIN := Vector2(836,470.5)
const SEA_LEVEL := -2.25
const MOODS := [
	["412d34","ffe1ba","ecb4a6"],
	["29464b","ffefd8","bce1dd"],
	["472533","ffd29e","deb6b3"],
	["202044","fff1e2","c9cbff"]
]
var painting: Texture2D
var balance: MeshInstance3D
var calendar: MeshInstance3D
var seal: MeshInstance3D
var tram: MeshInstance3D
var outpost_rotor: MeshInstance3D
var cars: Array[MeshInstance3D] = []
var sights: Sights
var dust := Dust.new()
var drive: AnimationPlayer
var cable_phase := 0.0
var cascade: MeshInstance3D

var chapter: int
var trail: Trail
var weather: Weather
var sea := ShaderMaterial.new()
var courier: AnimationPlayer
var walker: Node3D
var landing_light: Node3D
var mechanisms: Array[AnimationPlayer] = []
var toys: Array[Dictionary] = []
var toy_boost := {}
var rail_phase := 0.0
var falls: Array[ShaderMaterial] = []
var valve: AnimationPlayer
var reduced := false
var random := RandomNumberGenerator.new()
var units: float

func setup(index: int, route: Trail, air: Weather, quiet: bool) -> void:
	chapter = index
	trail = route
	units = route.units
	weather = air
	reduced = quiet
	sights = Sights.new()
	weather.add_child(sights)
	sights.setup(index, units, reduced)
	random.seed = 7683+chapter
	var palette: Array = MOODS[index]
	start_stage(37, Color(palette[0]), Color(palette[1]), Color(palette[2]), 90.0 * units)
	camera.far *= units
	var district: Dictionary = preload("res://scripts/domain/journey.gd").DISTRICTS[index]
	painting = load("res://assets/atlas/%s.png" % district.art)
	sea.shader = Sea
	sea.set_shader_parameter("district", index)
	sea.set_shader_parameter("painting", painting)
	sea.set_shader_parameter("pixels_per_unit", SCALE / units)
	sea.set_shader_parameter("ground", Color(palette[0]))
	sea.set_shader_parameter("projection", Vector2(sin(pitch), -cos(pitch)))

	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2(180,154) * units
	plane.position.y = -14.0 * units
	plane.material_override = sea
	space.add_child(plane)
	_bridges()
	match chapter:
		0: _harbor()
		1: _cliffs()
		2: _foundry()
		3: _heavens()
	if units > 1.0:
		_outposts()
	finish_batches()
	_finish_scenery()
	preload("res://scripts/presentation/atlas_architecture.gd").build(self)
	preload("res://scripts/presentation/atlas_lighting.gd").build(self)
	sights.attach_flight(self)
	space.add_child(dust)
	dust.setup(self)
	visibility_changed.connect(_sync_air)
	_sync_air()
	_move_scenery(0.)
	walker = Node3D.new()
	space.add_child(walker)
	walker.scale = Vector3.ONE * 1.26
	courier = animated("courier",Vector3.ZERO,"idle",walker)
	landing_light = prop("halo",deck(trail.walker))
	landing_light.scale = Vector3.ONE*0.74
	for child in walker.find_children("*", "MeshInstance3D", true, false):
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_update_courier(0.0)
	if quiet:
		courier.pause()
		for motor in mechanisms:
			motor.pause()
		set_process(false)

func _sync_air() -> void:
	dust.active(is_visible_in_tree() and not reduced)

func landmarks() -> Array[Dictionary]:
	return sights.sites

func activate_landmark(index: int) -> void:
	if index < 0 or index >= sights.sites.size():
		return
	sights.activate(index)
	var at: Vector2 = sights.sites[index].point / units
	dust.pulse(point(at, 7.0))
	match chapter * 3 + index:
		Sights.LANTERNS: weather.cue("bell", at, -12, 1.68)
		Sights.PUMP, Sights.GARDEN, Sights.BELLOWS: weather.release_steam()
		Sights.BEACON, Sights.CLOCK: weather.chime()
		Sights.FALLS: weather.cue("steam", at, -12, 0.6)
		Sights.LIFT: weather.cue("latch", at, -8, 1.2)
		Sights.KILN: weather.cue("steam", at, -11, 0.79)
		Sights.SCALES: weather.cue("bell", at, -9, 0.69)
		Sights.PRESS: weather.cue("latch", at, -7, 0.83)
		Sights.GEAR: weather.cue("latch", at, -10, 1.55)

# Small toys share the real 3D pivots. Hit testing by projection keeps the
# moving vehicles tappable at all zoom levels without more permanent labels.
func toy_at(screen_point: Vector2) -> Node3D:
	var hit: Node3D
	var best := 1.0
	var ratio := size.y / maxf(.1,camera.size)
	for item in toys:
		var pivot: Node3D = item.pivot
		var p := camera.unproject_position(pivot.global_position) + Vector2.UP * float(item.rise)*ratio
		var distance := p.distance_to(screen_point) / maxf(22,ratio*float(item.radius))
		if distance < best:
			hit = pivot
			best = distance
	return hit

func nudge(pivot: Node3D) -> void:
	var at := Vector2(pivot.position.x,pivot.position.z*sin(pitch)-pivot.position.y*cos(pitch))*SCALE/units+ORIGIN
	if pivot in cars:
		activate_landmark(2)
		return
	if not reduced:
		toy_boost[pivot] = 1.0
	weather.cue("latch" if pivot == tram else "tick",at,-9.0,0.82 if pivot == tram else 1.28)

func _respond(delta: float) -> void:
	if toy_boost.is_empty():
		return
	for item in toys:
		var pivot: Node3D = item.pivot
		if not toy_boost.has(pivot):
			continue
		var remaining := move_toward(float(toy_boost[pivot]),0.0,delta*.59)
		toy_boost[pivot] = remaining
		var impulse := remaining*remaining
		if pivot == tram:
			rail_phase += delta * 2.1 * impulse
		elif item.has("motor"):
			item.motor.speed_scale = item.speed + (4.7 if item.speed > 0 else -4.7)*impulse
		if remaining == 0:
			toy_boost.erase(pivot)

# Set dressing is authored against the original paintings. The route, courier
# and camera use walkable coordinates. Bridge timbers and footsteps keep their
# physical dimensions as the surrounding district gets larger.
func point(p: Vector2, height: float = 0.0) -> Vector3:
	var delta := (p - ORIGIN) / SCALE
	return Vector3(delta.x,height,(delta.y + height*cos(pitch))/sin(pitch)) * units

func deck(p: Vector2) -> Vector3:
	return _terrace(p / units)

func _terrace(p: Vector2) -> Vector3:
	var h := (700.0-p.y)*0.0035 + sin(p.x/190.0)*0.24
	return point(p,h + (1.9 if chapter == 3 else 0.42))

func frame(center: Vector2, zoom: float) -> void:
	center_view(point(center / units), size.y / (SCALE*zoom))
	camera.position += camera.basis.z * (units-1.0)*55.0

func _drop(id: String, at: Vector3, factor := 1.0, yaw := 0.0) -> void:
	place(id,at,Vector3.ONE*factor,Basis(Vector3.UP,yaw))

func _finish_scenery() -> void:
	# Apply the chapter's painted patina to the set only. Each batch owns its
	# override, so the game board, inventory models and the next district keep
	# their own finishes even when the same imported mesh is shared.
	var washes := {}
	for node in space.find_children("*", "GeometryInstance3D", true, false):
		if node.material_override != null:
			continue
		var id := str(node.name)
		var pigment := 0.31 if units > 1 else 0.24
		if id.begins_with("karst"):
			pigment = 0.87
		elif id.begins_with("walk_") or id.begins_with("railpost") or id.begins_with("span_"):
			pigment = 0.15
		elif id in ["quay_house", "hanging_fern", "fire_box", "hull_market"]:
			pigment = 0.38 if units > 1 else 0.32
		elif id == "astral_calendar":
			pigment = 0.18 if units > 1 else 0.11
		elif id in ["city_weighbeam", "seal_piston", "pilot_light"]:
			pigment = 0.17 if units > 1 else 0.12
		elif id in ["slipway","echo_portal","salt_stall","mill_wheel","wind_gallery","meridian_ring","bellows_tower","pour_station"]:
			pigment = 0.16
		if not washes.has(pigment):
			var finish := ShaderMaterial.new()
			finish.shader = preload("res://scripts/presentation/atlas_wash.gdshader")
			finish.set_shader_parameter("painting", painting)
			finish.set_shader_parameter("pixels_per_unit", SCALE / units)
			finish.set_shader_parameter("pigment", pigment)
			finish.set_shader_parameter("cloud_ring", id == "astral_calendar")
			finish.set_shader_parameter("projection", Vector2(sin(pitch), -cos(pitch)))
			finish.set_shader_parameter("brass", pigment < 0.5)
			washes[pigment] = finish
		node.material_override = washes[pigment]

func _rock(p: Vector3, width: float, depth: float) -> void:
	var h := clampf((p.y / units - SEA_LEVEL + 0.65) / 3.12, .86, 1.95)
	place("karst" + str(chapter), p, Vector3(width, h, depth)*units, Basis(Vector3.UP, random.randf_range(-0.16, 0.16)))

func _beam(a: Vector3, b: Vector3, thick: float, material: String, height := 0.0) -> void:
	if a.distance_squared_to(b) < 0.00001:
		return
	var axis := Vector3.RIGHT if absf(a.direction_to(b).y) > 0.98 else Vector3.UP
	place("span_" + material, (a+b)*0.5, Vector3(thick, height if height > 0 else thick, a.distance_to(b) + 0.012), Basis.looking_at(b-a,axis))

func _bridges() -> void:
	var board: String = ["walk_wharf", "walk_terrace", "walk_rail", "walk_lunar"][chapter]
	var post: String = ["railpost_oak", "railpost_iron", "railpost_iron", "railpost_sun"][chapter]
	var trim: String = ["timber", "bronze", "timber", "gold"][chapter]
	for i in trail.paths.size():
		if not trail.shown(i):
			continue
		var path := trail.paths[i]
		var count := maxi(1, ceili(path.get_baked_length() / 16.0))
		var last := deck(path.sample_baked(0))
		var prev: Array[Vector3] = []
		for j in range(count + 1):
			var offset := path.get_baked_length() * j / count
			var p := deck(path.sample_baked(offset, true))
			var tangent := deck(path.sample_baked(minf(offset+4, path.get_baked_length()))) - deck(path.sample_baked(maxf(offset-4, 0)))
			var right := Basis.looking_at(tangent).x
			if j > 0:
				place(board, (last+p)*0.5, Vector3(1.04,1.0,p.distance_to(last)+0.051), Basis.looking_at(p-last))
			if j % 4 == 0 or j == count:
				for side in 2:
					var foot := p + right * (-0.489 if side == 0 else 0.489)
					_drop(post, foot, 0.82)
					if j % 12 == 0 and side == 0 and j > 0 and j < count-1:
						_drop("lightpost",foot,0.86)
					if chapter < 3 and not (chapter == 1 and i in [2,3,4]):
						var size_y := minf(3.48*units, (p.y - SEA_LEVEL*units + 0.3)/1.64)
						place("pier",foot,Vector3(.73,size_y,.73))
					if j == 0:
						prev.append(foot)
						continue
					var old := prev[side]
					prev[side] = foot
					_beam(old+Vector3.UP*.422, foot+Vector3.UP*.422, .048, trim)
					if chapter in [0,2]:
						_beam(old-Vector3.UP*.9, foot-Vector3.UP*.15, .087,trim)
						if chapter == 2:
							_beam(old-Vector3.UP*.15,foot-Vector3.UP*.9,.081,trim)
							_beam(old-Vector3.UP*.91,foot-Vector3.UP*.91,.093,"bronze")
					else:
						_beam(old+Vector3.UP*.16, foot+Vector3.UP*.16, .029, trim)
						_beam(old-Vector3.UP*.22, foot-Vector3.UP*.22, .105, trim)
						if chapter == 3:
							var a := old-Vector3.UP*.26
							for sub in 6:
								var f := (sub+1)/6.0
								var b := old.lerp(foot,f)-Vector3.UP*(.26+.58*sin(f*PI))
								_beam(a,b,.091,"gold")
								if side == 0:
									_beam(a-Vector3.UP*.091,b-Vector3.UP*.091,.175,"paper",.12)
									_drop("railpost_sun",b,.42)
								a = b
			last = p
	for i in trail.stops.size():
		if trail.forked and trail.local_step>0 and i in [1,2] and i != trail.chosen+1:
			continue
		var landing := deck(trail.stops[i])
		place(board,landing-Vector3.UP*.018,Vector3(2.47,1.0,1.84))
		for k in [-1,1]:
			_drop("lightpost",landing+Vector3(1.072*k,0,-.72),.92)
			place("pier",landing+Vector3(k*.98,0,.78),Vector3(1,(1.53 if chapter<3 else .44)*units,1))

func _building(id: String, x: float, y: float, scale: float, depth: float, yaw := 0.0) -> Vector3:
	var anchor := Vector2(x,y)
	# Move the works behind the viaduct along the optical axis. Their roofs
	# keep the same painted positions without swallowing the walkable beams.
	var depth_offset := 3.51 if id == "fire_box" or (chapter == 2 and y > 700) else 1.16
	var base := point(anchor, _terrace(anchor).y / units - depth_offset)
	var ratio := units if id == "hull_market" else sqrt(units)
	if chapter in [1,2]:
		_rock(base,depth*1.22*ratio/units,depth*ratio/units)
	else:
		if id == "hull_market":
			_drop("market_jetty", base, 1.19 * ratio)
		else:
			place("walk_lunar" if chapter==3 else "walk_wharf", base, Vector3(depth*2.25,1.,depth*1.72)*ratio)
		for k in [-1,1]:
			place("pier",base+Vector3(k*depth*.87,0,depth*.74)*ratio,Vector3(1.13,1.7,1.13)*ratio)
	_drop(id,base,scale*ratio,yaw)
	return base

func _front(id: String, x: float, y: float, elevation: float, size_3d: Vector3, lean: float = 0.72) -> void:
	place(id,point(Vector2(x,y),elevation),size_3d*units,Basis(Vector3.RIGHT, -pitch*lean))

func _wheel(x: float, y: float, elevation: float, scale: float, speed: float) -> AnimationPlayer:
	var motor := _mechanism("mill",point(Vector2(x,y),elevation),scale*units,speed)
	motor.get_parent().rotation.x = -pitch*.7
	return motor

func _vent() -> void:
	var p := weather.vent_point()
	valve = _wheel(p.x,p.y,8.6,.52,.18)

func _rig(id: String, x: float, y: float, elevation: float, scale: float, lean: float) -> MeshInstance3D:
	var object := prop(id,point(Vector2(x,y),elevation))
	object.name = id
	object.scale = Vector3.ONE*scale*(units if id in ["astral_calendar","city_weighbeam","seal_piston"] else sqrt(units))
	object.rotation.x = -pitch*lean
	return object

func _mechanism(id: String, p: Vector3, factor := 1.0, speed := 1.0, yaw := 0.0) -> AnimationPlayer:
	var pivot := Node3D.new()
	pivot.position = p
	pivot.rotation.y = yaw
	pivot.scale = Vector3.ONE*factor
	space.add_child(pivot)
	var motor := animated(id,Vector3.ZERO,"turn",pivot)
	motor.speed_scale = speed
	if id in ["mill","junk"]:
		toys.append({"pivot":pivot, "motor":motor, "speed":speed,
			"radius":factor * (.83 if id == "mill" else 1.2), "rise":factor*.54 if id == "junk" else 0.0})
	mechanisms.append(motor)
	return motor

func _boat(x: float, y: float, s: float, yaw: float) -> void:
	_mechanism("junk",point(Vector2(x,y),SEA_LEVEL),s*sqrt(units),random.randf_range(0.86,1.24),yaw).seek(random.randf_range(0,4.1))

func _waterfall(p: Vector3) -> void:
	var curtain := MeshInstance3D.new()
	if falls.is_empty():
		cascade = curtain
	var height := p.y+(-SEA_LEVEL+1.38)*units
	curtain.mesh = QuadMesh.new()
	curtain.mesh.size = Vector2(1.51*units,height)
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.position = p - Vector3.UP * (height/2-0.04)
	var water := ShaderMaterial.new()
	water.shader = preload("res://scripts/presentation/cascade.gdshader")
	curtain.material_override = water
	space.add_child(curtain)
	falls.append(water)

func _harbor() -> void:
	# The quay sits above a tidal mud flat. Lanterns follow the curve of the hull.
	_building("hull_market",405,404,1.54,4.52,.04)
	_drop("lanterns",_terrace(Vector2(412,453)),1.27*units,-.06)
	for row in [[111,329,1.19],[564,306,1.08],[659,383,.89],[607,674,1.04],[716,641,.96],[1561,510,.72]]:
		_building("quay_house",row[0],row[1],row[2],1.17*row[2],random.randf_range(-.27,.27))
	_front("whale_lock",1236,570,.18,Vector3(1.111,1.063,1.072),.63)
	_front("pilot_light",1259,150,7.38,Vector3.ONE*1.18,.36)
	_front("pilot_light",1610,501,.72,Vector3.ONE*.69,.16)
	drive = _wheel(996,239,7.76,1.43,.69)
	_building("pump_pair",857,539,1.12,1.78,.09)
	_front("pump_pair",831,419,3.15,Vector3.ONE*.74)
	_front("quay_cargo",1352,638,1.,Vector3.ONE*.86,.04)
	_front("winch_drum",1418,594,2.2,Vector3.ONE*.67)
	_drop("mooring_chain",point(Vector2(1392,673),.32),1.14,-.32)
	_drop("mooring_chain",point(Vector2(1284,731),.45),1.21,-.12)
	for row in [[196,782],[352,707],[519,711],[930,638],[1486,590]]:
		_drop("quay_cargo",_terrace(Vector2(row[0],row[1])),.68,-.14)
	if units == 1.0:
		_boat(119,764,.98,.22)
	else:
		_boat(536,858,.68,.22)
	_boat(674,895,.81,-.25)
	_vent()

func _cliffs() -> void:
	var ledge := _terrace(Vector2(498,366))
	_rock(ledge,6.14,2.79)
	_front("lung_garden",485,371,ledge.y / units,Vector3(1.39,1.31,1.24),.43)
	for row in [[8,323],[167,406],[245,448],[420,462],[578,443],[703,437],[1117,314],[1296,278],[1513,219],[1500,649],[1024,714],[230,748]]:
		_drop("hanging_fern",_terrace(Vector2(row[0],row[1])),random.randf_range(.7,1.31)*sqrt(units))
	for row in [[1470,634,.82],[1332,256,.84],[1439,222,.93],[922,656,1.01],[1021,621,1.02],[151,679,.96]]:
		_building("quay_house",row[0],row[1],row[2],1.32,.22)
	for row in [[1181,264,1.05],[768,399,.91],[317,537,.66],[1558,621,1.14]]:
		_building("spring_pavilion",row[0],row[1],row[2],row[2]*1.21)
	_drop("red_pennant",_terrace(Vector2(1113,271)),1.03)
	_drop("red_pennant",_terrace(Vector2(1410,629)),.91)
	_building("freight_hoist",831,680,.92,1.37)
	_front("pilot_light",119,581,2.63,Vector3.ONE*.84,.24)
	_wheel(769,668,3.08,.519,-.71)
	drive = _wheel(1521,536,4.4,.72,.26)
	for row in [[944,181,3.81],[405,724,2.61],[1062,494,2.62],[56,433,2.38]]:
		_waterfall(point(Vector2(row[0],row[1]),row[2]))
	# A moving return car travels on the same cables seen under the painted platform.
	for i in 2:
		var a := Vector2(827,933+26*i)
		var b := Vector2(1462,601+26*i)
		_beam(point(a,2.84),point(b,2.84),.032,"timber")
		var car := _rig("cable_car",a.x,a.y,2.84,1.06,0.)
		cars.append(car)
		toys.append({"pivot":car,"radius":.76*sqrt(units),"rise":-.34*sqrt(units)})
	_vent()

func _foundry() -> void:
	# The upper works ride on the mesa. The smelter and winding tracks sit below.
	for row in [[248,248,.75],[375,229,.87],[622,240,.72],[758,198,.65],[442,678,1.02],[653,688,1.18],[774,635,.91]]:
		_building("fire_box",row[0],row[1],row[2],1.89*row[2],-.133)
	_building("quay_house",505,305,1.198,1.54,.12)
	_building("freight_hoist",833,467,.86,1.08,PI)
	_building("freight_hoist",590,332,.79,.97)
	_building("quay_house",1402,778,1.036,1.47,.09)
	_building("quay_house",1524,814,1.1,1.36,-.12)
	_front("pilot_light",1584,575,1.86,Vector3.ONE*.91)
	var plaza := _terrace(Vector2(1228,473))
	_rock(plaza,4.27,2.32)
	_front("council_hall",1228,456,.56,Vector3(1.29,1.15,1.13),.62)
	_wheel(1131,340,4.82,.96,.31)
	_wheel(1336,340,4.82,.96,-.31)
	balance = _rig("city_weighbeam",1232,104,8.07,1.31,.78)
	balance.scale.y = 1.51 * units
	tram = _rig("steam_tram",0,0,0,.99,0.)
	toys.append({"pivot":tram,"radius":.94*sqrt(units),"rise":.37*sqrt(units)})
	_vent()

func _heavens() -> void:
	# The ring is nearly vertical to the line of sight, with the clock hands in front.
	var center := weather.bell_point()
	calendar = _rig("astral_calendar",center.x,center.y,-3.1,1.398,.92)
	for i in 2:
		var motor := _mechanism("dial",point(center,-1.4+.31*i),(1.75 if i==0 else 1.14)*units,1. if i==0 else .08333)
		motor.get_parent().rotation.x = -pitch*.92
		motor.seek(41 if i==0 else 7)
	for row in [[861,372,1.89],[961,161,1.62],[1450,526,1.89],[184,377,2.136],[1163,513,.76]]:
		var gear := _wheel(row[0],row[1],3.33,row[2],.22 if row[0]>925 else -.26)
		if row[0] == 861:
			drive = gear
	_front("seal_backing",355,600,.24,Vector3.ONE*1.49,.61)
	_front("seal_gantry",355,620,1.05,Vector3.ONE*1.48,.61)
	seal = _rig("seal_piston",392,491,4.22,1.30,.66)
	_building("quay_house",115,697,1.07,1.46,-.15)
	_building("quay_house",282,890,1.11,1.23,.23)
	_front("quay_cargo",188,647,1.16,Vector3.ONE*.9)
	_front("pump_pair",94,342,2.03,Vector3.ONE*1.13,.12)
	_vent()

func _outposts() -> void:
	# Only the larger route has a lower town. Keep the centre of each
	# platform open for the courier, and use the original painted skyline.
	match chapter:
		0:
			_front("slipway",697,516,-.91,Vector3.ONE*.74,.52)
			_building("salt_stall",1152,777,1.12,1.02,-.11)
			_building("salt_stall",1245,785,.78,.76,.06)
			_drop("mooring_chain",point(Vector2(956,852),-.3),2.13,-.22)
			_drop("mooring_chain",point(Vector2(1366,764),-.43),2.27,-.38)
			for site in [[90,412,.84],[186,387,.73],[513,228,.67],[562,686,.88],[1634,546,.59]]:
				_building("quay_house",site[0],site[1],site[2],site[2]*1.09,-.19)
			for site in [[1065,787],[1201,804],[1301,769],[1439,719],[742,520]]:
				_drop("quay_cargo",point(Vector2(site[0],site[1]),-.7),.83,.18)
			_boat(1270,535,.46,-.18)
		1:
			_front("echo_portal",973,382,1.04,Vector3.ONE*.73,.31)
			_building("mill_house",468,708,1.43,1.29,.08)
			_waterfall(point(Vector2(502,711),1.02))
			outpost_rotor = _rig("mill_wheel",505,713,1.44,1.09,.36)
			for site in [[1061,340],[887,385],[438,696],[563,432],[750,533],[265,670]]:
				_drop("hanging_fern",_terrace(Vector2(site[0],site[1])),1.23,.16)
			for site in [[303,452,.69],[1485,311,.68],[1282,275,.61],[1089,639,.72],[872,606,.77]]:
				_building("quay_house",site[0],site[1],site[2],site[2]*1.29,.15)
			for site in [[291,741,1.23],[947,257,3.84],[1049,402,2.88]]:
				_waterfall(point(Vector2(site[0],site[1]),site[2]))
		2:
			_building("bellows_tower",704,437,1.29,1.09)
			_building("bellows_tower",652,430,.88,.77)
			_building("pour_station",1177,696,1.34,1.16)
			for site in [[135,613],[222,668],[403,253],[569,227],[740,189],[1124,707],[1310,766]]:
				_building("quay_house",site[0],site[1],.77,1.17,-.14)
			for x in [957,1009,1077]:
				_drop("quay_cargo",_terrace(Vector2(x,493)),.74)
			_wheel(742,412,1.92,.45,-.83)
		3:
			_front("wind_gallery",618,636,1.12,Vector3.ONE*1.07,.41)
			_front("wind_gallery",530,650,1.13,Vector3.ONE*.74,.41)
			outpost_rotor = _rig("meridian_ring",891,512,1.41,1.51,.82)
			_drop("finial",_terrace(Vector2(888,576)),1.08)
			for site in [[721,630],[759,624],[801,610],[1149,479],[1189,472],[1229,457]]:
				_drop("lightpost",_terrace(Vector2(site[0],site[1])),1.61)
			_building("quay_house",133,824,.73,1.27,-.26)
			_building("quay_house",427,824,1.02,1.15,.11)

func _move_scenery(t: float) -> void:
	if outpost_rotor != null:
		outpost_rotor.rotation.z = t * (-.47 if chapter == 1 else .133)
	match chapter:
		1:
			cascade.scale.x = 1.0 + 1.3 * sights.pulse(Sights.FALLS)
			drive.speed_scale = 0.26 + 3.8 * sights.pulse(Sights.LIFT)
			for i in cars.size():
				var from := Vector2(827,933+26*i)
				var to := Vector2(1462,601+26*i)
				var pos := from.lerp(to,.5+.46*cos(.32*t+cable_phase+1.18+i*PI))
				cars[i].position = point(pos,2.84)
				cars[i].rotation.z = sin(t*2+i)*.042
		2:
			balance.rotation.z = sin(t*.76)*.066 + 0.16*sights.swing()
			var path := trail.paths[trail.chosen if trail.local_step > 0 else 0]
			var distance := path.get_baked_length()*(.48+.34*sin(t*.29+rail_phase))
			tram.position = deck(path.sample_baked(distance))+Vector3.UP*.06
			var ahead := deck(path.sample_baked(distance+3))
			tram.rotation.y = -atan2(ahead.z-tram.position.z,ahead.x-tram.position.x)
		3:
			drive.speed_scale = -.26 - 4.8*sights.pulse(Sights.GEAR)
			calendar.rotation.z = t*.026 + .22*sights.pulse(Sights.CLOCK)
			var drop := pow(maxf(0.0,sin(t*1.29)),5.0)
			drop = lerpf(drop,1.35,sights.strike())
			seal.position = point(Vector2(392,491+46*drop),4.22)
			seal.rotation.z = .254-.025*drop

func _update_courier(delta: float) -> void:
	var p := trail.walker / units
	# At fixed pitch, an offset along the camera axis preserves the foot position.
	# Draw the courier above the scenery even beside the press and elevated rails.
	walker.position = point(p, 14.) + Vector3.UP*.04
	landing_light.visible = walker.visible and not trail.walking
	landing_light.position = point(p, 13.96)
	var yaw := 0.38*trail.facing
	if trail.walking:
		yaw = atan2(trail.heading.x,trail.heading.y/sin(pitch))
	walker.rotation.y = lerp_angle(walker.rotation.y,yaw,1.0 if delta==0 else 1.0-exp(-17*delta))
	var clip := "walk" if trail.walking else "idle"
	if courier.current_animation != clip:
		courier.play(clip,0.0 if reduced else 0.1)
		if reduced:
			courier.pause()
			courier.seek(0.0, true)
	if clip == "walk":
		courier.seek(fposmod(trail.stride / 148.0,1.0)*courier.current_animation_length,true)

func _process(delta: float) -> void:
	if not is_instance_valid(walker):
		return
	if walker.visible:
		_update_courier(delta)
	var t := weather.time
	_respond(delta)
	if chapter == 1:
		# Integrate the boost so a car never jumps back when the wheel slows.
		cable_phase = fposmod(cable_phase + 1.6 * sights.pulse(Sights.LIFT) * delta, TAU)
	_move_scenery(t)
	landing_light.rotation.y = t*0.6
	sea.set_shader_parameter("clock",t)
	for water in falls:
		water.set_shader_parameter("clock",t)
	valve.speed_scale = 0.18 + 5.0*weather.steam

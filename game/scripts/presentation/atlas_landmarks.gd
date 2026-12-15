extends Node2D
## Art and audio use painting coordinates. The lantern and greenhouse responses
## have their own depth in the district, with the same clock as the other cues.
const Flight = preload("res://scripts/presentation/atlas_flight.gd")
enum { LANTERNS, PUMP, BEACON, GARDEN, FALLS, LIFT, KILN, BELLOWS, SCALES, PRESS, GEAR, CLOCK }
const PLACES := [
	[Vector2(405,310), "船腹灯棚", "放灯", "灯纸背面写着归期。灯升得越高，船上看得越清。"],
	[Vector2(825,345), "双筒泵", "排潮", "水退了半尺，泵房墙上露出一排孩子的身高线。"],
	[Vector2(1259,95), "引航灯", "扫海", "灯光转过鲸口，远处有条小船也眨了两下灯。"],
	[Vector2(469,246), "温室气阀", "换气", "一口热气穿过玻璃穹顶，带出薄荷和药草的香。"],
	[Vector2(944,201), "悬泉", "引水", "水声大起来，桥那头有人合着节拍洗床单。"],
	[Vector2(1521,536), "缆车绞轮", "摇轮", "空车下山，药箱上山。箱盖上还坐着一只猫。"],
	[Vector2(249,206), "老铸炉", "拨火", "火星越过屋脊。夜班的人用炉温给饭盒保着热。"],
	[Vector2(531,543), "送风阀", "鼓风", "风穿过旧铜管，吹响了工人刻在管壁上的哨孔。"],
	[Vector2(1232,136), "城秤", "试秤", "秤盘晃了一下。小屋里的灯，竟比金锭先亮。"],
	[Vector2(356,359), "朱砂印", "落印", "印台底下压着张旧便条，上面只写了「记得吃饭」。"],
	[Vector2(861,372), "传星轮", "拨轮", "缺了一齿的地方，嵌着一片磨亮的旧邮牌。"],
	[Vector2(1338,301), "星晷", "鸣钟", "钟声散去后，云下还有一声很轻的回响。"],
]
const GOLD := Color("ffe099")
const FOAM := Color("bafff5")
const DURATION := 2.6
var sites: Array[Dictionary] = []
var offshore: Vector2
var first: int
var quiet: bool
var age := {}
var flight: Flight

func setup(chapter: int, units: float, reduced: bool) -> void:
	first = chapter * 3
	quiet = reduced
	offshore = Vector2(1270,526) if units > 1.0 else Vector2(674,875)
	for i in 3:
		var entry: Array = PLACES[first+i]
		sites.append({"point": entry[0] * units, "name": entry[1], "verb": entry[2], "note": entry[3]})
	set_process(false)

func attach_flight(city) -> void:
	if first not in [LANTERNS, GARDEN]:
		return
	flight = Flight.new()
	flight.setup(first == GARDEN)
	flight.position = city.point(PLACES[first][0], 6.0)
	flight.scale = Vector3.ONE * city.units
	city.space.add_child(flight)

func activate(index: int) -> void:
	# One finite response per mechanism, even under rapid repeated input.
	age[first + index] = 0.0
	if index == 0 and flight:
		flight.pose(0.44 if quiet else 0.0)
		flight.show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	var redraw := not quiet
	for id in age.keys():
		age[id] += delta / (1.35 if quiet else DURATION)
		if age[id] >= 1.0:
			age.erase(id)
			redraw = true
			if id == first and flight:
				flight.hide()
		elif id == first and flight and not quiet:
			flight.pose(age[id])
	if redraw:
		queue_redraw()
	set_process(not age.is_empty())

func pulse(id: int) -> float:
	return sin(PI * age.get(id, 0.0))

func swing() -> float:
	var f: float = age.get(SCALES, 0.0)
	return sin(f * TAU * 1.9) * (1.0-f)

func strike() -> float:
	var f: float = age.get(PRESS, 0.0)
	return smoothstep(0.0, 0.14, f) * (1.0 - smoothstep(0.20, 0.48, f))

func _draw() -> void:
	for id in age:
		var at: Vector2 = PLACES[id][0]
		var f: float = 0.32 if quiet else age[id]
		var strength := 1.0 - smoothstep(0.58, 1.0, f)
		match id:
			PUMP, FALLS:
				_spray(at, f, strength, id == FALLS)
			BEACON:
				# The pilot light sweeps past the distant junk, then the crew
				# answers twice. Older routes only have the boat in the inlet.
				var sweep := sin(PI*f)
				var ray := Vector2.from_angle(lerpf(PI, (offshore-at).angle(), sweep))
				for angle in [0.14, 0.08, 0.032]:
					draw_colored_polygon(PackedVector2Array([at, at+490*ray.rotated(angle),
						at+490*ray.rotated(-angle)]), Color(GOLD, 0.12*strength))
				_glow(at, 81, GOLD, strength)
				var reply := 1.0 if quiet else 1.0 - smoothstep(0.02,0.09,minf(absf(f-0.64),absf(f-0.84)))
				_glow(offshore,31,GOLD,reply)
				draw_circle(offshore,4,Color("fffadb",reply),true,-1,true)
			LIFT, GEAR:
				_sparks(at, f, strength, 29 if id == LIFT else 83)
			KILN, BELLOWS:
				_sparks(at, f, strength, 0)
			SCALES:
				for side in [-1, 1]:
					var tilt := 0.0 if quiet else swing()
					var pan := at + Vector2(side*216, 133 - side*tilt*36)
					var light := strength * (1.0 if side == -1 else smoothstep(0.18,0.39,f))
					_glow(pan, 90, GOLD, light)
					draw_set_transform(pan, 0, Vector2(1,0.3))
					draw_arc(Vector2.ZERO, 103+12*f, 0, PI, 40, Color(GOLD, light), 4, true)
					draw_set_transform(Vector2.ZERO)
			PRESS:
				if f >= 0.14:
					var contact := Vector2(355,582)
					draw_set_transform(contact, 0, Vector2(1,0.29))
					for i in 3:
						var r := 85 + (f-0.14)*147 + i*14
						draw_arc(Vector2.ZERO,r,0,TAU,72,Color("ffb682", strength*(0.8-i*0.2)),4.0-i,true)
					draw_set_transform(Vector2.ZERO)
					_glow(contact, 72, Color("ff512b"), strength)
			CLOCK:
				for i in 12:
					var ray := Vector2.from_angle(i * TAU / 12 + 0.2*sin(f*PI))
					draw_line(at+ray*50,at+ray*(114+112*f),Color(GOLD,0.58*strength),2,true)
					_glow(at+ray*(114+112*f),12,GOLD,strength)

func _glow(at: Vector2, radius: float, hue: Color, alpha: float) -> void:
	for i in range(6,0,-1):
		draw_circle(at, i * radius / 6.0, Color(hue,0.11*alpha), true,-1,true)

func _spray(at: Vector2, f: float, alpha: float, waterfall: bool) -> void:
	for i in 42:
		var t := fposmod(2.7*f + 0.618*i, 1.0)
		var p := Vector2(cos(i*23.0)*(28+t*14), 155*t*t)
		if not waterfall:
			p = Vector2(sin(i*13.0)*94*t,-sin(PI*t)*(65+4*(i%8))+22*t)
		var tail := Vector2(1,13*t) if waterfall else Vector2(p.x*0.09,10*t-5)
		draw_line(at+p,at+p+tail,Color(FOAM,alpha*sin(PI*t)),2.7,true)

func _sparks(at: Vector2, f: float, alpha: float, radius: float) -> void:
	_glow(at, 72, Color("ff932d"), alpha)
	for i in 32:
		var t := fposmod(f*2+i*0.13,1.0)
		var p := Vector2(66*sin(16*i)*t, -t*(98+i%5*13))
		if radius > 0:
			p = Vector2.from_angle(3.8*i + f*7)*(radius + 39*t)
		draw_circle(at+p,3.4-t*2.6, Color(GOLD,alpha*sin(t*PI)),true,-1,true)

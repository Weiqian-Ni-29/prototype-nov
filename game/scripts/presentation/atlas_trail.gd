extends Node2D
## Curves share their arc length with the walking cycle and the camera.
const SHEET = preload("res://assets/atlas/courier.png")
const HEIGHT := 137.0
const INK := Color("231c20")
const GOLD := Color("ffd26a")
const ROUTES := [
	[
		[153,829, 274,783, 393,702, 362,649, 313,619, 276,519, 321,473, 470,448],
		[153,829, 311,767, 439,716, 559,700, 702,708],
		[470,448, 654,436, 741,382, 802,421, 914,540, 1019,629, 1105,628, 1202,605],
		[702,708, 852,695, 940,700, 1048,640, 1130,623, 1202,605],
		[1202,605, 1307,592, 1420,631, 1506,594, 1560,555],
		[1560,555, 1618,561, 1653,543, 1720,533]
	],
	[
		[1495,682, 1516,572, 1360,490, 1459,434, 1318,386, 1390,331, 1297,293, 1186,279],
		[1495,682, 1394,622, 1275,650, 1182,661, 1104,649, 984,680],
		[1186,279, 1087,302, 1014,361, 929,383, 847,377, 753,403, 598,414, 524,404],
		[984,680, 857,635, 793,586, 678,581, 570,521, 533,438, 524,404],
		[524,404, 432,434, 322,469, 357,564, 293,587, 244,652, 192,710],
		[192,710, 143,717, 92,693, -70,695]
	],
	[
		[126,312, 266,344, 363,350, 458,341, 561,364],
		[126,312, 282,344, 424,361, 328,410, 521,447, 681,474, 565,506, 349,554, 471,618, 538,716, 671,740],
		[561,364, 733,355, 795,419, 870,475, 1038,506, 1199,518],
		[671,740, 878,696, 851,622, 1005,550, 1103,527, 1199,518],
		[1199,518, 1300,541, 1427,491, 1386,511, 1338,551, 1439,601, 1373,651, 1455,679, 1559,612],
		[1559,612, 1616,604, 1666,595, 1715,562]
	],
	[[346,684, 528,668, 678,649, 811,615, 970,530, 1171,480, 1273,458, 1329,417, 1339,374]]
]
var paths: Array[Curve2D] = []
var stops: Array[Vector2] = []
var local_step: int
var chosen: int
var focus_branch := -1
var walker := Vector2.ZERO
var facing := 1.0
var travelling := false
var travel_path := -1
var travel_distance := 0.0
var reduced: bool
var time := 0.0
var stride := 0.0
var last_foot := 0
var current_point := 0
var weather: Node2D

# Frame the buildings above the landing, using the same endpoints the courier visits.
static func landmark(chapter: int, stage: int, branch: int) -> Vector2:
	var roads: Array = ROUTES[chapter]
	if stage == 0:
		return Vector2(roads[0][0], roads[0][1] - 136)
	var path: Array = roads[0 if chapter == 3 else [0, branch, 2 + branch, 4][stage]]
	return Vector2(path[-2], path[-1] - (180 if stage == 2 else 116))

func setup(chapter: int, stage: int, branch: int, air: Node2D, quiet: bool) -> void:
	local_step = stage
	chosen = branch
	weather = air
	reduced = quiet
	for coords in ROUTES[chapter]:
		var points := PackedVector2Array()
		for p in range(0, coords.size(), 2):
			points.append(Vector2(coords[p], coords[p + 1]))
		var curve := Curve2D.new()
		curve.bake_interval = 4.0
		for i in points.size():
			var before := points[maxi(i - 1, 0)]
			var after := points[mini(i + 1, points.size() - 1)]
			var tangent := before.direction_to(after) * 0.35
			curve.add_point(points[i], -tangent * points[i].distance_to(before), tangent * points[i].distance_to(after))
		paths.append(curve)
	stops.append(paths[0].get_point_position(0))
	if chapter == 3:
		stops.append(_end(0))
		current_point = stage
	else:
		for i in [0, 1, 2, 4]:
			stops.append(_end(i))
		current_point = [0, 1 + branch, 3, 4][stage]
	walker = stops[current_point]
	facing = -1 if chapter == 1 else 1
	set_process(not quiet)

func _end(path: int) -> Vector2:
	return paths[path].get_point_position(paths[path].point_count - 1)

func next_path() -> int:
	return 0 if paths.size() == 1 else [maxi(0,focus_branch), 2+chosen, 4, 5][local_step]

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func follow(fraction: float) -> void:
	var curve := paths[travel_path]
	travel_distance = curve.get_baked_length() * fraction
	var next := curve.sample_baked(travel_distance, true)
	var dx := next.x - walker.x
	if absf(dx) > 0.4:
		facing = signf(dx)
	stride += walker.distance_to(next)
	walker = next
	var foot := floori(stride / 82)
	if last_foot != foot:
		weather.cue("step", walker, -9.0, 0.94 if foot % 2 else 1.08)
		last_foot = foot
	queue_redraw()

func _draw() -> void:
	for i in paths.size():
		if paths.size() > 1:
			if i == 5 and local_step < 3:
				continue
			if local_step > 0 and i < 4 and i % 2 != chosen:
				continue
		var from_step: int = 0 if paths.size() == 1 else [0,0,1,1,2,3][i]
		var on_path := i == next_path() and (focus_branch != -1 or local_step > 0 or paths.size() == 1)
		var visited := from_step < local_step
		_ribbon(i, visited, on_path and not visited)
	for i in stops.size():
		if paths.size() > 1 and local_step > 0 and i in [1,2] and i != chosen + 1:
			continue
		var p := stops[i]
		var active := i == current_point
		var live := i == focus_branch + 1 and focus_branch >= 0
		var radius := 13.5 if active or live else 9.0
		draw_circle(p, radius+4, INK, true, -1, true)
		draw_circle(p, radius, GOLD if i <= current_point or live else Color("fff1d3"), true, -1, true)
		draw_circle(p, radius-4, Color("b84429") if i > current_point else Color("205359"), true, -1, true)
		if live:
			draw_arc(p, 21+3*sin(time*4), 0, TAU, 44, GOLD, 2, true)
	_courier()

func _ribbon(index: int, visited: bool, active: bool) -> void:
	var curve := paths[index]
	var points := curve.get_baked_points()
	var length := curve.get_baked_length()
	draw_polyline(points, Color("2c1824a9" if visited or active else "28172760"), 8.0 if active else 6.0, true)
	if visited:
		draw_polyline(points, Color("49caba"), 3.5, true)
		return
	var pos := fposmod(time*25.0, 19.0) if active else 0.0
	while pos < length:
		var color := GOLD if active else Color("fff2d2da")
		if index == travel_path and pos < travel_distance:
			color = Color("75ffe8")
		var a := curve.sample_baked(pos)
		var b := curve.sample_baked(minf(pos + (10 if active else 6), length))
		draw_line(a, b, color, 4 if active else 3, true)
		pos += 19
	if active:
		var tip := curve.sample_baked(length * 0.60)
		var dir := curve.sample_baked(length * 0.60 - 5).direction_to(tip)
		var wing := dir.orthogonal() * 8.0
		var arrow := PackedVector2Array([tip-dir*8+wing,tip+dir*4,tip-dir*8-wing])
		draw_polyline(arrow, INK, 8.0, true)
		draw_polyline(arrow, GOLD, 4.0, true)

func _courier() -> void:
	var frame := int(stride / 27.33) % 6 if travelling else 1
	var at := walker
	draw_set_transform(at, 0, Vector2(1,0.25))
	draw_circle(Vector2.ZERO, 39, Color("130c1da0"), true,-1,true)
	draw_set_transform(at, 0, Vector2(facing, 1))
	var h := HEIGHT
	var bob := -absf(sin(stride * PI / 82.0)) * 3.5 if travelling else 1.8 * sin(time * 2.4)
	var source := Rect2((frame%3)*512, floori(frame/3.0)*512, 512, 512)
	var dest := Rect2(-h*0.52, -h*0.95+bob, h, h)
	draw_texture_rect_region(SHEET, dest, source)
	var lantern := Vector2(46, -61+bob)
	draw_circle(lantern, 15 + 2*sin(time*4), Color("ffd9402e"))
	draw_set_transform(Vector2.ZERO)

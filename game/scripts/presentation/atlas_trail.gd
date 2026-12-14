extends Node2D
## Curves share their arc length with the walking cycle and the camera.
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
# The four original maps retain their exact approach and exit curves on old saves.
# On longer journeys each fork meets at a working station before the gate.
const JUNCTIONS := [
	[
		[470,448, 611,442, 678,417, 725,443, 765,544, 865,604],
		[702,708, 785,695, 815,652, 865,604],
		[865,604, 961,625, 1042,646, 1116,623, 1202,605],
		[1202,605, 1291,594, 1328,645, 1394,664],
		[1394,664, 1483,653, 1508,594, 1560,555],
	],
	[
		[1186,279, 1070,306, 991,364, 904,393, 777,425],
		[984,680, 890,648, 836,586, 782,552, 750,500, 777,425],
		[777,425, 692,410, 633,409, 575,418, 524,404],
		[524,404, 434,429, 347,476, 365,521, 318,571],
		[318,571, 268,586, 244,652, 192,710],
	],
	[
		[561,364, 704,345, 760,369, 788,464, 856,506],
		[671,740, 759,696, 818,631, 793,563, 856,506],
		[856,506, 951,479, 1027,506, 1110,518, 1199,518],
		[1199,518, 1270,529, 1411,489, 1351,564, 1434,611, 1376,703],
		[1376,703, 1446,732, 1510,673, 1559,612],
	],
	[
		[117,820, 182,806, 210,743, 270,701, 346,684],
		[346,684, 461,680, 555,662, 629,646, 719,635, 811,615],
		[811,615, 890,575, 970,530, 1054,501, 1171,480, 1273,458, 1329,417, 1339,374],
	],
]
var extended: bool
var forked: bool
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
var roaming := false
var afloat := false
var goal := Vector2.ZERO
var heading := Vector2.RIGHT
var roam_from := Vector2.ZERO
var roam_curve := -1
var roam_start := 0.0
var roam_end := 0.0
var roam_length := 0.0
var on_landing := true

static func roads(chapter: int, longer: bool) -> Array:
	if not longer:
		return ROUTES[chapter]
	if chapter == 3:
		return JUNCTIONS[3]
	return ROUTES[chapter].slice(0, 2) + JUNCTIONS[chapter] + [ROUTES[chapter].back()]

# Frame the actual illustration above each landing in the conversation view.
static func landmark(chapter: int, stage: int, branch: int, longer: bool) -> Vector2:
	var chart := roads(chapter, longer)
	if stage == 0:
		return Vector2(chart[0][0], chart[0][1] - 136)
	if chapter == 3 and longer and stage == 2:
		return Vector2(424, 389)
	var index := stage - 1
	if chapter < 3:
		index = branch if stage == 1 else stage + 1
	var path: Array = chart[index]
	var gate := chapter < 3 and stage == (3 if longer else 2)
	return Vector2(path[-2], path[-1] - (180 if gate else 116))

func setup(chapter: int, stage: int, branch: int, air: Node2D, quiet: bool, longer: bool = true) -> void:
	local_step = stage
	chosen = branch
	weather = air
	reduced = quiet
	forked = chapter < 3
	extended = longer
	for coords in roads(chapter, extended):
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
	if forked:
		stops.append(_end(0))
		stops.append(_end(1))
		for i in range(3, paths.size() - 1):
			stops.append(_end(i))
		current_point = stage + 1 if stage >= 2 else stage * (1 + branch)
	else:
		for i in paths.size():
			stops.append(_end(i))
		current_point = stage

	walker = stops[current_point]
	goal = walker
	facing = -1 if chapter == 1 else 1
	set_process(not quiet)

func _end(path: int) -> Vector2:
	return paths[path].get_point_position(paths[path].point_count - 1)

func next_path() -> int:
	if not forked:
		return local_step
	if local_step < 2:
		return maxi(0, focus_branch) if local_step == 0 else 2 + chosen
	return local_step + 2

func next_stop() -> int:
	if forked and local_step < 2:
		return 1 + maxi(0, focus_branch) if local_step == 0 else 3
	return current_point + 1

func _process(delta: float) -> void:
	time += delta
	if roaming and not travelling:
		roam_start = move_toward(roam_start,roam_end,delta*(417 if afloat else 310))
		_roam_step(roam_start)
	queue_redraw()

func shown(index: int) -> bool:
	if not forked:
		return true
	if index == paths.size() - 1:
		return current_point == stops.size() - 1
	return local_step == 0 or index >= 4 or index % 2 == chosen

func _near(where: Vector2) -> int:
	var best := 23.0
	var found := -1
	for i in paths.size():
		if not shown(i):
			continue
		var d := paths[i].get_closest_point(where).distance_to(where)
		if d < best:
			best = d
			found = i
	return found

func explore(where: Vector2) -> void:
	# An uncommitted destination never touches the expedition or the RNG.
	roam_from = walker
	var near := _near(where)
	on_landing = near >= 0
	goal = paths[near].get_closest_point(where) if on_landing else where
	roam_curve = -1
	for i in paths.size():
		if shown(i) and paths[i].get_closest_point(walker).distance_to(walker)<3.0 and paths[i].get_closest_point(goal).distance_to(goal)<3.0:
			roam_curve = i
			break
	afloat = roam_curve < 0
	roam_start = 0.0
	roam_end = walker.distance_to(goal)
	if roam_curve >= 0:
		roam_start = paths[roam_curve].get_closest_offset(walker)
		roam_end = paths[roam_curve].get_closest_offset(goal)
	roam_length = absf(roam_end-roam_start)
	roaming = true
	if reduced or roam_length < 1:
		_roam_step(roam_end)
	queue_redraw()

func _roam_step(distance: float) -> void:
	var dest := goal
	if not is_equal_approx(distance,roam_end):
		dest = paths[roam_curve].sample_baked(distance,true) if roam_curve>=0 else roam_from.lerp(goal,distance/roam_length)
	else:
		roaming = false
		afloat = not on_landing
	_step_to(dest)

func follow(fraction: float) -> void:
	var curve := paths[travel_path]
	travel_distance = curve.get_baked_length() * fraction
	var next := curve.sample_baked(travel_distance, true)
	_step_to(next)

func _step_to(next: Vector2) -> void:
	if walker.distance_squared_to(next)>0.001:
		heading = walker.direction_to(next)
	var dx := next.x - walker.x
	if absf(dx) > 0.4:
		facing = signf(dx)
	stride += walker.distance_to(next)
	walker = next
	var foot := floori(stride / 82)
	if last_foot != foot and not afloat and not reduced:
		weather.cue("step", walker, -9.0, 0.94 if foot % 2 else 1.08)
		last_foot = foot
	queue_redraw()

func _draw() -> void:
	for i in paths.size():
		if not shown(i):
			continue
		var from_step := i
		if forked:
			from_step = floori(i / 2.0) if i < 4 else i - 2
		var on_path := i == next_path() and (focus_branch != -1 or local_step > 0 or not forked)
		var visited := from_step < local_step
		_ribbon(i, visited, on_path and not visited)
	for i in stops.size():
		if forked and local_step > 0 and i in [1,2] and i != chosen + 1:
			continue
		var p := stops[i]
		var active := i == current_point
		if p.distance_to(walker) < 29:
			continue
		var live := i == focus_branch + 1 and focus_branch >= 0
		var radius := 13.5 if active or live else 9.0
		draw_circle(p, radius+4, INK, true, -1, true)
		draw_circle(p, radius, GOLD if i <= current_point or live else Color("fff1d3"), true, -1, true)
		draw_circle(p, radius-4, Color("b84429") if i > current_point else Color("205359"), true, -1, true)
		if live:
			draw_arc(p, 21+3*sin(time*4), 0, TAU, 44, GOLD, 2, true)
	if roaming:
		draw_arc(goal,20+sin(time*6)*4,0,TAU,44,INK,5,true)
		draw_arc(goal,20+sin(time*6)*4,0,TAU,44,GOLD,2.5,true)
		draw_circle(goal,5,Color("a2ffde"),true,-1,true)

func _ribbon(index: int, visited: bool, active: bool) -> void:
	var curve := paths[index]
	var points := curve.get_baked_points()
	var length := curve.get_baked_length()
	# The courier is rendered in depth below the route overlay. Leave the
	# section directly under the boots clear as the player walks.
	var run := PackedVector2Array()
	for p in points:
		if p.distance_squared_to(walker)<26*26:
			_draw_run(run,visited,active)
			run.clear()
		else:
			run.append(p)
	_draw_run(run,visited,active)
	if visited:
		return
	var pos := fposmod(time*25.0, 19.0) if active else 0.0
	while pos < length:
		var color := GOLD if active else Color("fff2d2da")
		if index == travel_path and pos < travel_distance:
			color = Color("75ffe8")
		var a := curve.sample_baked(pos)
		var b := curve.sample_baked(minf(pos + (10 if active else 6), length))
		if a.distance_to(walker)>28 and b.distance_to(walker)>28:
			draw_line(a, b, color, 4 if active else 3, true)
		pos += 19
	if active:
		var tip := curve.sample_baked(length * 0.60)
		if tip.distance_to(walker)<47:
			return
		var dir := curve.sample_baked(length * 0.60 - 5).direction_to(tip)
		var wing := dir.orthogonal() * 8.0
		var arrow := PackedVector2Array([tip-dir*8+wing,tip+dir*4,tip-dir*8-wing])
		draw_polyline(arrow, INK, 8.0, true)
		draw_polyline(arrow, GOLD, 4.0, true)

func _draw_run(run: PackedVector2Array, visited: bool, active: bool) -> void:
	if run.size()<2:
		return
	draw_polyline(run, Color("2c1824a9" if visited or active else "28172760"), 8.0 if active else 6.0, true)
	if visited:
		draw_polyline(run, Color("49caba"), 3.5, true)

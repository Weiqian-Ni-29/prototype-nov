extends Node2D
## Curves share their arc length with the walking cycle and the camera.
const HEIGHT := 137.0
const WALK_SPEED := 320.0
const STROLL_SPEED := 216.0
const DECK_RADIUS := 34.0
const MARK_DURATION := 0.54
const STRIDE_LENGTH := 148.0
const Journey = preload("res://scripts/domain/journey.gd")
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
# Painting coordinates. The broad districts use two world units per pixel.
# First the two approaches, then two paths into the new outpost, the route to
# the old gate, a detour through the lower town, and the final crossing.
const DISTRICT_WALKS := [
	[
		[470,448, 509,441, 594,421, 652,441, 678,498, 719,528],
		[702,708, 761,694, 788,649, 763,608, 708,569, 719,528],
		[719,528, 763,502, 807,518, 823,562, 865,604],
		[865,604, 917,630, 965,659, 1046,647, 1108,617, 1202,605],
		[1202,605, 1272,590, 1349,604, 1416,644, 1394,664],
		[1394,664, 1322,689, 1282,734, 1202,754, 1176,801],
		[1176,801, 1271,818, 1395,781, 1495,736, 1478,679, 1518,627, 1560,555],
	],
	[
		[1186,279, 1106,301, 1062,345, 1033,370, 979,390],
		[984,680, 863,635, 835,561, 766,536, 795,492, 911,461, 979,390],
		[979,390, 922,387, 868,370, 839,386, 777,425],
		[777,425, 704,408, 626,415, 579,399, 524,404],
		[524,404, 430,431, 334,482, 365,521, 318,571],
		[318,571, 377,585, 449,615, 503,680, 480,732],
		[480,732, 390,693, 317,682, 267,702, 192,710],
	],
	[
		[561,364, 672,350, 760,379, 719,419, 724,456],
		[671,740, 792,690, 800,601, 739,553, 759,496, 724,456],
		[724,456, 782,432, 844,464, 863,508, 921,526],
		[921,526, 988,488, 1055,497, 1110,518, 1199,518],
		[1199,518, 1300,525, 1413,488, 1367,555, 1443,592],
		[1443,592, 1401,629, 1286,636, 1227,684, 1171,718],
		[1171,718, 1241,753, 1334,731, 1391,759, 1498,699, 1559,612],
	],
	[
		[117,820, 182,806, 210,743, 270,701, 346,684],
		[346,684, 416,701, 481,684, 556,662, 631,646],
		[631,646, 695,635, 767,636, 822,605, 878,582],
		[878,582, 935,547, 995,521, 1061,506, 1127,489],
		[1127,489, 1198,478, 1273,458, 1329,417, 1339,374],
	],
]
var units := 1.0
var forked: bool
var paths: Array[Curve2D] = []
var stops: Array[Vector2] = []
var local_step: int
var chosen: int
var focus_branch := -1
var walker := Vector2.ZERO
var facing := 1.0
var walking := false
# Keep the actual bridge and arc length, even where two bridges overlap on screen.
var open_paths: Array[int] = []
var travel_path := 0
var travel_distance := 0.0
var goal_path := 0
var goal_distance := 0.0
var station_path := 0
var station_distance := 0.0
var reduced: bool
var pointer_path := -1
var pace := WALK_SPEED
var marker_time := 0.0
var stride := 0.0
var last_foot := 0
var current_point := 0
var weather: Node2D
var goal := Vector2.ZERO
var heading := Vector2.RIGHT

static func roads(chapter: int, width: int) -> Array:
	if width == 4:
		return ROUTES[chapter]
	var spine: Array = DISTRICT_WALKS[chapter] if width == Journey.CHAPTER_LENGTH else JUNCTIONS[chapter]
	if chapter == 3:
		return spine
	return ROUTES[chapter].slice(0, 2) + spine + [ROUTES[chapter].back()]

# Frame the actual illustration above each landing in the conversation view.
static func landmark(chapter: int, stage: int, branch: int, width: int) -> Vector2:
	var chart := roads(chapter, width)
	if stage == 0:
		return Vector2(chart[0][0], chart[0][1] - 136)
	if chapter == 3 and stage == width - 4:
		return Vector2(424, 389)
	var index := stage - 1
	if chapter < 3:
		index = branch if stage == 1 else stage + 1
	var path: Array = chart[index]
	var gate := chapter < 3 and stage == width / 2.0
	return Vector2(path[-2], path[-1] - (180 if gate else 116))

func setup(chapter: int, stage: int, branch: int, air: Node2D, quiet: bool, width: int = Journey.CHAPTER_LENGTH) -> void:
	local_step = stage
	chosen = branch
	weather = air
	reduced = quiet
	forked = chapter < 3
	units = 2.0 if width == Journey.CHAPTER_LENGTH else 1.0
	for coords in roads(chapter, width):
		var points := PackedVector2Array()
		for p in range(0, coords.size(), 2):
			points.append(Vector2(coords[p], coords[p + 1]) * units)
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

	for i in paths.size():
		if not shown(i) or _from_step(i) > local_step:
			continue
		open_paths.append(i)
		if _from_step(i) < local_step:
			station_path = i
			station_distance = paths[i].get_baked_length()
	travel_path = station_path
	travel_distance = station_distance
	walker = stops[current_point]
	goal = walker
	facing = -1 if chapter == 1 else 1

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

func _from_step(index: int) -> int:
	if not forked:
		return index
	return floori(index / 2.0) if index < 4 else index - 2

func shown(index: int) -> bool:
	if not forked:
		return true
	if index == paths.size() - 1:
		return current_point == stops.size() - 1
	return local_step == 0 or index >= 4 or index % 2 == chosen

func _pick_path(where: Vector2, onward: bool, held: bool) -> int:
	# Pick the physical surface first, then check access. A locked bridge
	# must never redirect a click to an open one on the opposite bank.
	var scale_factor := sqrt(units)
	var reach := (DECK_RADIUS + (13.0 if held else 2.0)) * scale_factor
	var nearest := -1
	var best := reach
	var keep := pointer_path if pointer_path >= 0 else travel_path
	var previous := INF
	for i in paths.size():
		if not shown(i):
			continue
		var d := paths[i].get_closest_point(where).distance_to(where)
		if i == keep:
			previous = d
		# A shared endpoint also belongs to the following (often locked)
		# segment. Ignore floating-point ties at that seam.
		if d < best - 0.01:
			best = d
			nearest = i
	if not _open(nearest, onward):
		return -1
	# At shared landings the two road centres can be only a few pixels
	# apart. Avoid switching branches on every tiny mouse movement.
	if held and previous < reach and previous <= best + 8.0 * scale_factor and _open(keep, onward):
		return keep
	return nearest

func _open(index: int, onward: bool) -> bool:
	return index in open_paths and not (forked and index == paths.size()-1) \
		and (onward or _from_step(index) < local_step)

func can_explore(where: Vector2, onward: bool) -> bool:
	return _pick_path(where, onward, false) >= 0

func explore(where: Vector2, onward: bool) -> bool:
	# Missing the road on a tap leaves an existing walk undisturbed.
	var index := _pick_path(where, onward, false)
	if index < 0:
		return false
	pointer_path = -1
	_aim(index, where)
	return true

func follow_pointer(where: Vector2, onward: bool) -> bool:
	# A held gesture follows the pointer only while it stays near the road.
	var index := _pick_path(where, onward, true)
	if index < 0:
		stop_walking()
		return false
	pointer_path = index
	_aim(index, where)
	return true

func _aim(index: int, where: Vector2) -> void:
	var offset := paths[index].get_closest_offset(where)
	# Preserve the final fraction of a step toward a stationary pointer.
	if pointer_path >= 0 and walking and goal_path == index and is_equal_approx(goal_distance,offset):
		marker_time = 0.0
		return
	var dead_zone := 4.5 * sqrt(units)
	if walker.distance_to(where) <= dead_zone or (index == travel_path and absf(travel_distance-offset) <= dead_zone):
		stop_walking()
		return
	pace = STROLL_SPEED
	marker_time = MARK_DURATION if pointer_path < 0 else 0.0
	_set_goal(index, offset)

func stop_walking() -> void:
	pointer_path = -1
	marker_time = 0.0
	if walking:
		_set_goal(travel_path, travel_distance)

func walk_to_stop(advance: bool) -> void:
	pointer_path = -1
	marker_time = 0.0
	pace = WALK_SPEED
	if advance:
		var index := next_path()
		_set_goal(index, paths[index].get_baked_length())
	else:
		_set_goal(station_path, station_distance)

func _set_goal(index: int, distance: float) -> void:
	goal_path = index
	goal_distance = distance
	goal = paths[index].sample_baked(distance)
	walking = travel_path != goal_path or travel_distance != goal_distance
	queue_redraw()

func walk(delta: float) -> void:
	if not walking:
		return
	if marker_time > 0.0:
		marker_time = maxf(0.0, marker_time - delta)
	# Before the route is chosen both arms start at the same pier. Afterwards
	# the visible bridges form a single ordered chain, traversable both ways.
	var switching := forked and local_step == 0
	var forward := goal_path > travel_path
	var road := paths[travel_path]
	var limit := goal_distance
	if travel_path != goal_path:
		limit = road.get_baked_length() if forward and not switching else 0.0
	travel_distance = move_toward(travel_distance, limit, pace * sqrt(units) * minf(delta, 0.08))
	_step_to(road.sample_baked(travel_distance))
	if travel_distance != limit:
		return
	if travel_path == goal_path:
		walking = false
		return
	# Always visit the joint. A screen-space crossing is never a junction.
	var adjacent := open_paths.find(travel_path) + (1 if forward else -1)
	travel_path = open_paths[adjacent]
	travel_distance = 0.0 if forward or switching else paths[travel_path].get_baked_length()

func _step_to(next: Vector2) -> void:
	if walker.distance_squared_to(next)>0.001:
		heading = walker.direction_to(next)
	var dx := next.x - walker.x
	if absf(dx) > 0.4:
		facing = signf(dx)
	stride += walker.distance_to(next)
	walker = next
	# The rig plants a boot at one quarter and three quarters of its cycle.
	var foot := floori(stride * 2.0 / STRIDE_LENGTH + 0.5)
	if last_foot != foot and not reduced and weather != null:
		weather.cue("step", walker / units, -9.0, 0.94 if foot % 2 else 1.08)
	last_foot = foot
	queue_redraw()

func _draw() -> void:
	# A short, foreshortened ripple marks only the tapped destination.
	if not walking or marker_time <= 0 or goal.distance_to(walker) < 24.0:
		return
	var t := 0.45 if reduced else 1.0 - marker_time / MARK_DURATION
	var alpha := 1.0 - smoothstep(0.4, 1.0, t)
	var radius := 10.0 + 10.0 * t
	draw_set_transform(goal, 0.0, Vector2(1, 0.56) * sqrt(units))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color("34261f", 0.66*alpha), 5.0, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color("ffe2a2", 0.94*alpha), 2.2, true)

extends RefCounted
## A continuous deck with a rolled edge, a timber fascia and flared stops.
## Width is authored in chart units, the same space as mouse hit testing.
const Surface = preload("res://scripts/presentation/atlas_road.gdshader")
const KEYSTONE := [Color("956848"),Color("717668"),Color("90644c"),Color("958365")]
const PLANKS = preload("res://assets/atlas/surfaces/weathered_planks.jpg")
const COBBLE = preload("res://assets/atlas/surfaces/cobblestone_floor_001.jpg")
const STONE = preload("res://assets/atlas/surfaces/stone_floor.jpg")
const SHADE := [Color("654436"),Color("576462"),Color("583f37"),Color("745c47")]
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var profile := PackedVector2Array()
var mapping := PackedVector2Array()
var board_uv := Vector2.ZERO
var indices := PackedInt32Array()
var size_factor: float

func build(city) -> void:
	size_factor = sqrt(city.units)
	for i in city.trail.paths.size():
		if city.trail.shown(i):
			_span(city,i)
	for i in city.trail.stops.size():
		if city.trail.forked and city.trail.local_step>0 and i in [1,2] and i != city.trail.chosen+1:
			continue
		_steps(city,city.trail.stops[i],i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = profile
	arrays[Mesh.ARRAY_TEX_UV2] = mapping
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var finish := ShaderMaterial.new()
	finish.shader = Surface
	finish.set_shader_parameter("timber", KEYSTONE[city.chapter])
	finish.set_shader_parameter("fascia", SHADE[city.chapter])
	finish.set_shader_parameter("district", city.chapter)
	finish.set_shader_parameter("metres",size_factor)
	finish.set_shader_parameter("wear",[PLANKS,COBBLE,STONE,STONE][city.chapter])
	finish.set_shader_parameter("art",city.painting)
	finish.set_shader_parameter("projection",Vector2(sin(city.pitch),-cos(city.pitch)))
	finish.set_shader_parameter("pixels",city.SCALE/city.units)
	var street := MeshInstance3D.new()
	street.name = "HighStreet"
	street.mesh = mesh
	street.material_override = finish
	city.space.add_child(street)

func _vertex(p: Vector3, radius: float, side: float, normal := Vector3.UP) -> void:
	vertices.append(p)
	profile.append(Vector2(radius,side))
	mapping.append(board_uv)
	normals.append(normal)

func _join(a: int, b: int) -> void:
	indices.append_array(PackedInt32Array([a,b,a+1,a+1,b,b+1]))

func _edge(inner: Vector3, outer: Vector3) -> void:
	var normal := inner.direction_to(outer)
	_vertex(inner,.89,0.)
	_vertex(outer.lerp(inner,.18),.98,.04,Vector3.UP.lerp(normal,.31).normalized())
	_vertex(outer - Vector3.UP*.059*size_factor,1.,.27,normal)
	_vertex(outer - Vector3.UP*.21*size_factor,1.,1.,normal)

func _span(city, index: int) -> void:
	var curve: Curve2D = city.trail.paths[index]
	var length := curve.get_baked_length()
	var slices := maxi(2,ceili(length/(8.5*size_factor)))
	var old := -1
	var pier := 0.0
	var feet: Array[Vector3] = []
	var count := 0
	for i in range(slices+1):
		var d := length*i/slices
		var p := curve.sample_baked(d,true)
		var lead := 14.0*size_factor
		var tangent := curve.sample_baked(maxf(0,d-lead)).direction_to(curve.sample_baked(minf(length,d+lead)))
		var across := tangent.orthogonal()
		var width := (27.0 + 2.8*sin(d*.016 + index) + 1.1*sin(.043*d))*size_factor
		width += 6.0*size_factor*(1.0-smoothstep(0.,64.*size_factor,minf(d,length-d)))
		var start := vertices.size()
		# Separate the two merging approaches in depth without shifting their
		# projection. This also keeps shadow-map noise off the fork.
		var lift: Vector3 = city.camera.basis.z*(.032*(index%4))
		var a: Vector3 = city.street_point(p-across*width)+lift
		var b: Vector3 = city.street_point(p+across*width)+lift
		board_uv = Vector2(d/(158.*size_factor),.20)
		_edge(a.lerp(b,.055),a)
		board_uv.y = .80
		_edge(b.lerp(a,.055),b)
		board_uv.y = .20
		_vertex(a.lerp(b,.055),.89,0.)
		board_uv.y = .50
		_vertex(a.lerp(b,.5),0.,0.)
		board_uv.y = .80
		_vertex(b.lerp(a,.055),.89,0.)
		if old>=0:
			for k in [0,1,2,4,5,6,8,9]:
				_join(old+k,start+k)
		old = start
		if d < pier:
			continue
		pier = d + 49.0*size_factor
		# Keep crossings and junctions clear of fence posts.
		if d < 37.*size_factor or length-d < 36.*size_factor or _merging(city,index,p):
			feet.clear()
			continue
		var next: Array[Vector3] = [a.lerp(b,.04),b.lerp(a,.04)]
		_supports(city,feet,next,count)
		feet = next
		count += 1

func _merging(city, path: int, p: Vector2) -> bool:
	for i in city.trail.paths.size():
		if i == path or not city.trail.shown(i):
			continue
		if city.trail.paths[i].get_closest_point(p).distance_to(p) < 57.0*size_factor:
			return true
	return false

func _supports(city, previous: Array[Vector3], feet: Array[Vector3], count: int) -> void:
	var post: String = ["railpost_oak","railpost_iron","railpost_iron","railpost_sun"][city.chapter]
	var trim: String = ["timber","bronze","timber","gold"][city.chapter]
	var back := 1 if feet[1].z < feet[0].z else 0
	for i in 2:
		var p := feet[i]
		if city.chapter in [0,2] and count%2==0:
			var height: float = (p.y-city.SEA_LEVEL*city.units+.2)/1.64
			city.place("pier",p-Vector3.UP*.17,Vector3(1.49,height,1.49))
		var high := i == back
		city._drop(post,p,.88 if high else .51)
		if high and count%4 == 1:
			city._drop("lightpost",p,.88)
		if not high and city.chapter == 1 and count%5 == 2:
			city._drop("hanging_fern",p+Vector3.UP*.03,.49*size_factor,count)
		if previous.is_empty():
			continue
		var old := previous[i]
		var down := Vector3.DOWN*.22
		if high:
			city._beam(old+Vector3.UP*.37,p+Vector3.UP*.37,.048,trim)
		city._beam(old+down,p+down,.095,trim)
		if city.chapter in [0,1,2]:
			city._beam(old-Vector3.UP*1.13,p+down,.125,"timber")
			city._beam(old-Vector3.UP*1.13,p-Vector3.UP*1.13,.115,trim)
		if city.chapter == 2:
			city._beam(old+down,p-Vector3.UP*1.13,.078,"bronze")
		if city.chapter == 3 and not high:
			var start := old+down
			for j in 6:
				var fraction := (j+1)/6.
				var next := old.lerp(p,fraction)-Vector3.UP*(.22+.39*sin(fraction*PI))
				city._beam(start,next,.064,"gold")
				start = next

func _steps(city, center: Vector2, index: int) -> void:
	var landing: Vector3 = city.street_point(center)
	var start := vertices.size()
	# Place the whole landing just above the incoming decks so boards
	# across the threshold always lie parallel to the shopfront.
	var lift: Vector3 = city.camera.basis.z*.128
	board_uv = Vector2(.5,.5)
	_vertex(landing+lift,0.,0.)
	for i in 25:
		var angle := TAU*i/24.
		var radial := Vector2.from_angle(angle)
		var delta := radial*Vector2(49,36)*size_factor
		if city.chapter in [0,2]:
			delta /= maxf(maxf(absf(radial.x),absf(radial.y)),.79)
		board_uv = Vector2(.5,.5) + Vector2(delta.y,delta.x)/(158.*size_factor)
		var rim: Vector3 = city.street_point(center+delta)+lift
		_edge((landing+lift).lerp(rim,.89),rim)
		if i > 0:
			var edge := vertices.size()-4
			indices.append_array(PackedInt32Array([start,edge-4,edge]))
			for j in 3:
				_join(edge-4+j,edge+j)
	_foundation(city,landing,index)

func _foundation(city, landing: Vector3, index: int) -> void:
	var s := size_factor
	var behind: Vector3 = landing - city.camera.basis.z*.56*s
	var style: String = ["timber","bronze","timber","gold"][city.chapter]
	# Stations have real foundations. The area facing the street stays
	# open, with the stair and shop goods on the building side.
	if city.chapter in [1,2]:
		var base: Vector3 = behind+Vector3(-.14,-.14,-.41)*s
		var girth := 1.84 if city.chapter==1 else 1.48
		city.place("karst"+str(city.chapter),base,Vector3(girth,2.1,1.77)*s,Basis(Vector3.UP,index*1.4))
		if city.chapter == 1:
			city._drop("hanging_fern",behind+Vector3(-.93,-.24,.77)*s,.74*s,index*.64)
	else:
		for side in [-1,1]:
			var foot := landing+Vector3(.72*side,-.22,.69)*s
			var height: float = (foot.y-city.SEA_LEVEL*city.units+.2)/1.64 if city.chapter == 0 else .44*city.units
			city.place("pier",foot,Vector3(1.52,height,1.52))
	for k in 4:
		var high := Vector3(.0,.045*k-.035,-.92-.224*k)*s
		var limit := Vector3.RIGHT*(.76-.046*k)*s
		city._beam(behind+high-limit,behind+high+limit,.245*s,style,.145*s)
	city._drop("lightpost",landing+Vector3(-.79,.03,-.65)*s,.84*s)
	if city.chapter in [0,2] and index%3!=1:
		city._drop("quay_cargo",landing+Vector3(-.66,.05,-.99)*s,.47*s,.13)

extends Node3D
## A turned wooden post and a stitched, swallowtail mail flag. All landings
## share one mesh. The station clock drives the cloth, even after a pause.
const Silk = preload("res://scripts/presentation/atlas_waypost.gdshader")
static var shape: ArrayMesh
var finish := ShaderMaterial.new()
var phase := 0.0
var lit := false

func setup(city, index: int) -> void:
	name = "Waypost%d" % index
	if shape == null:
		shape = _model()
	var mast := MeshInstance3D.new()
	mast.mesh = shape
	finish.shader = Silk
	finish.set_shader_parameter("visited",index <= city.trail.current_point)
	mast.material_override = finish
	mast.extra_cull_margin = 0.15
	add_child(mast)
	phase = index * 2.39 + city.chapter
	pose(0.0,city.reduced)

func set_active(hot: bool) -> void:
	if hot != lit:
		lit = hot
		finish.set_shader_parameter("lit",lit)

func pose(t: float, quiet: bool) -> void:
	finish.set_shader_parameter("wind",phase + (0.0 if quiet else t * 2.85))

static func _model() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A flat pigment per facet keeps the silhouette legible in the overview.
	# The two negative UV rows are the wood/metal and the lantern glass.
	var profile := [Vector2(.135,0),Vector2(.135,.09),Vector2(.089,.135),
		Vector2(.089,.235),Vector2(.052,.25),Vector2(.047,.615),Vector2(.067,.625),
		Vector2(.067,.662),Vector2(.045,.67),Vector2(.043,1.008),Vector2(.115,1.04),
		Vector2(.115,1.078),Vector2(.078,1.095),Vector2(.087,1.199),
		Vector2(.138,1.202),Vector2(.138,1.235),Vector2(.04,1.30),Vector2(0,1.345)]
	var pigments := ["39272a","a3754d","53342c","c69558","724630","3e2727",
		"bc8952","663922","925535","b58147","382426","7c4529","ffce75",
		"3b2523","432928","ad7245","e6b777"]
	for i in 10:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/10.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/10.0)
		var shade := .74 + .36 * maxf(0.0,(a+b).normalized().dot(Vector3(-.78,0,.63)))
		for j in pigments.size():
			var low: Vector2 = profile[j]
			var high: Vector2 = profile[j+1]
			var glass := j == 12
			mesh.set_uv(Vector2(0,-2 if glass else -1))
			mesh.set_color(Color(pigments[j]) * Color(shade,shade,shade))
			var left := a*low.x + Vector3.UP*low.y
			var right := b*high.x + Vector3.UP*high.y
			mesh.add_vertex(left)
			mesh.add_vertex(right)
			mesh.add_vertex(b*low.x + Vector3.UP*low.y)
			if high.x > 0:
				mesh.add_vertex(left)
				mesh.add_vertex(a*high.x + Vector3.UP*high.y)
				mesh.add_vertex(right)
	# Fold the pennant slightly towards the angled camera. Both pointed
	# ends of the notched hem move with the same waves as the stitched seal.
	mesh.set_color(Color.WHITE)
	for i in 16:
		for j in 4:
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var uv: Vector2 = (Vector2(i,j)+corner)/Vector2(16,4)
				var edge := 1.0 - .185*(1.0-absf(2.0*uv.y-1.0))
				var x := lerpf(uv.x,edge,maxf(0,(uv.x-.75)*4.0))
				mesh.set_uv(Vector2(x,uv.y))
				mesh.add_vertex(Vector3(.035+x*.735,1.131-.45*uv.y,(uv.y-.5)*.16))
	mesh.index()
	return mesh.commit()

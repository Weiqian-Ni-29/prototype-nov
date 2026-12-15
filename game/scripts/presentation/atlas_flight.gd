extends MultiMeshInstance3D
## One reusable batch per district. Local dimensions are the same units as the
## architecture, so depth, occlusion and drift are stable when the camera moves.
var leaves: bool

func setup(garden: bool) -> void:
	leaves = garden
	name = "VentLeaves" if garden else "PaperLanterns"
	hide()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	faces.set_smooth_group(-1)
	if garden:
		_leaf(faces)
	else:
		_lantern(faces)
	faces.generate_normals()
	var paper := StandardMaterial3D.new()
	paper.vertex_color_use_as_albedo = true
	paper.vertex_color_is_srgb = true
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	paper.roughness = 1.0
	paper.emission_enabled = true
	paper.emission = Color("1f2b1d") if garden else Color("492112")
	faces.set_material(paper)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = faces.commit()
	multimesh.instance_count = 16 if leaves else 6

func pose(progress: float) -> void:
	for i in multimesh.instance_count:
		var t := clampf(progress * 1.29 - 0.056 * (i % 6), 0.0, 1.0)
		var p: Vector3
		var angles: Vector3
		if leaves:
			# The valve lifts the leaves, then gravity takes over. Each folded
			# blade rocks independently as it slips across the current.
			var drift := TAU * t + i * 2.4
			p = Vector3(6.1 * t * sin(2.4*i) + 0.46 * sin(drift),
				t * (11.3 - 14.7 * t) + 0.33 * sin(drift * 2.0),
				(0.55 + 1.48 * t) * cos(2.4*i))
			angles = Vector3(1.1 * sin(drift), drift + i, 1.3 * sin(drift * 1.8))
		else:
			# Stagger the release across the awning and lean into the breeze.
			var sway := sin(5.0 * t + i)
			p = Vector3((i - 2.5) * 0.91 + 0.28 * sway + t * 0.52,
				-0.64 + t * (4.68 + 0.6 * (i % 3)), 0.51 * cos(t * 3.0 + i))
			angles = Vector3(0.11 * cos(5.0*t+i), i + 0.91*t, 0.17 * sway)
		var growth := smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.75, 1.0, t))
		var basis := Basis.from_euler(angles).scaled(Vector3.ONE * maxf(0.001, growth))
		multimesh.set_instance_transform(i, Transform3D(basis, p))

func _triangle(faces: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, dye: Color) -> void:
	faces.set_color(dye.srgb_to_linear())
	faces.add_vertex(a)
	faces.add_vertex(b)
	faces.add_vertex(c)

func _leaf(faces: SurfaceTool) -> void:
	var stem := Vector3(-0.24, 0.05, 0.0)
	var tip := Vector3(0.27, -0.06, 0.0)
	var vein := Vector3(0.04, 0.03, 0.0)
	for side in [-1, 1]:
		var back := Vector3(-0.13, -0.02, side * 0.10)
		var edge := Vector3(-0.01, -0.04, side * 0.13)
		var front := Vector3(0.15, -0.04, side * 0.08)
		var dye := Color("789f59") if side < 0 else Color("adc77d")
		_triangle(faces, stem, back, vein, dye.darkened(0.08))
		_triangle(faces, vein, back, edge, dye)
		_triangle(faces, vein, edge, front, dye)
		_triangle(faces, vein, front, tip, dye.lerp(Color("d9b15b"), 0.45))

func _lantern(faces: SurfaceTool) -> void:
	# Radius and height of each ring, from bamboo foot to the top cap.
	var rings := [Vector2(0,-0.32),Vector2(0.12,-0.32),Vector2(0.12,-0.25),
		Vector2(0.20,-0.16),Vector2(0.24,0.05),Vector2(0.22,0.23),
		Vector2(0.16,0.28),Vector2(0.16,0.32),Vector2(0,0.32)]
	var band := [Color("d2874e"), Color("543628"), Color("b86339"), Color("f1bf6c"),
		Color("e6a058"), Color("ad5637"), Color("633924"), Color("8f5734")]
	for segment in 10:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * segment / 10)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (segment + 1) / 10)
		for k in band.size():
			var lo: Vector2 = rings[k]
			var hi: Vector2 = rings[k + 1]
			var left := a * lo.x + Vector3.UP * lo.y
			var right := b * hi.x + Vector3.UP * hi.y
			if lo.x > 0.0:
				_triangle(faces, left, b * lo.x + Vector3.UP * lo.y, right, band[k])
			if hi.x > 0.0:
				_triangle(faces, left, right, a * hi.x + Vector3.UP * hi.y, band[k])

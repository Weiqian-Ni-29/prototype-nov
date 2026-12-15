extends RefCounted
## Lighting lives inside each miniature city. It never modifies the shared
## meshes or the lights used by the battle board and wardrobe.
const SKIES := [
	[Color("9facdf"), Color("ffdfa4"), Color("ffc987"), -34.0, -52.0],
	[Color("a2cdd9"), Color("fff3cb"), Color("a8fff0"), -44.0, 42.0],
	[Color("a0acd8"), Color("ffd198"), Color("ff7238"), -30.0, -51.0],
	[Color("a1b1ed"), Color("ffe4b3"), Color("ffe390"), -39.0, 48.0],
]
# Coordinates in the original district painting, then elevation & reach.
const WINDOWS := [
	[[408, 354, 2.4, 3.6], [1259, 99, 8.3, 3.6], [633, 624, 1.2, 2.3]],
	[[482, 318, 3.7, 4.1], [469, 680, 1.8, 2.5], [1402, 232, 3.3, 2.8]],
	[[642, 644, 0.1, 4.8], [1226, 394, 2.7, 4.0], [346, 213, 2.0, 3.1]],
	[[1338, 301, -0.4, 6.6], [354, 540, 2.3, 4.3], [894, 497, 2.9, 2.3]],
]

static func build(city) -> void:
	var palette: Array = SKIES[city.chapter]
	var lights := city.space.find_children("*", "DirectionalLight3D", false, false) as Array
	var sun := lights[0] as DirectionalLight3D
	var rim := lights[1] as DirectionalLight3D
	var env: Environment = city.camera.environment
	env.ambient_light_color = palette[0]
	env.ambient_light_energy = 0.46
	sun.light_color = palette[1]
	sun.rotation_degrees = Vector3(palette[3], palette[4], 0)
	sun.shadow_bias = 0.038
	sun.shadow_normal_bias = 0.46
	sun.shadow_opacity = 0.86
	sun.light_energy = 1.32
	rim.rotation_degrees = Vector3(-18.0, 180.0 + palette[4], 0.0)
	rim.light_color = palette[0]
	rim.light_energy = 0.55
	for window in WINDOWS[city.chapter]:
		var light := OmniLight3D.new()
		light.position = city.point(Vector2(window[0],window[1]), window[2])
		light.omni_range = window[3] * city.units
		light.omni_attenuation = 1.6
		light.light_energy = 1.75
		light.light_color = palette[2]
		city.space.add_child(light)
	var veil := MeshInstance3D.new()
	veil.name = "AirPerspective"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	veil.mesh = quad
	veil.position.z = -1
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://scripts/presentation/atlas_air.gdshader")
	finish.render_priority = -120
	finish.set_shader_parameter("span", city.camera.far)
	finish.set_shader_parameter("chroma", [0.68, 0.59, 0.51, 0.55][city.chapter])
	finish.set_shader_parameter("mist", [Color("78868c"), Color("789495"), Color("706971"), Color("666b81")][city.chapter])
	finish.set_shader_parameter("sunward", Vector2(0.92 if palette[4] < 0.0 else 0.08, 0.08))
	veil.material_override = finish
	city.camera.add_child(veil)

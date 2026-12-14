shader_type spatial;

// Sculta encodes glTF COLOR_0 in linear light. Compatibility lights in sRGB.
uniform bool brass;
uniform bool lantern;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 dye = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		dye = pow(dye,vec3(.53));
	}
	float fine = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))));
	float wash = .025*sin(world.x*32.0+sin(world.z*25.0)+world.y*79.0);
	float shade = smoothstep(-2.35,.3,world.y)*.32+.68;
	ALBEDO = (dye*(.86 + wash + .045*fine) + vec3(.016,.022,.042))*shade;
	METALLIC = brass ? .29 : .025;
	ROUGHNESS = brass ? .38 : .81;
	if (lantern) {
		EMISSION = vec3(.62,.25,.041);
	} else {
		EMISSION = vec3(.019,.028,.059) * (.84-.64*shade);
	}
}

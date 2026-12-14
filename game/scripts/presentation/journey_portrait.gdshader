shader_type canvas_item;

// The blue cloth is the only part of the courier dyed at departure.
uniform int coat = -1;
uniform vec2 lamp = vec2(-1.0);
uniform float light = 0.0;
uniform vec4 sky : source_color = vec4(1.0);
uniform float attention = 0.0;

void fragment() {
	vec3 paint = COLOR.rgb;
	float value = dot(paint, vec3(0.2126, 0.7152, 0.0722));
	if (coat > 0) {
		float cloth = smoothstep(0.012, 0.105, paint.b - max(paint.r, paint.g));
		vec3 dye = coat == 1 ? vec3(1.90, 0.66, 0.48) : vec3(0.35, 1.22, 1.02);
		paint = mix(paint, value * dye, cloth);
	}
	paint = mix(vec3(value), paint, coat < 0 ? 1.2 : 1.06);
	// Reflect the landscape on the lit side, leaving the linework intact.
	paint *= mix(vec3(1.0), sky.rgb, 0.18 * UV.x) * (1.065 + attention * 0.06);
	vec2 d = UV - lamp;
	float distance2 = dot(d, d);
	paint += vec3(1.0, 0.46, 0.10) * light *
		(0.42 * exp(-distance2 * 170.0) + paint * 0.6 * exp(-distance2 * 12.0));
	COLOR.rgb = clamp(paint, vec3(0.0), vec3(1.0));
	COLOR.a *= 1.0 - smoothstep(0.68, 0.96, UV.y);
}

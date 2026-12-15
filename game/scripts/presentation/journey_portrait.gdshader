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
	if (coat >= 0) {
		float cloth = smoothstep(0.005, 0.064, paint.b - max(paint.r, paint.g));
		vec3 dye = coat == 0 ? vec3(1.18,1.21,1.21) :
			(coat == 1 ? vec3(.65,.68,.74) : vec3(1.36,.96,.72));
		paint = mix(paint, value * dye, cloth * smoothstep(.24,.41,UV.y));
	}
	paint = mix(vec3(value), paint, coat < 0 ? 0.76 : 0.85);
	// Reflect the landscape on the lit side, leaving the linework intact.
	paint *= mix(vec3(1.0), sky.rgb, 0.14 * UV.x) * (0.98 + attention * 0.04);
	vec2 d = UV - lamp;
	float distance2 = dot(d, d);
	paint += vec3(1.0, 0.46, 0.10) * light *
		(0.42 * exp(-distance2 * 170.0) + paint * 0.6 * exp(-distance2 * 12.0));
	COLOR.rgb = clamp(paint, vec3(0.0), vec3(1.0));
	COLOR.a *= 1.0 - smoothstep(0.68, 0.96, UV.y);
}

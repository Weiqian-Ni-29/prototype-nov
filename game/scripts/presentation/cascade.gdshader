shader_type spatial;
uniform float clock;
void fragment() {
	float f = sin(floor(UV.x*24.0)*34.94);
	float flow = sin(UV.y*27.0 - clock*8.0 + f*6.0);
	float edge = smoothstep(.78,1.0,UV.y);
	ALBEDO = mix(vec3(.035,.46,.55),vec3(.76,.98,1.0),clamp(.49+f*.21+flow*.18+edge,0.0,1.0));
	EMISSION = ALBEDO*.28;
}

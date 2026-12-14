shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D art : source_color, filter_linear, repeat_disable;
void fragment() {
	vec4 paint = texture(art, UV);
	float tilt = NORMAL.x + .46*NORMAL.y;
	float beam = UV.x + UV.y*.43 - .74 - tilt*2.1;
	float gild = pow(max(0., 1.-abs(beam)*3.8), 3.) * min(1.,abs(tilt)*4.);
	float rim = pow(1.-clamp(NORMAL.z,0.,1.),2.);
	ALBEDO = mix(vec3(.045,.078,.098),paint.rgb,paint.a)*(.78+.22*NORMAL.z)
		+ vec3(1.,.86,.53)*(.32*gild+.19*rim);
}

shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock;
void fragment() {
	float y = UV.y;
	float x = UV.x + .039*y*sin(13.*y-clock*3.);
	float grain = fract(sin(floor(x*35.)*38.87)*982.137);
	float streams = sin(y*(15.+6.*grain)-clock*(5.+grain)+grain*7.);
	float edge = smoothstep(0.,.26,x)*(1.-smoothstep(.73,1.,x));
	float veil = smoothstep(0.,.16,y)*(1.-smoothstep(.63,1.,y));
	ALBEDO = mix(vec3(.64,.83,.77),vec3(.997,1.,.926),.53+.33*streams);
	ALPHA = edge*veil*(.25+.40*grain+.21*streams);
}

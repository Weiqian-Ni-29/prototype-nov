shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, depth_test_disabled;

// Orthographic depth is linear even on the compatibility renderer. A short
// kernel gives contact shadows at the feet of railings and inside the eaves.
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float span;
uniform vec3 mist : source_color;
uniform float chroma;
uniform vec2 sunward;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1., 1.);
}

vec2 edge(vec2 uv, float z, float pen) {
	float diff = (textureLod(depth, uv, 0.).r - z) * span;
	float contact = smoothstep(.035,.32,diff) * (1.-smoothstep(.42,2.8,diff));
	return vec2(contact, smoothstep(.38,1.65,-diff)*pen);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dx = 1. / VIEWPORT_SIZE;
	float z = textureLod(depth, uv, 0.).r;
	// Use the nearest four depth taps for a fine, dark line on the near
	// side of silhouettes. The outer taps only contribute contact shadows.
	vec2 offsets[4] = vec2[4](vec2(1.,0.),vec2(0.,1.),vec2(2.,2.),vec2(2.,-2.));
	vec2 detail = vec2(0.);
	for (int i = 0; i < 4; i++) {
		vec2 v = dx * offsets[i];
		float pen = i < 2 ? 1. : 0.;
		detail += edge(uv + v,z,pen) + edge(uv - v,z,pen);
	}
	vec3 c = textureLod(scene, uv, 0.).rgb;
	float y = dot(c, vec3(0.25,0.64,0.11));
	// Local light survives even on a dark street. Keep the distant sets
	// quieter, with a cool shadow hue and a limited highlight range.
	float lamp = smoothstep(.68,.95,c.r) * smoothstep(.18,.52,c.r-c.b);
	float behind = 1. - smoothstep(.36,.57,z);
	c = mix(vec3(y),c,chroma + .16*lamp);
	c *= (1. - min(detail.x*.064,.28)) * vec3(.99,1.0,1.01);
	c = mix(c, c*vec3(.37,.33,.34),min(detail.y*.29,.47)*(1.-.47*lamp));
	c += vec3(.008,.023,.034) * (1.-y);
	c = mix(c,mist,behind*.16);
	float air = exp(-2.9*length(uv-sunward));
	c += vec3(.101,.083,.052) * air * (0.45+behind);
	c *= 1.0 - .13*dot(uv-.5,uv-.5);
	ALBEDO = min(c, vec3(.955,.905,.815));
	ALPHA = 1.0;
}

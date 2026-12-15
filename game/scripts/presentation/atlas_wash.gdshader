shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 projection;
uniform float pixels_per_unit = 48.;
uniform float pigment;
uniform bool brass;
uniform bool cloud_ring;
uniform bool piling;
varying vec3 world;
varying float elevation;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	elevation = VERTEX.y;
}
// Broken vertical rock seams, fixed to the cliffs at any camera position.
float quarry(vec2 p) {
	vec2 q = floor(p);
	vec2 t = smoothstep(vec2(0.),vec2(1.),fract(p));
	float index = dot(q,vec2(1.,141.));
	vec4 chips = fract(437.7*sin(index+vec4(0.,1.,141.,142.)));
	return mix(mix(chips.x,chips.y,t.x),mix(chips.z,chips.w,t.x),t.y);
}
void fragment() {
	vec2 pixel = vec2(world.x,dot(world.zy,projection))*pixels_per_unit+vec2(836.,470.5);
	vec2 uv = pixel/vec2(1672.,941.);
	vec3 paint = texture(painting,uv).rgb;
	vec3 wash = textureLod(painting,uv,4.75).rgb;
	vec3 dye = COLOR.rgb;
	if (OUTPUT_IS_SRGB) { dye = pow(max(dye,vec3(0.)),vec3(.51)); }
	// Printed paper grain in surface space, crisp ink at grazing angles.
	float fleck = fract(52.982*fract(dot(floor(pixel*1.28),vec2(.06711,.00584))))-.5;
	float line = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float patina = sin(dot(world,vec3(1.3,6.2,2.7))+sin(world.y*4.+world.x*3.))*.06;
	float resolution = 1.-smoothstep(.56,1.25,fwidth(pixel.x));
	float grain = .024*sin(pixel.y*.917+sin(pixel.x*.055)) + fleck*.06*resolution;
	// Let the illustration tint the model, without projecting a second set
	// of windows, railings and paths through the foreground architecture.
	float grain_detail = clamp(dot(paint-wash,vec3(.25,.64,.11)),-.12,.12);
	vec3 color = mix(dye, wash, pigment*.75) + grain_detail*.07;
	if (pigment>.8) {
		// Stone picks up broken brushwork, but never the solid image of a
		// crane or staircase from the valley on the other side of the cliff.
		vec3 stone = mix(dye,wash,.33);
		vec2 q = pixel * vec2(.087,.025);
		float brush = quarry(q*vec2(3.6,5.3));
		float cleft = quarry(q + .23*brush);
		float crack = 1.-smoothstep(.01,.09,abs(cleft-.35));
		color = stone * (.86 + .28*cleft + .15*(brush-.5) - .16*crack);
	}
	vec3 ink = color*(1.01+patina+grain*.56-.44*line);
	// Cool the undersides and reserve metal highlights for copper and brass.
	float metal = brass ? smoothstep(.09,.31,dye.r-dye.b)*smoothstep(.25,.57,dye.g) : 0.;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL,0.)).y;
	float shade = smoothstep(-.52,.78,up);
	ALBEDO = ink * mix(vec3(.69,.752,.78),vec3(.90,.87,.83),shade);
	ROUGHNESS = .85-metal*.39+patina;
	METALLIC = .24*metal;
	SPECULAR = .13+.31*metal;
	bool lamp = dye.r > .96 && dye.g > .64 && dye.b < .47;
	EMISSION = lamp?vec3(.64,.32,.088):ink*.145+vec3(.019,.024,.034);
	if (pigment>.8 || piling) {
		// Fade supports into the painted valley in model space. The piles
		// are stretched to sea level but share the same local 1.64 m mesh.
		float foot = piling ? smoothstep(.54,1.56,-elevation) : smoothstep(1.05,3.85,-elevation);
		ALBEDO = mix(ALBEDO,paint*.18,foot);
		EMISSION = mix(EMISSION,paint*.56,foot);
	}
	if (cloud_ring) {
		float cloud = smoothstep(420.,643.,pixel.y);
		ALBEDO *= 1.-cloud;
		EMISSION = mix(EMISSION,paint*.84,cloud);
	}
}

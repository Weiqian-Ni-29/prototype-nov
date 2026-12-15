shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 projection;
uniform float pixels_per_unit = 48.;
uniform float pigment;
uniform bool brass;
uniform bool cloud_ring;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec2 pixel = vec2(world.x,dot(world.zy,projection))*pixels_per_unit+vec2(836.,470.5);
	vec2 uv = pixel/vec2(1672.,941.);
	vec3 paint = texture(painting,uv).rgb;
	vec3 wash = textureLod(painting,uv,4.).rgb;
	vec3 dye = COLOR.rgb;
	if (OUTPUT_IS_SRGB) { dye = pow(max(dye,vec3(0.)),vec3(.51)); }
	// Printed paper grain in surface space, crisp ink at grazing angles.
	float fleck = fract(52.982*fract(dot(floor(pixel*1.28),vec2(.06711,.00584))))-.5;
	float line = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float patina = sin(dot(world,vec3(1.3,6.2,2.7))+sin(world.y*4.+world.x*3.))*.06;
	float grain = .037*sin(pixel.y*.917+sin(pixel.x*.055)) + fleck*.104;
	float grain_detail = pixels_per_unit < 40. ? (.087 + pigment*.24) : .107;
	vec3 color = mix(dye, wash, pigment) + (paint-wash)*grain_detail;
	if (pigment>.8) { color = mix(dye,paint,pigment); }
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
	if (cloud_ring) {
		float cloud = smoothstep(420.,643.,pixel.y);
		ALBEDO *= 1.-cloud;
		EMISSION = mix(EMISSION,paint*.84,cloud);
	}
}

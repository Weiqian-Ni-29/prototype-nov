shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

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
	vec3 ink = color*(1.01+patina+grain-.49*line);
	ALBEDO = ink*.71;
	ROUGHNESS = brass?.52:.86;
	METALLIC = brass?.17:0.;
	bool lamp = dye.r > .96 && dye.g > .64 && dye.b < .47;
	EMISSION = lamp?vec3(.73,.38,.111):ink*.33+vec3(.043,.023,.034);
	if (cloud_ring) {
		float cloud = smoothstep(420.,643.,pixel.y);
		ALBEDO *= 1.-cloud;
		EMISSION = mix(EMISSION,paint*.84,cloud);
	}
}

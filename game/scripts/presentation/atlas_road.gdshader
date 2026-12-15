shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 timber : source_color;
uniform vec4 fascia : source_color;
uniform sampler2D wear : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D art : source_color, repeat_disable, filter_linear_mipmap;
uniform vec2 projection;
uniform float pixels;
uniform int district;
uniform float metres;
varying vec3 ground;
varying vec2 chart;
varying vec3 surface_normal;

void vertex() {
	ground = VERTEX / metres;
	chart = vec2(VERTEX.x, dot(VERTEX.zy, projection))*pixels/vec2(1672.,941.)+.5;
	surface_normal = (MODELVIEW_MATRIX * vec4(NORMAL,0.)).xyz;
}

void fragment() {
	// Transverse boards follow the bends. Setts stay aligned across landings.
	vec2 p = ground.xz;
	vec2 s = vec2(p.x*.96+p.y*.28,p.y*.96-p.x*.28);
	vec2 texel = district == 0 ? UV2 : s * (district == 1 ? .352 : .193);
	vec3 tile = texture(wear, texel, -.55).rgb;
	vec3 sky = textureLod(art,chart,4.35).rgb;
	float tone = dot(tile,vec3(.26,.62,.12));
	float pivot = district == 0 ? .248 : (district == 1 ? .44 : .37);
	// Group the scan into painted values and tint with the neighbourhood.
	float stain = clamp((tone-pivot)*1.14,-.27,.21);
	float brush = sin(4.*p.x+2.4*sin(p.y*3.5))*.018 + sin(11.*p.y + p.x*3.)*.009;
	float edge = smoothstep(.74,.99,UV.x+brush*3.);
	vec3 color = mix(timber.rgb,sky,.36)+stain+(tile-tone)*.33+brush;
	color = mix(color,fascia.rgb,.22*edge);
	float dappling = sin(p.x*1.47+sin(p.y*.84))*.5 + sin(p.y*.99+p.x*.37)*.5;
	color *= 1.+.084*dappling-.10*edge;
	color += vec3(.039,.034,.025)*smoothstep(.87,.97,UV.x);
	color = mix(color,fascia.rgb*(.98+stain-.42*UV.y),smoothstep(.04,.23,UV.y));
	NORMAL = normalize(surface_normal);
	ALBEDO = color*.75;
	EMISSION = color*.19 + vec3(.012,.011,.015);
	ROUGHNESS = .94;
}

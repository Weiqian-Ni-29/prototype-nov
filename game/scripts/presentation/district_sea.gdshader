shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform int district;
uniform float clock;
uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 ground : source_color;
uniform vec2 projection;
uniform float pixels_per_unit = 48.;
varying vec2 chart;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	chart = vec2(world.x, dot(world.zy, projection))*pixels_per_unit + vec2(836.,470.5);
}
float area(vec2 center, vec2 extent) {
	return 1.0-smoothstep(.36,1.,length((chart-center)/extent));
}
void fragment() {
	// Preserve the original distant skyline and its painted light. Close objects
	// cast into this layer. The extended edges fall away behind the map controls.
	vec2 uv = chart/vec2(1672.,941.);
	vec2 outside = abs(uv-clamp(uv,0.,1.));
	// The panorama can expose a narrow strip past its native 16:9 frame.
	// Reflect only the edge detail and fade it into the chapter sky.
	vec2 direction = sign(vec2(.5)-uv);
	vec2 coord = clamp(uv,0.,1.) + direction*outside*vec2(.84,.47);
	float margin = length(outside*vec2(1.4,1.));
	// Preserve the chunky painted skyline of the early district maps.
	vec2 grid = vec2(840.,473.);
	vec3 col = textureLod(painting,(floor(coord*grid)+.5)/grid,1.).rgb;
	col = mix(col,textureLod(painting,coord,4.8).rgb,smoothstep(0.,.061,margin));
	float edge = smoothstep(0.,.109,margin);
	col = mix(col,ground,edge*.94);
	vec2 p = chart;
	float t = clock;
	float glint = 0.;
	if (district==0) {
		float tidal = area(vec2(600,863),vec2(366,68)) + area(vec2(1290,757),vec2(139,115)) + area(vec2(1275,528),vec2(127,46));
		glint = tidal * smoothstep(.87,.98,sin(p.y*1.17+sin(p.x*.062+t)+t*2.) * cos(p.x*.033-t)) * .44;
	} else if (district==1) {
		float mist = area(vec2(779,724),vec2(770,381)) + area(vec2(971,216),vec2(264,370));
		glint = mist*(.053+.034*cos(.018*p.y+sin(p.x*.013)+t*.71));
	} else if (district==2) {
		glint = area(vec2(1021,815),vec2(290,188))*(.08+.06*sin(.061*p.x+.098*p.y+t*1.65));
	} else {
		glint = area(vec2(540,99),vec2(116))*(.075+.023*sin(t));
	}
	vec3 paint = col * (district==3?.83:.802);
	ALBEDO = paint*.23;
	EMISSION = paint*.70 + glint*(district==1?vec3(.62,.78,.76):vec3(.81,.55,.28));
}

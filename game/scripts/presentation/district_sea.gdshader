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
	// Keep the ink at native resolution. At close range tighten the linear
	// filter around texel centres without snapping the moving camera to a grid.
	vec2 texels = vec2(textureSize(painting,0));
	vec2 sample_pos = coord*texels - .5;
	vec2 f = fract(sample_pos);
	float footprint = max(abs(dFdx(chart.x)),abs(dFdy(chart.y)));
	vec2 shift = (smoothstep(vec2(0.),vec2(1.),f)-f)*.66*(1.-smoothstep(.25,.95,footprint));
	float lod = max(0.,log2(max(footprint,1.))-.2);
	vec3 col = textureLod(painting,coord+shift/texels,lod).rgb;
	if (margin > 0.) {
		col = mix(col,textureLod(painting,coord,3.4).rgb,smoothstep(0.,.085,margin));
	}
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
		// Separate the turning dial from the painted clock behind it.
		float dial = 1.-smoothstep(194.,486.,length(chart-vec2(1338,301)));
		col = mix(col,vec3(.22,.24,.39),.71*dial);
		glint = area(vec2(540,99),vec2(116))*(.075+.023*sin(t));
	}
	// A thin watercolour glaze separates the backdrop from the raised deck.
	// Leave the chapter skylines clear; painted piers are scenery, not roads.
	float haze = smoothstep(170.,470.,p.y) * (1.-smoothstep(684.,902.,p.y));
	vec3 paper = district==1?vec3(.37,.44,.40):district==3?vec3(.26,.26,.40):vec3(.39,.32,.29);
	col = mix(col,paper,haze*.17);
	vec3 paint = col * (district==3?.83:.802);
	ALBEDO = paint*.23;
	EMISSION = paint*.70 + glint*(district==1?vec3(.62,.78,.76):vec3(.81,.55,.28));
}

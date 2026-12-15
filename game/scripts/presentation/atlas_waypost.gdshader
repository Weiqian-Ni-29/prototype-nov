shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float wind;
uniform bool visited;
uniform bool lit;
varying float fold;

void vertex() {
	fold = 0.0;
	if (UV.y > -.5) {
		float u = UV.x;
		float wave = wind - 6.2*u + .47*UV.y;
		fold = sin(wave)*u;
		VERTEX.z += .076*fold;
		VERTEX.y += u*(.047*sin(wave + .7) - .052 + .009*sin(wave*2.1));
	}
}

// Smooth one screen pixel at either zoom, including the diagonals of the flap.
float fill(float distance_to_ink) {
	float aa = clamp(fwidth(distance_to_ink)*.66,.002,.068);
	return 1.-smoothstep(-aa,aa,distance_to_ink);
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (UV.y > -.5) {
		float u = UV.x;
		float v = UV.y;
		float edge = 1. - .185*(1.-abs(2.*v-1.));
		float seam = min(min(u,edge-u),min(v,1.-v)*.6);
		vec3 ink = vec3(.17,.102,.11);
		vec3 wheat = vec3(1.,.855,.545);
		vec3 silk = visited ? vec3(.10,.34,.345) : vec3(.68,.185,.12);
		float grain = sin(u*38.+v*71.)*.013 + sin(u*122.-v*18.)*.012;
		silk += grain + .065*fold + .04*(.5-v);
		paint = mix(silk,ink,fill(seam-.038));
		paint = mix(paint,wheat,.7*fill(abs(seam-.066)-.012));

		// Stamped envelope in the centre of the field.
		vec2 p = UV - vec2(.435,.495);
		float letter = max(abs(p.x)-.221,abs(p.y)-.226);
		float flap = abs(p.y-.056+1.04*abs(p.x))-.043;
		vec3 seal = mix(wheat,ink,.94*fill(flap));
		paint = mix(paint,seal,fill(letter));
		if (lit) {
			paint += vec3(.18,.125,.052)*(1.-u*.52);
		}
	} else if (UV.y < -1.5) {
		paint = lit ? vec3(1.,.935,.65) : paint*vec3(.96,.86,.7);
	} else if (lit) {
		paint += vec3(.13,.066,.022);
	}
	ALBEDO = paint;
}

shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float elapsed;
uniform float closure;

float hash(vec2 id) {
	vec3 s = fract(id.xyx * vec3(.137, .113, .173));
	s += dot(s, s.yzx + 19.1);
	return fract((s.x+s.y)*s.z);
}

float smoke(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i + vec2(1,0)),f.x),
		mix(hash(i + vec2(0,1)),hash(i + vec2(1)),f.x),f.y);
}

void fragment() {
	// Fire streams from the two moving edges. Cooling embers fall separately.
	float edge = abs(abs(UV.x*2.-1.) - (1.-closure));
	vec2 p = vec2(edge*19., UV.y*4.8+elapsed*6.1);
	p.x += .49*sin(6.*p.y+3.7*elapsed);
	float fuel = smoke(p*1.45) + .48*smoke(p*3.9) + .22*smoke(p*8.);
	float burn = clamp((fuel-.23)*(.28+1.07*UV.y)-edge*5.3,0.,1.);
	float line = exp(-edge*94.) * (.18+.8*exp(-4.1*elapsed));
	float heat = exp(-edge*12.)*.23;
	float fade = (1.-smoothstep(.35,.92,elapsed))*smoothstep(.01,.16,closure);
	float seal = 1.-.93*(1.-smoothstep(.08,.28,abs(UV.y-.47)))*smoothstep(.90,.999,closure);
	vec3 color = vec3(1.,.22,.035)*(burn+heat) + vec3(1.,.65,.22)*(line+burn*burn);
	COLOR = vec4(color,fade*seal);
}

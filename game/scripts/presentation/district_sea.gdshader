shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform int district;
uniform float clock;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 foam : source_color;
varying vec2 chart;

float hash(vec2 p) {
	vec3 a = fract(p.xyx*vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float noise(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i), hash(i+vec2(1.0,0.0)), f.x),
		mix(hash(i+vec2(0.0,1.0)), hash(i+1.0), f.x), f.y);
}
void vertex() {
	chart = VERTEX.xz;
}
void fragment() {
	vec2 uv = chart;
	float t = clock;
	float n = noise(uv*.32+vec2(t*.041,0.0))*.7 + noise(uv*.8-t*.073)*.3;
	vec3 color = mix(deep,shallow, smoothstep(.13,.87,n));
	float light;
	if (district < 2) {
		vec2 waves = uv*vec2(1.12,5.1);
		waves.y += n*3.0 + sin(uv.x*1.6+t)*.36;
		float chop = noise(waves-vec2(.29,.77)*t)*.65+noise(waves*1.72+vec2(.45,.38)*t)*.35;
		light = smoothstep(.712,.854,chop);
		color += (chop-.42)*shallow*.38;
	} else if (district == 2) {
		vec2 flow = vec2(uv.x*.67,uv.y)+vec2(t*.07,n*2.5);
		float vein = abs(noise(flow)+.234*noise(flow*3.0)-.61);
		light = (1.0-smoothstep(.009,.046,vein))*(.21+n*.84);
		color *= .52+n;
	} else {
		float clouds = noise(uv*.58+vec2(n,t*.09))*.64+n*.59;
		color = mix(deep, shallow, smoothstep(.36,.99,clouds));
		light = smoothstep(.66,.97,clouds)*.67 + .17*smoothstep(.77,.81,clouds);
	}
	ALBEDO = mix(color,foam,light*.46)*.66;
	EMISSION = foam*light*(district==2?.63:.16);
}

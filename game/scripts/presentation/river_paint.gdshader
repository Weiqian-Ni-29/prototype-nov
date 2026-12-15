shader_type canvas_item;

// Quantize the paint in its own coordinates. No filter on live text, edges
// of controls, or portraits. The grid follows the picture as the camera moves.
uniform float chroma;
void fragment() {
	vec2 grid = vec2(.5)/TEXTURE_PIXEL_SIZE;
	vec3 rgb = texture(TEXTURE,(floor(UV*grid)+.5)/grid).rgb;
	float y = dot(rgb,vec3(.25,.64,.11));
	vec3 ink = vec3(.017,.044,.065)*(1.-y);
	COLOR.rgb = mix(vec3(y),rgb,chroma)*vec3(.82,.835,.83) + ink;
}

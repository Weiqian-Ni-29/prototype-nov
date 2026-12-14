shader_type canvas_item;

// Keep the chapter's own sky and soil colours in the margins of the full view.
void fragment() {
	vec3 glow = textureLod(TEXTURE, UV, 5.0).rgb;
	COLOR = vec4(glow * vec3(0.37, 0.42, 0.50), 1.0);
}

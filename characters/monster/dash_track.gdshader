shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.54);
}

void fragment() {
	float wobble = sin(UV.y * 53.0) * 0.027 + sin(UV.y * 19.0) * 0.035;
	float grooves = min(abs(UV.x - 0.31 + wobble), abs(UV.x - 0.68 - wobble));
	float edges = 1.0 - smoothstep(0.06, 0.19, grooves);
	float ends = smoothstep(0.0, 0.11, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y));
	float dirt = grain(floor(UV * vec2(51.0, 210.0)));
	ALBEDO = mix(vec3(0.08, 0.055, 0.04), vec3(0.18, 0.135, 0.093), dirt);
	ALPHA = edges * ends * mix(0.61, 0.97, dirt);
}

shader_type spatial;
render_mode cull_disabled;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float wave_a = sin(world_xz.x * 2.1 + world_xz.y * 1.07 + TIME * 0.75);
	float wave_b = cos(world_xz.y * 3.4 - world_xz.x * 0.61 - TIME * 0.52);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.075 * wave_a, 1.0, 0.050 * wave_b));
	float ripple = smoothstep(0.65, 1.65, wave_a + wave_b);
	float reflected_sky = pow(1.0 - max(dot(VIEW, NORMAL), 0.0), 3.0);
	float silt = sin(world_xz.x * 0.48 - world_xz.y * 0.30) * sin(world_xz.y * 0.40);
	vec3 peat_water = mix(vec3(0.036, 0.062, 0.046), vec3(0.083, 0.119, 0.075), silt * 0.5 + 0.5);
	ALBEDO = mix(peat_water, vec3(0.17, 0.22, 0.19), reflected_sky * 0.55 + ripple * 0.16);
	ROUGHNESS = 0.29;
	SPECULAR = 0.61;
}

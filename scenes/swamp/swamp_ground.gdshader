shader_type spatial;

varying vec2 world_xz;

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.54);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), blend.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), blend.x), blend.y);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float coarse = value_noise(world_xz * 0.31);
	float mottling = value_noise(world_xz * 1.6);
	float grit = value_noise(world_xz * 12.0);
	float ground_mix = coarse * 0.55 + mottling * 0.30 + grit * 0.15;
	vec3 moss = mix(vec3(0.071, 0.083, 0.039), vec3(0.148, 0.160, 0.069), ground_mix);
	vec3 clay = mix(vec3(0.082, 0.057, 0.034), vec3(0.201, 0.146, 0.086), ground_mix);
	float lane_z = 1.55 * sin(world_xz.x * 0.12) + 1.10 * sin(world_xz.x * 0.039);
	float lane_distance = abs(world_xz.y - lane_z) + (mottling - 0.5) * 0.8;
	float lane = 1.0 - smoothstep(1.5, 2.8, lane_distance);
	float ruts = 1.0 - smoothstep(0.08, 0.28, abs(abs(world_xz.y - lane_z) - 0.82));
	float peat = smoothstep(0.47, 0.71, coarse + 0.14 * mottling);
	ALBEDO = mix(moss, clay, max(lane, peat * 0.74)) * (1.0 - ruts * 0.18 * lane);
	ROUGHNESS = mix(0.96, 0.66, lane * mottling);
	SPECULAR = 0.24;
}

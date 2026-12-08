shader_type spatial;

uniform float forest_floor : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D ground_noise : repeat_enable, filter_linear_mipmap;

varying vec2 world_xz;
varying float slope;
varying float lane_z;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	slope = 1.0 - clamp(NORMAL.y, 0.0, 1.0);
	lane_z = 1.55 * sin(world_xz.x * 0.12) + 1.10 * sin(world_xz.x * 0.039);
}

void fragment() {
	// The seamless texture covers 64 lattice cells in each direction.
	float coarse = texture(ground_noise, world_xz * (0.31 / 64.0)).r;
	float mottling = texture(ground_noise, world_xz * (1.6 / 64.0)).r;
	float grit = texture(ground_noise, world_xz * (12.0 / 64.0)).r;
	float ground_mix = coarse * 0.55 + mottling * 0.30 + grit * 0.15;
	vec3 moss = mix(vec3(0.071, 0.083, 0.039), vec3(0.148, 0.160, 0.069), ground_mix);
	vec3 clay = mix(vec3(0.082, 0.057, 0.034), vec3(0.201, 0.146, 0.086), ground_mix);
	moss = mix(moss, mix(vec3(0.078, 0.100, 0.045), vec3(0.205, 0.235, 0.115), ground_mix), forest_floor);
	clay = mix(clay, mix(vec3(0.12, 0.092, 0.055), vec3(0.27, 0.21, 0.12), ground_mix), forest_floor);
	float lane_distance = abs(world_xz.y - lane_z) + (mottling - 0.5) * 0.8;
	float lane = 1.0 - smoothstep(1.5, 2.8, lane_distance);
	float ruts = 1.0 - smoothstep(0.08, 0.28, abs(abs(world_xz.y - lane_z) - 0.82));
	float peat = smoothstep(0.47, 0.71, coarse + 0.14 * mottling);
	peat *= mix(1.0, 0.44, forest_floor);
	ALBEDO = mix(moss, clay, max(lane, peat * 0.74)) * (1.0 - ruts * 0.18 * lane);
	vec3 exposed_soil = mix(clay, vec3(0.24, 0.21, 0.16), forest_floor * 0.62);
	ALBEDO = mix(ALBEDO, exposed_soil, smoothstep(0.045, 0.18, slope + mottling * 0.025) * 0.72);
	ROUGHNESS = mix(0.96, 0.66, lane * mottling);
	SPECULAR = 0.24;
}

shader_type spatial;
render_mode cull_disabled;

uniform sampler2D fabric_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D fabric_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D fabric_orm : filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 fabric = texture(fabric_color, UV).rgb;
	float green_cloth = smoothstep(0.005, 0.035, fabric.g - max(fabric.r, fabric.b) * 1.16);
	vec3 blue_cloth = vec3(fabric.r * 0.56, fabric.g * 0.82, fabric.g * 1.66 + fabric.b * 0.15);
	ALBEDO = mix(fabric, blue_cloth, green_cloth);
	NORMAL_MAP = texture(fabric_normal, UV).rgb;
	vec3 orm = texture(fabric_orm, UV).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}

shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 paint : source_color = vec4(0.72, 0.34, 0.27, 1.0);
uniform sampler2D metal_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 normal_abs = abs(normalize(world_normal));
	vec2 sheet = normal_abs.y > max(normal_abs.x, normal_abs.z) ? world_position.xz :
			vec2(dot(world_position.xz, normalize(vec2(-world_normal.z + 0.0001, world_normal.x))), world_position.y);
	vec2 patina = texture(wear, sheet * vec2(0.32, 0.068)).rg;
	float flake = smoothstep(0.67, 0.81, patina.r) * smoothstep(0.40, 0.77, patina.g);
	float streak = smoothstep(0.31, 0.73, patina.g) * (1.0 - normal_abs.y);
	vec3 oxide = mix(vec3(0.066, 0.033, 0.023), vec3(0.18, 0.20, 0.22), patina.g);
	ALBEDO = mix(paint.rgb * (0.85 + 0.18 * patina.r - 0.10 * streak), oxide, flake);
	ROUGHNESS = mix(0.42 - 0.10 * streak, 0.72, flake);
	METALLIC = 0.08 + flake * 0.58;
	CLEARCOAT = 0.31 * (1.0 - flake);
	CLEARCOAT_ROUGHNESS = 0.33;
	// Box meshes provide face tangents. UV sampling by metres keeps the relief
	// scale independent of the length of an individual crane member.
	NORMAL_MAP = texture(metal_normal, sheet * 2.1).rgb;
	NORMAL_MAP_DEPTH = 0.12 + flake * 0.22;
}

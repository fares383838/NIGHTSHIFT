shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 metal_color : source_color = vec4(0.60, 0.65, 0.69, 1.0);
uniform sampler2D surface_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 weights = pow(abs(normalize(world_normal)), vec3(5.0)) + vec3(0.001);
	weights /= weights.x + weights.y + weights.z;
	float zinc = texture(surface_grain, world_position.zy * 9.0).r * weights.x
		+ texture(surface_grain, world_position.xz * 9.0).r * weights.y
		+ texture(surface_grain, world_position.xy * 9.0).r * weights.z;
	vec2 run_uv = vec2(dot(world_position.xz, vec2(0.74, 0.67)) * 0.74, world_position.y * 0.075);
	float runoff = smoothstep(0.23, 0.52, texture(surface_grain, run_uv).r);
	ALBEDO = metal_color.rgb * mix(0.52, 1.21, zinc) * mix(0.76, 1.0, runoff);
	METALLIC = mix(0.78, 0.93, runoff);
	float patina = smoothstep(0.04, 0.35, zinc);
	ROUGHNESS = clamp(mix(0.46, 0.25, runoff) + (0.5 - patina) * 0.16, 0.18, 0.57);
	// Small variations in zinc relief follow all faces, including tubes without tangents.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 s = cross(dy, NORMAL);
	vec3 t = cross(NORMAL, dx);
	float det = dot(dx, s);
	if (abs(det) > 1e-10) {
		float relief = zinc * 0.0012;
		NORMAL = normalize(abs(det) * NORMAL - sign(det) * (s * dFdx(relief) + t * dFdy(relief)));
	}
	SPECULAR = 0.52;
	CLEARCOAT = 0.13;
	CLEARCOAT_ROUGHNESS = 0.18;
}

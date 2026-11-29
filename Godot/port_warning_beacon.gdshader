shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying float offset;

void vertex() {
	offset = fract(dot(MODEL_MATRIX[3].xz, vec2(0.0431, 0.0277)));
}

void fragment() {
	float phase = fract(TIME * 0.61 + offset);
	float primary = 1.0 - smoothstep(0.10, 0.13, phase);
	float tail = smoothstep(0.20, 0.23, phase) * (1.0 - smoothstep(0.30, 0.34, phase));
	float power = max(primary, tail * 0.70);
	ALBEDO = vec3(0.15, 0.011, 0.009);
	ROUGHNESS = 0.28;
	SPECULAR = 0.65;
	EMISSION = vec3(1.0, 0.043, 0.016) * (0.04 + power * 9.5);
}

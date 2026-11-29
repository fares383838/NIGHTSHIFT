shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 shaded_tint : source_color = vec4(0.077, 0.148, 0.100, 1.0);
uniform vec4 young_tint : source_color = vec4(0.222, 0.337, 0.139, 1.0);

void vertex() {
	float seed = dot(MODEL_MATRIX[3].xz, vec2(0.39, 0.31));
	float movement = sin(TIME * 1.66 + seed + VERTEX.y * 2.4);
	float flutter = sin(TIME * 4.02 + seed * 2.0 + VERTEX.z * 16.0);
	VERTEX.xz += vec2(movement + flutter * 0.18, movement * 0.59) * UV.y * 0.014 * pow(max(VERTEX.y, 0.0), 1.7);
}

void fragment() {
	float distance_to_midrib = abs(UV.x - 0.5);
	float main_vein = 1.0 - smoothstep(0.018, 0.045 + fwidth(UV.x), distance_to_midrib);
	float branching = abs(fract(UV.y * 6.3 - distance_to_midrib * 2.15) - 0.5);
	float side_veins = (1.0 - smoothstep(0.036, 0.11 + fwidth(UV.y) * 2.0, branching))
		* (1.0 - smoothstep(0.10, 0.49, distance_to_midrib));
	float tissue = smoothstep(0.095, 0.94, COLOR.r);
	vec3 pigment = mix(shaded_tint.rgb, young_tint.rgb, tissue);
	float vein = max(main_vein, side_veins * 0.48) * (1.0 - smoothstep(0.08, 0.40, fwidth(UV.y)));
	ALBEDO = pigment * (0.80 + COLOR.g * 0.34 + vein * 0.18);
	AO = mix(0.58, 1.0, smoothstep(0.0, 0.49, UV.y));
	ROUGHNESS = mix(0.76, 0.57, tissue);
	SPECULAR = 0.36;
	BACKLIGHT = pigment * (0.14 + tissue * 0.20);
}

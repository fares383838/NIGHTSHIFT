shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 smoke_tint : source_color = vec4(0.24, 0.066, 0.087, 1.0);
uniform float face_alpha : hint_range(0.0, 1.0) = 0.10;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.42;
uniform bool brake_on = false;

void fragment() {
	// Molded polycarbonate has a little orange peel under its polished surface.
	vec2 grain = UV * vec2(170.0, 123.0);
	vec2 footprint = fwidth(grain);
	float detail = 1.0 - smoothstep(0.30, 1.10, max(footprint.x, footprint.y));
	float peel = sin(grain.x * TAU + sin(grain.y * 1.7)) * sin(grain.y * TAU);
	float grazing = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);

	ALBEDO = mix(smoke_tint.rgb, smoke_tint.rgb * 0.42, grazing);
	ROUGHNESS = 0.087 + detail * (peel * 0.016 + 0.014) + grazing * 0.045;
	SPECULAR = 0.52;
	CLEARCOAT = 0.58;
	CLEARCOAT_ROUGHNESS = 0.085;
	// Scattered red light crosses the full lens while the LED guides provide the HDR highlights.
	float scatter = mix(0.24, 0.68, grazing) * (0.78 + peel * detail * 0.14);
	EMISSION = brake_on ? vec3(0.68, 0.006, 0.014) * scatter : vec3(0.0);
	ALPHA = mix(face_alpha, edge_alpha, grazing);
}

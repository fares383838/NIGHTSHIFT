shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec4 nail_bed : source_color = vec4(0.67, 0.40, 0.34, 1.0);
uniform vec4 nail_edge : source_color = vec4(0.87, 0.75, 0.65, 1.0);

void fragment() {
	float width = abs(UV.x - 0.5) * 2.0;
	float cuticle = 1.0 - smoothstep(0.0, 0.18, UV.y);
	float tip = smoothstep(0.78 - 0.13 * width, 0.99, UV.y);
	float ridges = sin(UV.x * 93.0 + sin(UV.x * 20.0)) * 0.020;
	vec3 color = mix(nail_bed.rgb, nail_edge.rgb, tip * 0.78 + cuticle * 0.16);
	ALBEDO = color * (0.91 + 0.09 * (1.0 - width) + ridges);
	ROUGHNESS = 0.34 + width * 0.12 + ridges;
	SPECULAR = 0.44;
	EMISSION = color * 0.09;
}

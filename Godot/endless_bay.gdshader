shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;
varying vec3 world_at;
uniform vec4 horizon_color : source_color = vec4(0.16, 0.125, 0.25, 1.0);
uniform vec4 deep_color : source_color = vec4(0.047, 0.064, 0.105, 1.0);

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_at.xz;
	float distance_to_bank = length(CAMERA_POSITION_WORLD.xz - p);
	float horizon = smoothstep(180.0, 3400.0, distance_to_bank);
	float phase = p.x * 0.51 + p.y * 0.66 + TIME * 0.72;
	float second = p.x * 0.13 - p.y * 1.05 - TIME * 0.81;
	float ripple = sin(phase) * sin(second + sin(phase * 0.37));
	float detail = (1.0 - smoothstep(0.35, 1.85, fwidth(phase) + fwidth(second)))
		* (1.0 - smoothstep(80.0, 390.0, distance_to_bank)) * ripple;
	vec3 tint = mix(deep_color.rgb, horizon_color.rgb, 0.63 * horizon);
	ALBEDO = tint * (0.95 + detail * 0.021);
	EMISSION = tint * (0.26 + 0.35 * horizon);
	ROUGHNESS = 0.19 + 0.10 * horizon + detail * 0.04;
	METALLIC = 0.47;
}


shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 phosphor : source_color = vec4(0.19, 1.0, 0.48, 1.0);
varying vec3 local_position;
varying vec3 face;

void vertex() {
	local_position = VERTEX;
	face = NORMAL;
}

float trace_distance(vec2 p, vec2 a, vec2 b) {
	vec2 arm = b - a;
	return length(p - a - arm * clamp(dot(p - a, arm) / dot(arm, arm), 0.0, 1.0));
}

void fragment() {
	vec2 p = local_position.xy;
	vec2 led_grid = (p + 0.5) * 21.0;
	vec2 diode = (floor(led_grid) + 0.5) / 21.0 - 0.5;
	float far_view = smoothstep(0.24, 0.92, max(fwidth(led_grid.x), fwidth(led_grid.y)));
	vec2 sample_at = mix(diode, p, far_view);
	float stem = trace_distance(sample_at, vec2(0.0, 0.32), vec2(0.0, -0.23));
	float fork = trace_distance(vec2(abs(sample_at.x), sample_at.y), vec2(0.0, -0.26), vec2(0.28, 0.02));
	float distance_to_arrow = min(stem, fork);
	float aa = clamp(max(fwidth(p.x), fwidth(p.y)), 0.005, 0.10);
	float arrow = 1.0 - smoothstep(0.069 - aa, 0.069 + aa, distance_to_arrow);
	float dots = 1.0 - smoothstep(0.25, 0.41, length(fract(led_grid) - 0.5));
	float light = arrow * mix(dots, 0.56, far_view) * step(0.8, -face.z);
	ALBEDO = mix(vec3(0.013, 0.023, 0.024), phosphor.rgb * 0.23, light);
	ROUGHNESS = 0.27;
	METALLIC = 0.12;
	EMISSION = phosphor.rgb * light * 5.0;
}

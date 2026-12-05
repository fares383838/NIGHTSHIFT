shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;

uniform vec3 rain_tint : source_color = vec3(0.69, 0.77, 0.83);
uniform float strength = 0.0;
uniform vec3 analytic_offset = vec3(0.0);
uniform vec3 half_box = vec3(9.2, 5.2, 13.4);
uniform vec3 flow = vec3(0.0, -13.6, 0.0);
uniform bool analytic_fallback = false;
varying float streak_opacity;

void vertex() {
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	if (analytic_fallback) {
		// GL and Mobile: same local volume, fixed GPU-instanced seeds, only a
		// shader uniform moves all streaks. No CPU particle-update loop.
		vec3 seed = (INSTANCE_CUSTOM.xyz * 2.0 - 1.0) * half_box;
		vec3 shift = mod(seed + analytic_offset + half_box, 2.0 * half_box) - half_box;
		center += (VIEW_MATRIX * vec4(shift, 0.0)).xyz;
	}
	vec2 flow_eye = (VIEW_MATRIX * vec4(flow, 0.0)).xy;
	flow_eye = normalize(flow_eye + vec2(0.0001, -0.07));
	vec2 width_eye = vec2(-flow_eye.y, flow_eye.x);
	float seed_size = mix(0.60, 1.56, INSTANCE_CUSTOM.w);
	float falling_speed = length(flow);
	float depth = -center.z;
	float streak_length = mix(0.32, 0.91, smoothstep(11.0, 49.0, falling_speed)) * seed_size;
	float streak_width = mix(0.011, 0.020, smoothstep(3.0, 15.0, depth)) * sqrt(seed_size);
	vec2 stroke = width_eye * (VERTEX.x * streak_width) + flow_eye * (VERTEX.y * streak_length);
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(stroke, 0.0), 1.0);
	float fade_near = smoothstep(1.5, 3.2, depth);
	float fade_far = 1.0 - smoothstep(16.0, 29.0, depth);
	streak_opacity = strength * fade_near * fade_far * mix(0.24, 0.62, INSTANCE_CUSTOM.w);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.05, 0.49, abs(UV.x - 0.5));
	float taper = smoothstep(0.0, 0.23, UV.y) * (1.0 - smoothstep(0.58, 1.0, UV.y));
	ALBEDO = rain_tint;
	ALPHA = streak_opacity * edge * taper;
}

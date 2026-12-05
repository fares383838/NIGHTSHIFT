shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;

uniform float time_s = 0.0;
uniform float strength = 0.0;
uniform float speed_unit = 0.0;
uniform float wheel_side = 1.0;
uniform float lateral_air = 0.0;
uniform vec3 mist_tint : source_color = vec3(0.72, 0.78, 0.80);
varying float opacity;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float age = fract(time_s * mix(0.57, 0.99, seed.y) + seed.x);
	float plume = age * (0.50 + 0.50 * age);
	float rise = sin(age * 2.5);
	float drift = (seed.z * 2.0 - 1.0) * 0.37 + wheel_side * 0.21 + lateral_air * 0.35;
	vec3 away = vec3(drift * plume, rise * (0.13 + 0.30 * seed.y),
		-plume * mix(0.65, 3.1, speed_unit) * mix(0.65, 1.37, seed.z));
	vec3 center = (MODELVIEW_MATRIX * vec4(away, 1.0)).xyz;
	float spread = mix(0.17, 0.92, seed.w) * (0.31 + age * 0.83);
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.x * spread * 1.62, VERTEX.y * spread * 0.66, 0.0), 1.0);
	float visibility = smoothstep(1.03, 1.88, -center.z) * (1.0 - smoothstep(51.0, 63.0, -center.z));
	float life = smoothstep(0.015, 0.20, age) * (1.0 - smoothstep(0.41, 1.0, age));
	opacity = strength * visibility * life * mix(0.10, 0.27, seed.w);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float y = abs(uv.y);
	float d = sqrt(uv.x * uv.x + uv.y * uv.y);
	float skirt = 1.0 - smoothstep(0.11, 0.93, d);
	float core = skirt * skirt * (1.0 - 0.30 * y);
	ALBEDO = mist_tint;
	ALPHA = core * opacity;
}

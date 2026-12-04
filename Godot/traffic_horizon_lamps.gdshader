shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float tail_power : hint_range(0.0, 3.5) = 0.0;
uniform float front_power : hint_range(0.0, 6.5) = 0.0;
uniform float reach = 550.0;

varying flat float is_rear;
varying float visible_end;
varying float flight_distance;

void vertex() {
	is_rear = COLOR.r;
	vec3 viewer_delta = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float axle_sign = mix(1.0, -1.0, is_rear);
	visible_end = smoothstep(0.08, 0.40, dot(normalize(viewer_delta), normalize(MODEL_MATRIX[2].xyz)) * axle_sign);
	flight_distance = length(viewer_delta);
	// Keep a small distant lens measurable at 1x render scale instead of
	// letting it flicker between subpixels. Saturation is limited in fragment.
	float metres_per_pixel = 2.0 * flight_distance
		/ max(VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]), 1.0);
	vec2 base_size = vec2(0.30, 0.18);
	vec2 resolved = clamp(max(base_size, vec2(2.8, 2.4) * metres_per_pixel),
		base_size, vec2(2.85, 2.15));
	VERTEX.xy += (UV - vec2(0.5)) * (resolved - base_size);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float radial = 1.0 - smoothstep(0.06, 1.0, dot(p, p));
	float distance_fade = smoothstep(172.0, 255.0, flight_distance)
		* (1.0 - smoothstep(reach * 0.87, reach, flight_distance));
	float power = mix(front_power, tail_power, is_rear);
	ALBEDO = mix(vec3(1.0, 0.88, 0.67), vec3(1.0, 0.055, 0.026), is_rear);
	ALPHA = radial * radial * visible_end * distance_fade * min(power * 0.32, 0.85);
}

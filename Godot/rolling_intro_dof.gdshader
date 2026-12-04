shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

uniform sampler2D frame_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 live_camera_world = vec3(0.0);
uniform float focus_end = 5.0;
uniform float strength : hint_range(0.0,1.0) = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float camera_depth(vec2 uv, mat4 inv_proj) {
	float raw_depth = texture(depth_texture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 h = inv_proj * vec4(ndc, 1.0);
	return max(-h.z / max(h.w, 0.000001), 0.0);
}

void fragment() {
	// Limit the effect to the live race camera, never reflection probes or mirrors.
	if (strength < 0.005 || distance(CAMERA_POSITION_WORLD, live_camera_world) > 0.1) {
		discard;
	}
	vec2 uv = SCREEN_UV;
	float z = camera_depth(uv, INV_PROJECTION_MATRIX);
	float coc = smoothstep(focus_end, focus_end + 9.0, z) * strength;
	if (coc < 0.015) {
		discard;
	}
	// A small, depth-aware blur: don't bleed the car's silhouette into the sky.
	vec2 pixel = 1.0 / VIEWPORT_SIZE;
	vec2 spread = pixel * (4.8 * coc * clamp(VIEWPORT_SIZE.y / 720.0, 0.55, 1.7));
	vec3 sum = texture(frame_texture, uv).rgb * 2.0;
	float weight = 2.0;
	for (int i = 0; i < 6; i++) {
		float angle = (float(i) + 0.17) * 1.04719755;
		vec2 q = clamp(uv + vec2(cos(angle), sin(angle)) * spread * (i % 2 == 0 ? 1.0 : 0.66), pixel * 0.5, 1.0 - pixel * 0.5);
		float sample_z = camera_depth(q, INV_PROJECTION_MATRIX);
		float w = smoothstep(focus_end - 0.45, focus_end + 1.15, sample_z);
		sum += texture(frame_texture, q).rgb * w;
		weight += w;
	}
	ALBEDO = sum / weight;
	ALPHA = 1.0;
}

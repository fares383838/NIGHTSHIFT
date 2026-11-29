shader_type spatial;
render_mode cull_disabled;

uniform sampler2D lamp_albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lamp_normal : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D lamp_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 car_x;
uniform vec4 car_y;
uniform vec4 red_led : source_color = vec4(1.0, 0.11, 0.055, 1.0);
uniform vec4 amber_led : source_color = vec4(1.0, 0.50, 0.036, 1.0);
uniform float brake_level = 0.0;
uniform vec2 indicator_phase = vec2(0.0);
varying vec2 lens_position;

void vertex() {
	vec4 local_vertex = vec4(VERTEX, 1.0);
	lens_position = vec2(dot(car_x, local_vertex), dot(car_y, local_vertex));
}

vec2 lens_uv(float x, float y) {
	// Profile sampled from the model in car space. The atlas reads outer edge to hatch.
	float top = mix(0.797, 0.946, clamp((0.790 - x) / 0.075, 0.0, 1.0));
	top = mix(top, 0.946 - (0.59 - x) * 0.12, step(x, 0.59));
	top -= 0.043 * (1.0 - smoothstep(0.344, 0.40, x));
	float bottom = 0.777 + (0.79 - x) * 0.04;
	bottom += max(0.0, 0.56 - x) * 0.285;
	return vec2(clamp((0.790 - x) / 0.445, 0.0, 1.0),
		clamp((top - y) / max(top - bottom, 0.018), 0.0, 1.0));
}

void fragment() {
	vec2 uv = lens_uv(abs(lens_position.x), lens_position.y);
	vec4 mask = texture(lamp_mask, uv);
	ALBEDO = texture(lamp_albedo, uv).rgb;
	ROUGHNESS = 0.30;
	SPECULAR = 0.52;

	// Texture projection has its own tangent frame, independent of the imported UVs.
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 detail = texture(lamp_normal, uv).rg * 2.0 - 1.0;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	float determinant = dx.x * dy.y - dx.y * dy.x;
	if (abs(determinant) > 0.0000001) {
		vec3 tangent = normalize(px * dy.y - py * dx.y) * sign(determinant);
		vec3 bitangent = normalize(py * dx.x - px * dy.x) * sign(determinant);
		NORMAL = normalize(NORMAL + (detail.x * tangent + detail.y * bitangent) * 0.36);
	}
	// On the Golf rig, +X is the driver's left side (+Z forward).
	float phase = mix(indicator_phase.x, indicator_phase.y, step(0.0, -lens_position.x));
	float sequential = mask.b * step(0.001, phase) * step(mask.a, phase);
	float optical_area = step(0.72, lens_position.y);
	float edge = smoothstep(0.065, 0.10, uv.x);
	ALBEDO = mix(vec3(0.081, 0.003, 0.009), ALBEDO, optical_area);
	CLEARCOAT = 0.42 * optical_area;
	CLEARCOAT_ROUGHNESS = 0.15;
	EMISSION = optical_area * edge * (red_led.rgb * (mask.r * 3.45 + mask.g * brake_level * 5.15)
		+ amber_led.rgb * (3.8 * sequential));
}

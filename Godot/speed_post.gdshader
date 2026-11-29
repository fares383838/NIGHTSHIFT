shader_type canvas_item;
render_mode unshaded;

uniform sampler2D frame_copy : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 0.0;
uniform bool cockpit = false;
uniform bool mobile = false;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from_horizon = uv - vec2(0.5, cockpit ? 0.45 : 0.41);
	float edge = smoothstep(cockpit ? 0.28 : 0.19, 0.49, abs(from_horizon.x));
	if (cockpit) {
		// Let the driver read the instruments and see the position of their hands.
		edge *= 1.0 - smoothstep(0.53, 0.70, uv.y);
	}
	vec3 color = texture(frame_copy, uv).rgb;
	if (edge > 0.002) {
		vec2 direction = from_horizon * edge * amount * (mobile ? 0.057 : 0.086);
		vec3 a = texture(frame_copy, uv - direction * 0.37).rgb;
		vec3 b = texture(frame_copy, uv - direction * 0.82).rgb;
		float mix_strength = edge * smoothstep(0.0, 0.80, amount);
		vec3 blur = color * 0.41 + a * 0.36 + b * 0.23;
		if (!mobile) {
			blur = blur * 0.77 + 0.14 * texture(frame_copy, uv - direction * 0.59).rgb
				+ 0.09 * texture(frame_copy, uv - direction * 0.95).rgb;
		}
		color = mix(color, blur, mix_strength);
	}
	COLOR = vec4(color, 1.0);
}

shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

varying vec4 tint;
varying float phase;

void vertex() {
	tint = COLOR;
	phase = fract(float(INSTANCE_ID) * 0.61803399);
}

void fragment() {
	vec2 window = (UV - 0.5) * vec2(1.96, 2.05);
	float falloff = 1.0 - smoothstep(0.03, 0.98, length(window));
	float twinkle = 0.92 + sin(TIME * (1.3 + phase * 1.7) + phase * 27.0) * 0.08;
	ALBEDO = pow(tint.rgb, vec3(1.29)) * (0.33 + tint.a * 1.61) * twinkle;
	ALPHA = falloff * decorative_lighting();
}

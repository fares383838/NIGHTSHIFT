shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
render_mode cull_disabled;
uniform sampler2D sheet_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool roof_mode = false;
uniform float quay_height = 0.0;
uniform vec4 base : source_color = vec4(0.65, 0.70, 0.72, 1.0);
uniform sampler2D weathering : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_point;
varying vec3 world_normal;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 side = normalize(vec2(-world_normal.z, world_normal.x) + vec2(0.0001));
	vec2 panel = roof_mode ? world_point.xz : vec2(dot(world_point.xz, side), world_point.y - quay_height);
	float weather = texture(weathering, panel * vec2(0.045, 0.019)).r;
	float fine = texture(weathering, panel * 0.38).r;
	// Fade subpixel sheet ribs instead of shimmering on distant warehouses.
	float rib_fade = 1.0 - smoothstep(0.12, 0.40, fwidth(panel.x));
	float ribs = cos(panel.x * 13.08997) * 0.045 * rib_fade;
	float seam_width = max(fwidth(panel.x) * 1.25, 0.035);
	float joint = 1.0 - smoothstep(0.025, seam_width + 0.03, abs(mod(panel.x + 4.0, 8.0) - 4.0));
	vec3 paint = base.rgb * COLOR.rgb * (0.87 + weather * 0.24 + fine * 0.09 + ribs - joint * 0.09);
	float glazing = 0.0;
	if (!roof_mode) {
		float bay = abs(mod(panel.x + 8.0, 16.0) - 8.0);
		float door = (1.0 - smoothstep(2.4, 2.55, bay)) * step(0.35, panel.y) * (1.0 - smoothstep(4.6, 4.8, panel.y));
		float window_row = mod(panel.y - 5.6, 4.4);
		float pane = step(0.15, fract(panel.x / 3.2)) * (1.0 - step(0.86, fract(panel.x / 3.2)));
		glazing = step(5.6, panel.y) * (1.0 - smoothstep(1.0, 1.12, window_row)) * pane;
		paint *= 1.0 - door * 0.25;
		paint = mix(paint, vec3(0.07, 0.13, 0.18), glazing * 0.82);
	}
	ALBEDO = paint;
	vec2 n = texture(sheet_normal, panel * 0.67).rg * 2.0 - 1.0;
	float bead = sin(panel.x * 13.08997) * 0.17 * rib_fade;
	vec3 along = roof_mode ? vec3(1.0, 0.0, 0.0) : vec3(side.x, 0.0, side.y);
	vec3 up = roof_mode ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * ((bead + n.x * 0.08) * along + n.y * 0.07 * up) * (1.0 - glazing));
	float damp = smoothstep(0.08, 0.27, weather + fine * 0.22);
	ROUGHNESS = mix((roof_mode ? 0.72 : 0.81) - damp * 0.25, 0.24, glazing);
	vec2 room = floor(panel / vec2(3.2, 4.4));
	float lit = step(0.52, fract(sin(dot(room, vec2(127.1, 41.3))) * 4358.54));
	EMISSION = vec3(0.71, 0.51, 0.29) * glazing * lit * 0.55 * decorative_lighting();
	METALLIC = roof_mode ? 0.22 : 0.12;
	SPECULAR = 0.40;
}

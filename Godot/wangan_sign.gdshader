shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
render_mode cull_disabled;

uniform sampler2D sign_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 pigment = texture(sign_atlas, UV).rgb;
	// Vertex color distinguishes illuminated overhead plates from reflective roadside posts.
	float powered = COLOR.r;
	float ink = smoothstep(0.19, 0.63, min(pigment.r, min(pigment.g, pigment.b)));
	float facing = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 4.0);
	vec2 grain_grid = UV * 1350.0;
	float grain_fade = 1.0 - smoothstep(0.42, 1.4, max(fwidth(grain_grid.x), fwidth(grain_grid.y)));
	float surface_grain = sin(grain_grid.x + grain_grid.y) * 0.012 * grain_fade;
	vec3 tinted = mix(pigment, pigment * vec3(0.59, 0.89, 0.94), powered * 0.40);
	ALBEDO = tinted * (0.88 + surface_grain);
	ROUGHNESS = mix(0.65, 0.31, ink);
	SPECULAR = mix(0.38, 0.57, ink);
	// Keep the full reflective painted plate in daytime, not its backlight.
	EMISSION = tinted * (0.12 + 0.27 * facing + powered * 0.42) * decorative_lighting();
	EMISSION += tinted * ink * mix(0.52 * facing, 2.65 + 0.34 * facing, powered) * decorative_lighting();
}

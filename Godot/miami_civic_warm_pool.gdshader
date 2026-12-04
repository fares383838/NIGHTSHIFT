shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://nightshift_scene_lighting.gdshaderinc"

void fragment() {
	float power = smoothstep(.16, .95, decorative_lighting());
	vec2 p = UV * 2.0 - 1.0;
	float shell = (1.0 - smoothstep(.01,.99,dot(p,p)));
	if (power < .012 || shell < .02) { discard; }
	ALBEDO = OUTPUT_IS_SRGB ? vec3(.57,.33,.13) : vec3(.33,.145,.041);
	ALPHA = shell * shell * power * .57;
}

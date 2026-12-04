shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float strength = 0.65;
varying float distance_fade;
varying flat float safety_floor;
void vertex() {
	safety_floor = UV2.y;
	vec4 center = MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	distance_fade = 1.0-smoothstep(650.0,1450.0,-center.z);
	center.xy += (UV*2.0-1.0)*UV2.x;
	POSITION = PROJECTION_MATRIX * center;
}
void fragment() {
	vec2 d = UV*2.0-1.0;
	float r = max(1.0-dot(d,d),0.0);
	ALBEDO = COLOR.rgb;
	ALPHA = r*r*r*distance_fade*strength*max(safety_floor, decorative_lighting());
}

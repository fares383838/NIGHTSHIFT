shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://nightshift_scene_lighting.gdshaderinc"

// The shared art is a tiny coverage mask. UV regions never share borders;
// keeping cutout in the opaque pass is cheaper than planar transparency.
uniform sampler2D marking_masks : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform vec3 nightshift_wangan_weather;

void fragment() {
	float coverage = texture(marking_masks,UV).r;
	if (coverage < 0.32) {
		discard;
	}
	vec3 pigment = OUTPUT_IS_SRGB ? pow(max(COLOR.rgb,vec3(.0001)),vec3(.4545)) : COLOR.rgb;
	float ink = smoothstep(.32,.68,coverage);
	ALBEDO = pigment*(.84+.16*ink);
	float powered = clamp(COLOR.a,0.0,1.0);
	ROUGHNESS = mix(.75,.44,powered)-clamp(nightshift_wangan_weather.y,0.0,1.0)*.09;
	SPECULAR = mix(.23,.41,powered);
	EMISSION = pigment*ink*(.015+.11*powered+.25*powered*decorative_lighting());
}

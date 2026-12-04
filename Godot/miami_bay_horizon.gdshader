shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://miami_horizon_filter.gdshaderinc"

// One opaque surface for concrete, rails, and the inset optical faces.
// Instance RGB is linear; alpha is the lamp strength, never transparency.
void fragment() {
	vec3 encoded = OUTPUT_IS_SRGB ? pow(max(COLOR.rgb,vec3(0.0)),vec3(.45455)) : COLOR.rgb;
	float strength = COLOR.a;
	float far_mix = 0.0;
	if (nightshift_miami_visual_range>0.0) {
		float depth = max(-VERTEX.z,length(VERTEX)*.80)/nightshift_miami_visual_range;
		far_mix = smoothstep(.784,.984,depth);
		if (far_mix>0.0 && ns_bay_dither(FRAGCOORD.xy)<far_mix) { discard; }
	}
	float night = smoothstep(.15,.92,decorative_lighting());
	float lens = step(.02,strength);
	ALBEDO = encoded*mix(1.0,.38,lens);
	ROUGHNESS = mix(.91,.42,lens);
	SPECULAR = mix(.19,.27,lens);
	EMISSION = encoded*(.035*(1.0-lens) + lens*night*strength*(OUTPUT_IS_SRGB ? 1.57 : 1.74)*(1.0-.43*far_mix));
}

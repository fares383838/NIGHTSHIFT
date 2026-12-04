shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
uniform float metalness = 0.0;
uniform float rough = 0.68;
uniform float emission = 0.0;
void fragment() {
	ALBEDO = COLOR.rgb;
	METALLIC = metalness;
	ROUGHNESS = rough;
	SPECULAR = .27;
	// Low masonry/metal fill is not a powered fixture. The shared light.tres is.
	EMISSION = COLOR.rgb * emission * mix(1.0, decorative_lighting(), step(0.10, emission));
}

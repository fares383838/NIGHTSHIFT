shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
varying vec3 tube_tint;
void vertex(){tube_tint=COLOR.rgb;}
void fragment(){
	float on=decorative_lighting();
	ALBEDO=tube_tint * mix(.46,.22,on);
	ROUGHNESS=.42;
	SPECULAR=.24;
	EMISSION=tube_tint*on*2.45;
}

shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
render_mode diffuse_lambert, specular_disabled;
varying vec3 pos;
varying vec3 face;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	face=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	vec3 n=normalize(face);
	vec2 grid=vec2((abs(n.x)>abs(n.z)?pos.z:pos.x)/3.4,pos.y/3.2);
	vec2 room=floor(grid);
	float seed=fract(dot(fract(room*vec2(0.1031,0.0973)),vec2(17.13,43.19)));
	vec2 edge=abs(fract(grid)-0.5);
	vec2 aa=clamp(fwidth(grid),vec2(0.014),vec2(0.28));
	vec2 window=1.0-smoothstep(vec2(0.31,0.22)-aa,vec2(0.31,0.22)+aa,edge);
	float field=window.x*window.y*(1.0-abs(n.y))*step(0.64,seed);
	vec3 tint=mix(vec3(0.63,0.75,0.91),vec3(1.0,0.63,0.32),step(0.76,seed));
	ALBEDO=vec3(0.058,0.072,0.095);
	ROUGHNESS=0.53;
	EMISSION=tint*field*(0.34+0.96*seed)*decorative_lighting();
}

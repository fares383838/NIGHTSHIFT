shader_type spatial;
varying vec2 sea;
void vertex(){sea=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	float wave=sin(sea.y*.72+sea.x*.13+TIME*1.15)+.55*sin(sea.y*1.71-sea.x*.21+TIME*1.47);
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(.035*wave,0.,.065*wave,0.)).xyz);
	ALBEDO=mix(vec3(.045,.155,.22),vec3(.30,.17,.30),.5+.24*wave);
	METALLIC=.38; ROUGHNESS=.19; SPECULAR=.9;
}

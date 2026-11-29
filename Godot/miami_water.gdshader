shader_type spatial;
render_mode specular_disabled;
varying vec2 sea;
void vertex(){sea=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	vec2 chop=vec2(dot(sea,vec2(.38,.61)),dot(sea,vec2(-.61,1.43)));
	vec2 fade=1.-smoothstep(vec2(.38),vec2(2.5),fwidth(chop));
	float swell=sin(dot(sea,vec2(.21,-.13))+TIME*.54);
	float wave=dot(sin(chop+vec2(swell+TIME,2.2*swell+TIME*1.32)),fade*vec2(.75,.37))+.27*swell;
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(.035*wave,0.,.065*wave,0.)).xyz);
	ALBEDO=mix(vec3(.045,.155,.22),vec3(.21,.15,.26),.5+.24*wave);
	vec3 look=normalize(CAMERA_POSITION_WORLD-vec3(sea.x,-3.8,sea.y));
	float band=pow(max(dot(normalize(look.xz+vec2(.0001)),normalize(vec2(.42,.902))),0.),28.);
	float glints=smoothstep(.5,1.32,wave)*band;
	EMISSION=vec3(.38,.14,.06)*glints;
	METALLIC=.26; ROUGHNESS=.34; SPECULAR=.34;
}

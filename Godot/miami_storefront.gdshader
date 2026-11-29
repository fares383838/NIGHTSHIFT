shader_type spatial;
varying vec3 local_pos;
varying vec3 eye;
void vertex(){
	local_pos=VERTEX;
	eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz-VERTEX;
}
void fragment(){
	vec2 opening=vec2(fract((local_pos.z+14.4)/2.8),clamp((local_pos.y-.325)/2.45,0.,1.));
	vec2 sight=clamp(eye.zy/max(abs(eye.x),1.),vec2(-1.6),vec2(1.6));
	vec2 back=opening-.26*sight;
	float floor_light=smoothstep(.03,.56,back.y);
	float recess=smoothstep(.0,.17,min(opening.x,1.-opening.x));
	vec3 room=mix(vec3(.10,.064,.05),vec3(.46,.29,.15),floor_light)*(.51+.49*recess);
	float panels=smoothstep(.06,.12,abs(fract(back.x*2.7)-.5));
	room*=.68+.32*panels;
	float cord=(1.-smoothstep(.005,.016,abs(back.x-.52)))*step(.63,back.y);
	float pendant=1.-smoothstep(.06,.094,length((back-vec2(.52,.63))*vec2(.77,1.6)));
	float counter=(1.-smoothstep(.22,.24,back.y))*smoothstep(-.15,.15,back.x);
	room=mix(room,vec3(.08,.092,.082),counter*.75+cord*.2);
	ALBEDO=mix(room,COLOR.rgb,.17);
	EMISSION=.37*room+pendant*vec3(1.08,.57,.21);
	METALLIC=.18; ROUGHNESS=.24; SPECULAR=.48;
}

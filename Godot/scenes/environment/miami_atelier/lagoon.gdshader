shader_type spatial;
void fragment(){
	float wave=sin(UV.y*6.+sin(UV.x*3.)+TIME*.65)*.5+sin(UV.y*11.-TIME+UV.x)*.5;
	ALBEDO=vec3(.008,.37,.45);
	EMISSION=vec3(.01,.7,.95)*(.95+.22*wave);
	ROUGHNESS=.16;
	SPECULAR=.53;
	NORMAL=normalize(NORMAL+vec3(wave*.069,0.,0.));
}

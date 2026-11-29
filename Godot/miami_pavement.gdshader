shader_type spatial;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
float stripe(float x,float center,float width){
	float aa=max(fwidth(x),.005);
	return 1.-smoothstep(width-aa,width+aa,abs(x-center));
}
void fragment(){
	float x=UV.x;
	float a=texture(grain,UV*.32).r;
	float d=mod(UV.y,13.);
	float dash=smoothstep(.05,.15,d)*(1.-smoothstep(3.1,3.22,d));
	float lane=0.;
	for(int i=0;i<2;i++){
		float c=float(i)*13.4;
		lane+=dash*(stripe(x,c-1.85,.065)+stripe(x,c+1.85,.065));
	}
	float white=max(lane,max(stripe(x,-5.65,.085),stripe(x,19.05,.085)));
	float yellow=max(stripe(x,5.65,.09),stripe(x,7.75,.09));
	ALBEDO=mix(mix(vec3(.049,.050,.063)*(0.72+a),vec3(.76,.73,.69),clamp(white,0.,1.)),vec3(.92,.54,.08),yellow);
	float patch=smoothstep(.31,.65,texture(grain,UV*vec2(.055,.022)).r);
	float paint=max(white,yellow);
	ROUGHNESS=mix(.61+a*.18,.33+.13*a,patch)*mix(1.,.90,paint);
	SPECULAR=.32;
	ALBEDO*=1.-.18*patch;
	vec2 slope=vec2(dFdx(a),dFdy(a));
	NORMAL=normalize(NORMAL+vec3(clamp(slope,vec2(-.16),vec2(.16))*.30,0.));
}

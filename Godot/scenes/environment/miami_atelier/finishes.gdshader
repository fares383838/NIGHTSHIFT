shader_type spatial;
uniform int finish = 0;
varying vec3 p;
varying vec3 base;
void vertex(){p=VERTEX;base=COLOR.rgb;}
float grain(vec2 a){
	vec3 q=fract(a.xyx*vec3(.113,.097,.109));
	q+=dot(q,q.yzx+23.93);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec2 uv=vec2(p.x+p.z,p.y+.36*p.z);
	float n=grain(floor(uv*96.));
	float fade=1.-smoothstep(.005,.055,length(fwidth(uv)));
	float pore=(n-.5)*fade;
	ALBEDO=base*(.98+.15*pore);
	ROUGHNESS=.72+pore*.11;
	SPECULAR=.26;
	if(finish==1){
		METALLIC=.72;
		ROUGHNESS=.31+.16*pore;
		ALBEDO*=.91+.09*grain(floor(vec2(uv.x*2.,uv.y*310.)))*fade;
	}else if(finish==2){
		float board=floor(uv.x*4.);
		float ripple=sin(uv.x*215.+sin(uv.y*2.+board)*3.+sin(uv.x*36.));
		ALBEDO*=.86+.25*grain(vec2(board,1.))+.16*ripple*fade;
		ROUGHNESS=.42+pore*.17;
	}
}

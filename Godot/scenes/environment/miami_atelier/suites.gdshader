shader_type spatial;
uniform float night : hint_range(0.,1.) = 0.4;
varying vec3 tint;
varying vec3 pos;
void vertex(){
	tint=COLOR.rgb;
	pos=VERTEX;
}
float random_id(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float rect(vec2 p,vec2 c, vec2 r, float aa){
	vec2 e=abs(p-c)-r;
	return 1.-smoothstep(-aa,aa,max(e.x,e.y));
}
void fragment(){
	vec3 dir=mat3(INV_VIEW_MATRIX)*(-VIEW);
	vec3 normal=mat3(INV_VIEW_MATRIX)*NORMAL;
	vec3 right=normalize(cross(vec3(0.,1.,0.),normal)+vec3(.00001));
	float lobby=1.-step(5.78,pos.y);
	vec2 grid=vec2(UV.x/4.6,(pos.y-6.35)/3.6);
	if(lobby>.5){grid=vec2(UV.x/5.5,(pos.y-.54)/5.25);}
	vec2 cell=floor(grid);
	vec2 window=fract(grid);
	float aa=clamp(max(fwidth(grid.x),fwidth(grid.y))*.65,.001,.12);
	float id=random_id(cell+floor(MODEL_MATRIX[3].xz));
	float intensity=random_id(cell*2.7+17.9);
	float occupied=smoothstep(.43,.58,id);
	vec3 lamp=mix(vec3(1.,.51,.21),vec3(1.,.85,.61),intensity);
	if(intensity>.88){lamp=vec3(.62,.85,1.);}
	vec3 ray=vec3(dot(dir,right),dir.y,max(.005,-dot(dir,normal)))*vec3(.98,1.24,1.);
	vec3 start=vec3(window,.0001);
	vec3 t=(step(vec3(0.),ray)-start)/(ray+vec3(.00001));
	vec3 hit=start+ray*min(t.x,min(t.y,t.z));
	float ceiling=step(.999,hit.y);
	float floor_mask=1.-step(.001,hit.y);
	float back=step(.999,hit.z);
	vec2 wall=vec2(mix(hit.z,hit.x,back),hit.y);
	float picture=rect(wall,vec2(.51,.57),vec2(.225,.179),aa);
	float slats=step(.62,fract(wall.x*12.));
	float strip=rect(hit.xz,vec2(.5,.53),vec2(.34,.048),aa)*ceiling;
	float cove=smoothstep(.88,.97,hit.y)*(1.-ceiling);
	float ao=.46+.54*smoothstep(.0,.27,min(hit.x,1.-hit.x)+.16*hit.y);
	float light=.53+.27*hit.y+.2*sin(wall.x*9.+id*13.);
	light*=1.-picture*.53-slats*.14*step(.75,wall.x);
	light=mix(light,.31+.19*hit.z,floor_mask);
	light=mix(light,.72,ceiling);
	vec2 mid=window+ray.xy*.54/ray.z;
	float sofa=rect(mid,vec2(.46,.20),vec2(.326,.12),aa)+rect(mid,vec2(.87,.285),vec2(.03,.24),aa);
	float shade=rect(mid,vec2(.87,.56),vec2(.076,.056),aa);
	float blinds=smoothstep(.86-.39*intensity,.89-.39*intensity,window.y)*step(.69,id);
	float open=(1.-blinds*.69)*(1.-min(sofa,1.)*.74);
	float reveal=rect(window,vec2(.5,.52),vec2(.486,.443),aa);
	float mullion=1.-smoothstep(.005,.012+aa,abs(window.x-.5));
	float pane=reveal*(1.-mullion);
	float energy=mix(occupied*(.21+.55*intensity),.83,lobby)*(.49+night*1.03);
	vec2 foreground=window+ray.xy*.24/ray.z;
	float frame=rect(foreground,vec2(.55,.35),vec2(.28,.019),aa);
	float stem=rect(foreground,vec2(.53,.17),vec2(.026,.17),aa);
	float screen=rect(mid,vec2(.38,.47),vec2(.124,.077),aa);
	float pendant=rect(foreground,vec2(.5,.82),vec2(.096,.028),aa);
	float furniture=max(frame,stem)*.72+screen*.47;
	vec3 room=lamp*energy*(ao*light*open*(1.-furniture)+strip*1.5+cove*.55+shade*.9+pendant*.85);
	float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	ALBEDO=mix(vec3(.067,.080,.094),tint*(.54+.34*id),pane);
	EMISSION=room*pane*(1.-fresnel*.75)+tint*.043;
	METALLIC=mix(.43,.54,pane);
	ROUGHNESS=mix(.38,.145+.065*intensity,pane);
	SPECULAR=.46;
	CLEARCOAT=.44;
	CLEARCOAT_ROUGHNESS=.14;
}

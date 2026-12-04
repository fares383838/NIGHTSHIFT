shader_type spatial;
render_mode unshaded, fog_disabled;

varying vec3 box_local;
varying vec3 box_normal;
varying vec3 metre_size;
varying vec4 style;
varying float city_depth;

float hash_win(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1271,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}

void vertex() {
	box_local=VERTEX;
	box_normal=NORMAL;
	metre_size=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	style=INSTANCE_CUSTOM;
	city_depth=length((MODEL_MATRIX*vec4(0.,0.,0.,1.)).xz);
}

void fragment() {
	vec3 n=abs(box_normal);
	float side=step(n.z,n.x);
	float walls=1.0-step(.7,n.y);
	float span=mix(metre_size.x,metre_size.z,side);
	float along=mix(box_local.x,box_local.z,side)+.5;
	vec2 metres=vec2(along*span,(box_local.y+.5)*metre_size.y);
	float style_index=floor(style.y*4.01);
	float bay=1.46+style.z*.86;
	float storey=2.30+style.z*.57;
	vec2 grid=(metres+vec2(.33,.31))/vec2(bay,storey);
	vec2 id=floor(grid);
	vec2 f=abs(fract(grid)-.5);
	vec2 aa=clamp(fwidth(grid)*.63,vec2(.004),vec2(.44));
	float thin=smoothstep(.68,.92,style.z);
	float glass_x=.36-thin*.055;
	float aperture=(1.-smoothstep(glass_x-aa.x,glass_x+aa.x,f.x))*(1.-smoothstep(.26-aa.y,.26+aa.y,f.y));
	float seed=hash_win(id+vec2(style.x*97.,style.x*211.));
	float left_control=mix(.53,1.0,smoothstep(.27,.58,SCREEN_UV.x));
	float window_state=step(mix(.71,.61,style.w),seed);
	float window_dist=1.-smoothstep(.16,.78,max(aa.x,aa.y));
	float edge=max(smoothstep(.93,.99,along),1.-smoothstep(.01,.07,along));
	float roof=smoothstep(.967,.986,box_local.y+.5)*(1.-smoothstep(.988,.999,box_local.y+.5));
	vec3 body=vec3(.014,.019,.036);
	vec3 trim=vec3(.032,.21,.38);
	if (style_index==1.) { body=vec3(.021,.017,.041); trim=vec3(.30,.051,.23); }
	if (style_index==2.) { body=vec3(.023,.024,.045); trim=vec3(.089,.078,.29); }
	if (style_index>=3.) { body=vec3(.037,.029,.047); trim=vec3(.25,.113,.055); }
	vec3 tint=mix(vec3(.20,.31,.52),vec3(.67,.40,.19),smoothstep(.4,.91,seed));
	tint=mix(tint,trim*1.53,.39);
	float board=exp(-pow((metres.y-metre_size.y*.83)/max(1.0,metre_size.y*.58),2.0));
	float side_light=(.82+.14*abs(box_normal.z)+.16*max(0.0,box_normal.x))*board;
	float mullions=1.-smoothstep(.009,.058,abs(fract(grid.x)-.5));
	vec3 color=body*(.63+side_light)+walls*(.011*mullions+f.y*.016)*body*9.;
	color+=tint*aperture*walls*(.04+window_state*.77)*(0.58+seed*.42)*window_dist*left_control;
	// One lit corner office in a few towers, rather than a fully glowing grid.
	float lantern=step(.968,seed)*window_dist*aperture*walls;
	vec3 office=mix(vec3(.096,.49,.79),vec3(.93,.51,.19),step(.46,style.y));
	color+=office*lantern*.64*left_control;
	color+=trim*(edge*.11+roof*.42)*walls*style.w*left_control;
	float air=smoothstep(29.,112.,city_depth);
	ALBEDO=mix(color,vec3(.028,.036,.076),air*.59);
}

shader_type spatial;
varying vec2 facade;
varying float rooftop;
varying flat float building_seed;
void vertex(){
	vec3 dims=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec3 point=(VERTEX+vec3(.5))*dims;
	facade=vec2(mix(point.z,point.x,abs(NORMAL.z)),point.y);
	rooftop=abs(NORMAL.y);
	building_seed=fract(dot(MODEL_MATRIX[3].xz,vec2(.073,.117)));
}
float rand_room(vec2 p){vec3 h=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)); h+=dot(h,h.yzx+33.33); return fract((h.x+h.y)*h.z);}
void fragment(){
	vec2 floor_uv=facade/vec2(1.65,2.92);
	vec2 id=floor(floor_uv), p=fract(floor_uv);
	float room=rand_room(id+building_seed*63.);
	vec2 edge=min(p,1.-p);
	vec2 aa=clamp(fwidth(floor_uv),vec2(.004),vec2(.15));
	vec2 pane=smoothstep(vec2(.042,.062)-aa,vec2(.042,.062)+aa,edge);
	float glass=pane.x*pane.y*(1.-rooftop);
	float blinds=smoothstep(room*.65,room*.65+.035,p.y);
	float lit=smoothstep(.70,.94,room)*(.42+.58*blinds);
	float sill=1.-smoothstep(.10,.16,p.y);
	vec3 tint=mix(vec3(.042,.115,.17),vec3(.24,.18,.28),room)*COLOR.rgb;
	ALBEDO=mix(vec3(.13,.15,.19),tint*(.8+.32*blinds),glass);
	METALLIC=mix(.16,.25,glass); ROUGHNESS=mix(.60,.37+.10*room,glass);
	SPECULAR=mix(.23,.32,glass);
	EMISSION=glass*(1.-sill)*lit*mix(vec3(.7,.40,.22),vec3(.78,.61,.47),room);
}

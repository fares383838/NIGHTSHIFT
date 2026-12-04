shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, fog_disabled;

uniform vec4 tar : source_color = vec4(.072,.093,.149,1.);
uniform vec4 pink_streak : source_color = vec4(.77,.15,.41,1.);
uniform vec4 blue_streak : source_color = vec4(.052,.40,.73,1.);
varying vec2 tile_position;

void vertex() {
	tile_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

float fleck(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.z)*q.y);
}

void fragment() {
	vec2 xz=tile_position;
	vec2 tile_cell=xz/vec2(2.40,2.30);
	vec2 seam_edge=abs(fract(tile_cell)-.5);
	vec2 px=clamp(fwidth(tile_cell),vec2(.001),vec2(.16));
	float seam=max(smoothstep(.481-px.x,.496+px.x,seam_edge.x),smoothstep(.481-px.y,.496+px.y,seam_edge.y));
	vec2 grain=xz*53.0;
	float footprint=clamp(1.0-max(fwidth(grain.x),fwidth(grain.y))*.62,0.0,1.0);
	float pebble=mix(.5,fleck(floor(grain)),footprint);
	float broad=0.5+0.5*sin(xz.x*.93+xz.y*.41)*cos(xz.y*.82-xz.x*.42);
	vec2 contact_shape=xz/vec2(1.22,2.62);
	float contact=1.-smoothstep(.33,1.08,dot(contact_shape,contact_shape));
	float inner=1.-smoothstep(2.04,2.12,abs(xz.x));
	float mark=inner*smoothstep(2.075,2.095,abs(xz.x));
	mark*=1.-smoothstep(3.0,3.2,abs(xz.y));
	float streak_z=exp(-pow(xz.y/3.5,2.0))*(.77+.23*sin(xz.y*2.4+xz.x*3.0)*sin(xz.y*.52));
	float blue=exp(-pow((xz.x+2.55)/.76,2.0))*streak_z;
	float pink=exp(-pow((xz.x-2.55)/.76,2.0))*streak_z;
	float outer=exp(-pow((abs(xz.y)-7.03)/1.50,2.0))*exp(-pow(xz.x/7.15,2.0));
	vec3 wet=mix(pink_streak.rgb,blue_streak.rgb,smoothstep(-4.0,4.0,xz.x))*outer*.075;
	wet+=(blue_streak.rgb*blue+pink_streak.rgb*pink)*.24;
	wet*=.33+pebble*.45+broad*.25;
	wet+=(xz.x>0.?pink_streak.rgb:blue_streak.rgb)*mark*.64;
	ALBEDO=tar.rgb*(.82+pebble*.32+broad*.19)*(1.-.40*seam-.57*contact)+wet*.58;
	EMISSION=wet*.63+tar.rgb*.060*(1.-contact*.70);
	METALLIC=.19;
	ROUGHNESS=clamp(.65-pebble*.23-broad*.19+seam*.22,.24,.84);
	SPECULAR=.46;
	AO=1.0-.19*contact;
}

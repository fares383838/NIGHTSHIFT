shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
varying vec3 tint;
varying vec3 local_point;
void vertex() {
	tint = COLOR.rgb;
	local_point = VERTEX;
}
float room_hash(vec2 cell) {
	vec3 v = fract(vec3(cell.xyx) * vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment() {
	vec2 grid = UV / vec2(1.72,3.4);
	vec2 cell = floor(grid);
	vec2 p = fract(grid);
	vec2 aa = clamp(fwidth(grid),vec2(.002),vec2(.25));
	vec2 edge = min(p,1.-p);
	vec2 pane = smoothstep(vec2(.025,.034)-aa,vec2(.025,.034)+aa,edge);
	float glass = pane.x*pane.y;
	float vision = smoothstep(.19-aa.y,.23+aa.y,p.y);
	float suite = room_hash(vec2(floor(cell.x/2.5),cell.y));
	float night = decorative_lighting();
	float light = smoothstep(.61,.95,suite) * night;
	float room = room_hash(cell);
	float blind = smoothstep(.67+.30*room-aa.y,.69+.30*room+aa.y,p.y);
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float band = 1.-smoothstep(.0,.48,abs(reflected.y-.065));
	float drift = .5+.5*sin(reflected.x*4.+reflected.z*3.+local_point.y*.012);
	vec3 sky = mix(vec3(.15,.32,.49),mix(vec3(.87,.43,.32),vec3(.69,.46,.61),drift),band);
	vec3 coating = mix(tint,sky,.18+.12*band);
	vec3 lit_room = mix(vec3(.70,.40,.19),vec3(.74,.67,.47),room);
	vec3 interior = mix(coating*(.65+.21*room),lit_room,light*.65);
	interior = mix(interior,coating*.73,blind*.50);
	float lobby = 1.-smoothstep(3.8,5.1,local_point.y);
	interior = mix(interior,vec3(.56,.36,.19),lobby*.47*night);
	// View-dependent room partitions sit behind the front mullions.
	vec3 world_view = mat3(INV_VIEW_MATRIX) * VIEW;
	vec2 inward = vec2(dot(world_view,vec3(.69,0.,.72)), world_view.y);
	vec2 back = p + inward * (.16+.12*room);
	float pier = smoothstep(.028,.07,abs(fract(back.x*.82+room*.37)-.52));
	float wall = mix(.74,1.,pier);
	float ceiling = smoothstep(.79,.86,back.y)*(1.-smoothstep(.88,.96,back.y));
	float desk = (1.-smoothstep(.28,.34,back.y))*smoothstep(.19,.25,back.x)*(1.-smoothstep(.74,.80,back.x));
	interior *= wall*(1.-desk*(.11+.17*lobby));
	interior += ceiling * lit_room * (.10*night+.24*light);
	vec3 face_col = mix(coating*.44, interior, vision);
	ALBEDO = mix(vec3(.17,.18,.19),face_col,glass);
	EMISSION = glass*(coating*.095 + lit_room*light*(.28+.32*lobby)*vision*(1.-.6*blind) + vec3(.21,.105,.043)*lobby*night);
	ROUGHNESS = mix(.56,.28 + .07*blind,glass);
	METALLIC = mix(.27,.34,glass);
	SPECULAR = .29;
}

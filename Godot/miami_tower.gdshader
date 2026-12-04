shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://nightshift_surface_filter.gdshaderinc"
varying vec2 facade;
varying float rooftop;
varying float height_fraction;
varying flat float sunward;
varying flat float building_seed;
void vertex(){
	vec3 dims=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec3 point=(VERTEX+vec3(.5))*dims;
	facade=vec2(mix(point.z,point.x,abs(NORMAL.z)),point.y);
	rooftop=abs(NORMAL.y);
	height_fraction=VERTEX.y+.5;
	sunward=.5+.5*dot(normalize(MODEL_NORMAL_MATRIX*NORMAL),vec3(.8,0.,.6));
	building_seed=fract(dot(MODEL_MATRIX[3].xz,vec2(.073,.117)));
}
float rand_room(vec2 p){vec3 h=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)); h+=dot(h,h.yzx+33.33); return fract((h.x+h.y)*h.z);}
void fragment(){
	vec2 floor_uv=facade/vec2(1.65,2.92);
	vec2 id=floor(floor_uv), p=fract(floor_uv);
	float room=rand_room(id+building_seed*63.);
	vec2 fp=max(fwidth(floor_uv),vec2(.004));
	vec2 pane=vec2(ns_surface_repeat(floor_uv.x,fp.x,1.,.042,.958),
		ns_surface_repeat(floor_uv.y,fp.y,1.,.062,.938));
	float glass=pane.x*pane.y*(1.-rooftop);
	float lease_detail=1.0-smoothstep(.24,1.10,max(fp.x,fp.y));
	float blinds=smoothstep(room*.65,room*.65+.035,p.y);
	float lit=smoothstep(.70,.94,room)*(.42+.58*blinds);
	float sill=1.-smoothstep(.10,.16,p.y);
	float lease_lamp=mix(.146,lit*(1.-sill),lease_detail);
	room=mix(.5,room,lease_detail);
	blinds=mix(.66,blinds,lease_detail);
	// Broad rose/gold sky reflections follow the facade, not random lit-room squares.
	vec3 pastel = mix(max(COLOR.rgb,vec3(.18,.28,.29)),vec3(1.,.87,.76),.18);
	float band = (1.-smoothstep(.12,.77,height_fraction))*(.12+.27*sunward);
	vec3 sky = mix(pastel, vec3(.99,.62,.45), band);
	vec3 pane_color = sky * (.77 + .13*room + .08*blinds);
	vec3 stone = mix(pastel,vec3(.97,.88,.77),.45);
	METALLIC = mix(.02,.13,glass);
	ROUGHNESS = mix(.69,.42+.08*room,glass);
	SPECULAR = mix(.20,.27,glass);
	// Passive glazing fill is distinct from the powered rooms. A blue-gray
	// window field by day still shows its depth, blinds, mullions and sills.
	float night = decorative_lighting();
	vec3 room_lamp = vec3(.44,.24,.10) * lease_lamp;
	ALBEDO = mix(stone, pane_color + room_lamp*.32*night, glass);
	EMISSION = pane_color * glass * .045 + glass * room_lamp * night;
}

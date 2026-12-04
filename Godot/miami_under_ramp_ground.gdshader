shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://miami_urban_ground.gdshaderinc"

uniform bool lawn = false;
varying vec3 park_world;
varying vec2 pour_position;

void vertex() {
	park_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	// Box instances are sized per bay. Derive cells in real local metres, not
	// normalized UVs, so this is not stretched through structural columns.
	vec2 metres=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
	pour_position=(VERTEX.xz+vec2(.5))*metres;
}

void fragment() {
	vec2 at=park_world.xz;
	vec3 face=urban_face(VERTEX,VIEW);
	vec3 face_world=(INV_VIEW_MATRIX*vec4(face,0.0)).xyz;
	float side=1.-smoothstep(.21,.89,abs(face_world.y));
	vec2 metres=mix(at,vec2(at.x+at.y*.58,park_world.y),side);
	float macro=urban_macro(at*.83);
	float style=.876+urban_gray(COLOR.rgb)*.28;
	float night=decorative_lighting();
	int kind=lawn ? URBAN_TURF : URBAN_STONE;
	if (lawn && side<.55) { metres=urban_turf_coordinates(metres); }
	vec3 ground=urban_base(metres,kind);
	vec4 finish=urban_surface(metres,kind);
	float seam=0.;
	float bevel=0.;
	if (lawn) {
		float straw=smoothstep(.02,.66,macro)*.43;
		ground=mix(ground,ground*vec3(1.18,.99,.80),straw)*(.96+.17*macro);
	} else {
		// A modest running-bond module picks out the promenade against the
		// cast side walks; the saw cut is under a centimetre, not a dark grid.
		vec2 dimensions=vec2(1.47,1.04);
		vec2 paving=pour_position;
		float row=floor((paving.y+.08)/dimensions.y+.5);
		paving.x+=mod(row,2.0)*dimensions.x*.5;
		vec2 s=urban_cuts(paving,dimensions);
		seam=s.x*.29*(1.-side);
		bevel=s.y*.16*(1.-side);
		float stone=urban_stamp(floor((paving+dimensions*.5)/dimensions));
		ground*=.97+stone*.115+macro*.114-side*.21;
	}
	ALBEDO=ground*style*(1.-seam-bevel);
	ROUGHNESS=clamp(finish.b + side*.07,lawn ? .63 : .69,1.);
	SPECULAR=lawn ? .21 : .29;
	NORMAL=urban_normal(face,VERTEX,metres,(finish.rg*2.-1.)*(lawn ? .69 : .90));
	AO=clamp(.91+(finish.a-.49)*.26-seam*.20,.65,1.);
	// A low soft fill keeps detail below the viaduct without making the park luminous.
	EMISSION=ALBEDO*(OUTPUT_IS_SRGB ? .055+.13*night : .018+.045*night);
}

shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://miami_urban_ground.gdshaderinc"

uniform int surface_kind = 0;
// FlatLayer supplies route metres. Authored civic box slabs can derive
// aligned metre coordinates from their world-scaled object axes instead.
uniform bool route_aligned = true;
varying vec3 world_point;
varying vec2 block_metres;
varying flat float block_width;

void vertex() {
	world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec2 footprint=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
	block_metres=(VERTEX.xz+vec2(.5))*footprint;
	block_width=footprint.x;
}

void fragment() {
	vec2 at=world_point.xz;
	vec2 metres=at;
	vec2 route_uv=route_aligned ? UV : block_metres;
	int layer=URBAN_CEMENT;
	float park_edge=0.;
	float details=.75;
	float hue=urban_macro(at*.70);
	float night=decorative_lighting();
	vec3 face=urban_face(VERTEX,VIEW);
	vec3 face_world=(INV_VIEW_MATRIX*vec4(face,0.0)).xyz;
	float wall=1.-smoothstep(.20,.84,abs(face_world.y));
	float joint=0.;
	float bevel=0.;
	float tint=1.;
	float stain=0.;
	float passive=0.;

	if (surface_kind==0) {
		layer=URBAN_ASPHALT;
		details=.78;
		tint=.94+hue*.18;
		stain=clamp(.24+.54*hue,0.,.70);
		passive=OUTPUT_IS_SRGB ? .058+.247*night : .018+.061*night;
	} else if (surface_kind==1 || surface_kind==4) {
		// All joints are in actual lot coordinates, not fixed world axes.
		// Major sidewalk cuts are visible only where a real width resolves.
		vec2 spacing=vec2(3.24,2.60);
		if (surface_kind==4) {
			layer=URBAN_STONE;
			spacing=vec2(2.40,1.80);
		}
		vec2 edges=urban_cuts(route_uv,spacing);
		vec2 cell=floor((route_uv+vec2(.16,.73)+spacing*.5)/spacing);
		float age=urban_stamp(cell)*(1.-smoothstep(.45,1.66,urban_footprint(route_uv)));
		tint=.96 + age*.097 + hue*.10;
		joint=edges.x*.44;
		bevel=edges.y*.32;
		passive=OUTPUT_IS_SRGB ? .048+.10*night : .018+.039*night;
	} else if (surface_kind==2) {
		layer=URBAN_TURF;
		details=.58;
		tint=1.0+hue*.023;
		if (!route_aligned && wall<.55) {
			float edge=min(route_uv.x,block_width-route_uv.x);
			park_edge=1.-smoothstep(.118,.182,edge);
			if (park_edge>.50) {
				layer=URBAN_CEMENT;
				tint=1.09;
				details=.68;
				joint=.20*urban_joint(route_uv.y,2.6,.008);
			}
		}
		passive=OUTPUT_IS_SRGB ? .026+.05*night : .012+.023*night;
	} else {
		// The curved cap is smoother than vertical cement below it. Use the
		// authored road-coordinate tangent on sides, with world height.
		float x_face=smoothstep(.38,.73,abs(face_world.x));
		float edge_at=mix(route_uv.x,route_uv.y,x_face);
		vec2 vertical=vec2(edge_at,world_point.y);
		metres=mix(at,vertical,wall);
		joint=urban_joint(edge_at+.37,2.60,.008)*.31;
		tint=1.07-wall*.17+hue*.048;
		details=.66;
		passive=OUTPUT_IS_SRGB ? .055+.096*night : .020+.035*night;
	}
	if (wall>.5 && surface_kind!=3) {
		// Side faces of authored civic slabs need their own physical grain.
		metres=vec2(mix(at.x,at.y,smoothstep(.35,.68,abs(face_world.x))),world_point.y);
		tint*=.83;
	}
	if (layer==URBAN_TURF && wall<.55) { metres=urban_turf_coordinates(metres); }
	vec3 color=urban_base(metres,layer);
	if (park_edge>.044 && park_edge<.956) {
		vec3 other=urban_base(at,layer==URBAN_TURF ? URBAN_CEMENT : URBAN_TURF);
		color=mix(color,other,layer==URBAN_TURF ? park_edge : 1.-park_edge);
	}
	vec4 finish=urban_surface(metres,layer);
	vec3 stained=color;
	if (surface_kind==0) {
		// Bleached binder and tar-rich repair fields stay matt and darkened.
		stained=mix(color*.90,color*vec3(1.13,1.10,1.06),stain);
	}
	ALBEDO=stained*tint*(1.-joint-bevel);
	ROUGHNESS=layer==URBAN_TURF ? clamp(finish.b,.85,.92) : clamp(finish.b-.054*stain+joint*.18,.63,1.);
	SPECULAR=layer==URBAN_TURF ? .15 : .27;
	AO=layer==URBAN_TURF ? .96 : clamp(.91+(finish.a-.5)*.23-joint*.21,.65,1.);
	NORMAL=urban_normal(face,VERTEX,metres,(finish.rg*2.-1.)*details);
	vec3 night_fill=vec3(.88,.94,1.);
	EMISSION=ALBEDO*passive*mix(vec3(1.),night_fill,night*.55);
}

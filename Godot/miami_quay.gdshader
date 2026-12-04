shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://miami_urban_ground.gdshaderinc"

varying vec3 ground_world;

void vertex() {
	ground_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

float quay_strip(float x,float low,float high,float edge) {
	return smoothstep(low-edge,low+edge,x)*(1.-smoothstep(high-edge,high+edge,x));
}

void fragment() {
	float x=UV.x;
	float tide_distance=max(-x-126.45,x-239.79);
	vec2 at=ground_world.xz;
	float break_up=urban_macro(at*.77);
	float w=quay_strip(x,-30.7,-18.7,.74)+quay_strip(x,-116.1,-105.9,.95);
	float e=quay_strip(x,22.4,43.5,.67)+quay_strip(x,110.,131.,1.16)
		+quay_strip(x,143.0,224.85,.22);
	vec3 face=urban_face(VERTEX,VIEW);
	vec3 normal_world=(INV_VIEW_MATRIX*vec4(face,0.)).xyz;
	float level_face=smoothstep(.27,.91,abs(normal_world.y));
	float sidewalk=max(quay_strip(x,-11.26,-6.13,.052),quay_strip(x,19.53,21.11,.052));
	float waterside=max(quay_strip(x,-126.35,-117.8,.24),quay_strip(x,225.15,239.77,.16));
	float coping=max(quay_strip(x,-6.48,-6.15,.048),quay_strip(x,19.55,19.88,.048));
	float park_east=quay_strip(x,142.55,143.08,.055)+quay_strip(x,224.68,225.18,.055);
	// A genuine coastal park walkway breaks up the big lawn, using the same
	// cheap quay draw and the grade that already supports the near plots.
	float bay_walk=quay_strip(x,183.65,186.44,.075);
	float park_west=quay_strip(x,-30.83,-30.42,.055)+quay_strip(x,-18.95,-18.54,.055);
	float grass_rim=clamp(park_east+park_west,0.,1.);
	float marine=smoothstep(-.2,.15,tide_distance);
	float plant=clamp((w+e)*(1.-waterside)*(1.-sidewalk)*(1.-bay_walk)*level_face,0.,1.);
	// A clean concrete sleeve surrounds the terrain support. Ground beneath
	// the city stays mineral, with clearly delineated planted areas.
	int layer=plant>.50 ? URBAN_TURF : URBAN_STONE;
	vec2 metres=at;
	float joint=0.;
	float bevel=0.;
	float stain=0.;
	float tint=.90+break_up*.20;
	vec3 color;
	if (level_face < .6) {
		// Seawall cladding uses the UV station and true height on both shores,
		// avoiding smeared triplanar textures at a near-vertical quay cap.
		layer=URBAN_CEMENT;
		metres=vec2(UV.y,ground_world.y);
		float pilaster=urban_joint(UV.y+.75,5.0,.016);
		float brine=1.-smoothstep(.06,1.39,abs(ground_world.y+3.68));
		float damp=1.-smoothstep(-2.70,-1.62,ground_world.y);
		tint=(.96-.16*marine)*mix(1.,.58,damp*marine);
		joint=pilaster*.54*marine;
		stain=brine*marine;
		color=urban_base(metres,layer)*mix(vec3(1.),vec3(.67,.84,.64),stain*.76);
	} else if (sidewalk>.5 || coping>.5 || grass_rim>.50 || bay_walk>.50) {
		layer=URBAN_CEMENT;
		vec2 lines=urban_cuts(UV,vec2(3.24,2.60));
		joint=lines.x*.40;
		bevel=lines.y*.26;
		tint=1.01+.10*max(coping,grass_rim)+.075*break_up;
		color=urban_base(metres,layer);
	} else if (waterside>.50 || (marine>.08 && level_face>.9)) {
		layer=URBAN_STONE;
		vec2 lines=urban_cuts(UV,vec2(3.30,2.60));
		joint=lines.x*.27;
		bevel=lines.y*.20;
		tint=1.08+.096*break_up;
		color=urban_base(metres,layer)*vec3(1.05,1.04,1.0);
	} else if (layer==URBAN_TURF) {
		metres=urban_turf_coordinates(metres);
		color=urban_base(metres,layer);
		tint=1.0+.026*break_up;
	} else {
		// Utilitarian aggregate away from footpaths; broad restrained patches
		// stop the empty outer field looking like a featureless sheet.
		color=urban_base(metres,layer)*mix(vec3(.81,.88,.92),vec3(1.06,1.04,.98),.5+.5*break_up);
	}
	// Narrow grass boundaries receive the adjoining stone color instead of a
	// noisy dither or a visibly artificial checker pattern.
	if (plant>.025 && plant<.975 && level_face>=.6 && grass_rim<.1 && bay_walk<.1) {
		int edge_kind=layer==URBAN_TURF ? URBAN_STONE : URBAN_TURF;
		float fade=layer==URBAN_TURF ? 1.-plant : plant;
		color=mix(color,urban_base(edge_kind==URBAN_TURF ? urban_turf_coordinates(at) : at,edge_kind),fade);
	}
	vec4 finish=urban_surface(metres,layer);
	ALBEDO=color*tint*(1.-joint-bevel);
	ROUGHNESS=layer==URBAN_TURF ? clamp(finish.b,.85,.92) : clamp(finish.b+joint*.09-.10*stain,.62,1.);
	SPECULAR=layer==URBAN_TURF ? .15 : .28;
	NORMAL=urban_normal(face,VERTEX,metres,(finish.rg*2.-1.)*(layer==URBAN_TURF ? .58 : .85));
	AO=layer==URBAN_TURF ? .96 : clamp(.91+(finish.a-.49)*.22-joint*.24,.64,1.);
	// Existing low coastal guide lamps retain the global twilight switching.
	float signal=quay_strip(x,-127.40,-127.08,.055)+quay_strip(x,238.49,238.77,.055);
	float lamp=urban_joint(UV.y+.75,7.0,.14);
	float night=decorative_lighting();
	EMISSION=vec3(.59,.43,.28)*signal*lamp*night*(.36+.32*level_face)
		+ ALBEDO*(OUTPUT_IS_SRGB ? .032+.09*night : .013+.037*night);
}

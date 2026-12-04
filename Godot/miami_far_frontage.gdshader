shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, shadows_disabled;
#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://miami_horizon_filter.gdshaderinc"
global uniform vec4 nightshift_sky_cycle;
instance uniform vec2 frontage_handoff = vec2(600.0,760.0);

varying vec2 facade_m;
varying flat vec4 lot_look;
varying flat float distance_to_lot;
varying float roof;

void vertex() {
	vec3 dims=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec3 m=VERTEX*dims;
	facade_m=vec2(mix(m.x,m.z,abs(NORMAL.x)),m.y);
	roof=abs(NORMAL.y);
	lot_look=INSTANCE_CUSTOM;
	distance_to_lot=distance(MODEL_MATRIX[3].xz,CAMERA_POSITION_WORLD.xz);
}

float tenant_hash(vec2 p) {
	vec2 x=fract(p*vec2(.1279,.1733)+vec2(.14,.46));
	x+=dot(x,x.yx+19.71);
	return fract(x.x*x.y);
}

void fragment() {
	float group=floor(lot_look.a);
	float glass=mod(group,2.);
	float transition=mix(frontage_handoff.x,frontage_handoff.y,step(1.5,group));
	// Opaque depth-tested pixels. This small, inset fallback starts just
	// before the foreground range: no whole transparent layer or unfilled gap.
	float local_transfer=smoothstep(transition-43.,transition-12.,distance_to_lot);
	if (nightshift_miami_visual_range>0.0) {
		float depth=max(-VERTEX.z,0.0)/nightshift_miami_visual_range;
		local_transfer*=1.-smoothstep(.93,.998,depth);
	}
	float ordered=ns_bay_dither(FRAGCOORD.xy);
	if (local_transfer<=ordered) { discard; }

	vec3 tint=lot_look.rgb;
	if (OUTPUT_IS_SRGB) { tint=pow(max(tint,vec3(0.)),vec3(.4545)); }
	float twilight=nightshift_sky_cycle.y;
	float moon=nightshift_sky_cycle.z;
	vec2 grid=facade_m/vec2(mix(3.2,3.8,glass),3.29);
	vec2 footprint=min(fwidth(grid),vec2(1.));
	float resolved=1.-smoothstep(.31,.77,max(footprint.x,footprint.y));
	vec2 panel=1.-smoothstep(vec2(.27),vec2(.39)+footprint*.32,abs(fract(grid)-.5));
	float rooms=(1.-roof)*mix(.27,panel.x*panel.y,resolved);
	float facing=1.-abs(dot(normalize(NORMAL),normalize(VIEW)));
	vec3 sky=mix(vec3(.30,.47,.66),vec3(.83,.45,.26),twilight*.63);
	sky=mix(sky,vec3(.11,.18,.32),moon*.77);
	ALBEDO=tint*mix(1.01,.71,rooms)*mix(1.,.72,moon)*mix(1.,.88,roof);
	ROUGHNESS=mix(.76,.39,glass);
	METALLIC=.08*glass;
	float seed=fract(lot_look.a)*683.;
	float tenant=tenant_hash(floor(grid)+vec2(seed,seed*.67));
	float lit=mix(.106,smoothstep(.78,.97,tenant),resolved);
	vec3 lamp=mix(vec3(.47,.68,.97),vec3(1.,.63,.32),step(.875,tenant));
	vec3 windows=lamp*rooms*lit*decorative_lighting()*(OUTPUT_IS_SRGB ? .52 : .75);
	EMISSION=windows+sky*(.16+.48*facing*facing)*rooms*mix(.09,.49,glass);
}

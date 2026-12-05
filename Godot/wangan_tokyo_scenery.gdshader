shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, shadows_disabled;
#include "res://nightshift_scene_lighting.gdshaderinc"
global uniform vec4 nightshift_sky_cycle;

instance uniform float skyline_limit = 1780.0;
instance uniform float skyline_mobile = 0.0;
varying vec2 facade_m;
varying float top_face;
varying flat vec2 paint_mode;
varying flat vec3 room_right;

void vertex() {
	vec3 lateral = cross(NORMAL,vec3(0.,1.,0.));
	float lateral_sq = dot(lateral,lateral);
	lateral *= inversesqrt(max(lateral_sq,.00001));
	facade_m = vec2(dot(VERTEX,lateral),VERTEX.y);
	top_face = abs(NORMAL.y);
	paint_mode = UV2;
	room_right = mat3(MODEL_MATRIX)*lateral;
}

float noise_cell(vec2 p) {
	p = fract(p*vec2(.1279,.1733)+vec2(.14,.46));
	p += dot(p,p.yx+19.71);
	return fract(p.x*p.y);
}


#if CURRENT_RENDERER != RENDERER_MOBILE
// One perspective ray in a normalized box behind the window. Exit t=1 is
// the far wall; smaller t meets side, floor, or ceiling first. This costs
// no atlas sample and the distant glazing never enters this branch.
vec2 interior_box(vec2 entrance, vec2 ray_into, float salt) {
	vec2 sign_dir = vec2(step(0.,ray_into.x),step(0.,ray_into.y))*2.-1.;
	vec2 to_side = (sign_dir-entrance)/(sign_dir*max(abs(ray_into),vec2(.0001)));
	float distance_in = clamp(min(min(to_side.x,to_side.y),1.),0.,1.);
	vec2 hit = entrance+ray_into*distance_in;
	float back_wall = smoothstep(.91,1.,distance_in);
	float side_wall = step(to_side.x,to_side.y);
	float floorplane = (1.-step(0.,ray_into.y))*(1.-side_wall);
	float vertical_divider = smoothstep(.063,.19,abs(hit.x-.28+.38*salt));
	float floor_line = smoothstep(-.88,-.61,hit.y);
	float desk = (1.-smoothstep(-.49,-.40,hit.y))*smoothstep(-.85,-.71,hit.y)
		*(1.-smoothstep(.42,.71,abs(hit.x+.28)));
	float wall_beam = smoothstep(.46,.79,hit.y) * vertical_divider;
	float back_room = .54+.39*floor_line+.14*wall_beam-desk*.27;
	float left_room = .48+.26*floorplane+.12*(hit.y*.5+.5)+.18*distance_in;
	return vec2(mix(left_room,back_room,back_wall),mix(.43,.88,back_wall));
}
#endif

void fragment() {
	float range = length(VERTEX);
	float cutoff = smoothstep(skyline_limit*.83,skyline_limit,range);
	if (cutoff>.001) {
		float blue_noise = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		if (cutoff>blue_noise) { discard; }
	}
	vec3 pigment = OUTPUT_IS_SRGB ? pow(max(COLOR.rgb,vec3(0.0)),vec3(.45455)) : COLOR.rgb;
	float evening = nightshift_sky_cycle.y;
	float moon = nightshift_sky_cycle.z;
	float supply = decorative_lighting();
	float code = paint_mode.x;
	float salt = paint_mode.y;
	ALBEDO = pigment;
	ROUGHNESS = .81;
	SPECULAR = .22;

	if (code>.45 && code<1.6) {
		// Window bays stay metric as strips, podiums and slender towers vary.
		// As their gaps become subpixel, switch to average glass coverage.
		vec2 grid = facade_m / mix(vec2(2.84,3.54),vec2(4.0,4.14),salt);
		vec2 pixel = min(fwidth(grid),vec2(1.));
		float resolved = 1.-smoothstep(.15,.83,max(pixel.x,pixel.y));
		vec2 b = abs(fract(grid)-.5);
		vec2 p = 1.-smoothstep(vec2(.343,.318)-pixel*.26,vec2(.424,.396)+pixel*.28,b);
		float side = 1.-smoothstep(.65,.94,top_face);
		float glass = mix(.70,p.x*p.y,resolved)*side;
		float face = clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.);
		float graze = (1.-face)*(1.-face);
		vec3 tinted = mix(pigment*.89,pigment*1.52,graze*.72+.16);
		float sky_weight = (1.-moon)*.22 + .028;
		vec3 sky = mix(vec3(.204,.366,.552),vec3(.724,.398,.333),evening*.63);
		tinted += sky*sky_weight*glass*(.10+graze*.25);
		ALBEDO = mix(pigment*.55,tinted,glass);
		ROUGHNESS = mix(.79,.34+salt*.14,glass);
		METALLIC = .14*glass;
		SPECULAR = .20+.27*glass;
		
		float room = noise_cell(floor(grid)+vec2(salt*94.87,salt*38.21));
		float floors = noise_cell(vec2(floor(grid.y*.56),salt*26.7));
		float occupancy = smoothstep(.60+.25*floors,.93,room);
		float late = .12+.21*skyline_mobile;
		float lit = mix(late*side,occupancy*glass,resolved)*supply;
#if CURRENT_RENDERER != RENDERER_MOBILE
		if (skyline_mobile<.3 && resolved>.34 && glass>.05 && face>.12 && range<500.) {
			float weight = resolved*smoothstep(.15,.55,glass)*(1.-smoothstep(325.,500.,range));
			vec3 v_world = mat3(INV_VIEW_MATRIX)*normalize(VIEW);
			vec2 local_view = vec2(dot(v_world,room_right),v_world.y);
			vec2 entry = clamp((fract(grid)-.5)/vec2(.397,.367),vec2(-.99),vec2(.99));
			vec2 sight = -local_view/max(.17,face)*vec2(.62,.54);
			vec2 room = interior_box(entry,sight,salt);
			lit *= mix(1.,room.x,weight);
			ALBEDO *= mix(1.,.79+room.y*.16,weight*glass);
		}
#endif
		vec3 warm = OUTPUT_IS_SRGB ? vec3(1.,.75,.48) : vec3(1.,.59,.23);
		vec3 cold = OUTPUT_IS_SRGB ? vec3(.54,.77,.94) : vec3(.32,.68,.94);
		vec3 room_light = mix(cold,warm,step(.49,room));
		EMISSION = room_light*lit*mix(.24,.57,salt)*(OUTPUT_IS_SRGB ? .77:1.04);
		EMISSION += sky*glass*.065*(1.-moon);
	} else if (code>=1.6) {
		// One mesh for translucent optics, neon letters and dim service LEDs.
		// Navigational beacons retain their low phase-safe output in daylight.
		float beacon = step(2.6,code)*(1.-step(3.55,code));
		float safety = step(3.55,code);
		float wink = .50+.50*smoothstep(-.30,.64,sin(TIME*1.94+salt*13.4));
		float power = mix(supply,max(.32,supply)*wink,beacon);
		power = max(power,.21*safety);
		ALBEDO = pigment*.47;
		ROUGHNESS = .47;
		SPECULAR = .30;
		EMISSION = pigment * power * mix(1.72,2.56,beacon) * (OUTPUT_IS_SRGB ? .82 : 1.0);
	}
}

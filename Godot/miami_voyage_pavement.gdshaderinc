#include "res://miami_urban_ground.gdshaderinc"
#ifdef NIGHTSHIFT_ROAD_PC
#include "res://miami_road_detail.gdshaderinc"
#endif

// The shared dielectric asphalt uses paired, independently mipmapped
// aggregate and normal/roughness/height. No screen grab or depth read.
uniform vec4 white_paint : source_color = vec4(.87,.86,.82,1.0);
uniform vec4 yellow_paint : source_color = vec4(.95,.63,.115,1.0);
uniform vec4 rear_pose;    // world XZ, unit forward XZ
uniform vec4 traffic_pose; // closest vehicle only, supplied by World
uniform float brake_gain = 0.0;
uniform float analytic_reflections : hint_range(0.0,1.0) = 1.0;
uniform bool lean_surface = false;
instance uniform float entry_extra = 0.0;
instance uniform float exit_extra = 0.0;
// Fixture station in its repeat period; 0=open air, 1=bridge, 2=tunnel.
instance uniform vec2 lamp_context = vec2(-1.0,0.0);
// Absolute route metres, then 1 for an occupied Brickell skyline strip.
instance uniform vec2 road_context = vec2(0.0,0.0);
instance uniform vec4 west_facades = vec4(-500.0);
instance uniform vec4 east_facades = vec4(-500.0);
varying vec3 world_ground;

void vertex() {
	world_ground = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

float mask_line(float delta, float half_width) {
	float px = clamp(fwidth(delta)*.64,.001,.34);
	return 1.0-smoothstep(max(0.0,half_width-px),half_width+px,abs(delta));
}

float seed_patch(vec2 cell, vec2 factor) {
	return fract(sin(dot(mod(cell,4096.0),factor))*4375.129);
}

vec3 repair(vec2 metres, float lane) {
	vec2 cell = vec2(floor((lane+1.75)/3.5),floor(metres.y/29.0));
	float lottery = seed_patch(cell,vec2(12.513,78.941));
	float area = seed_patch(cell,vec2(38.013,19.147));
	float longitudinal = mod(metres.y,29.0)-mix(7.5,20.0,area);
	float lateral = mod(lane+1.75,3.5)-1.75-(lottery-.5)*.8;
	float edge = max(abs(longitudinal)-mix(2.4,5.9,lottery),abs(lateral)-mix(.70,1.21,area));
	float enabled = smoothstep(.41,.44,lottery);
	float patch = enabled*(1.0-smoothstep(-.05,.06,edge));
	float seal = enabled*mask_line(edge,.028)*(1.0-smoothstep(.22,.80,urban_footprint(metres)));
	return vec3(patch,seal,lottery);
}

mat3 road_frame(vec2 metres, vec3 point, vec3 face) {
	vec2 u = dFdx(metres);
	vec2 v = dFdy(metres);
	vec3 a = dFdx(point);
	vec3 b = dFdy(point);
	float area = u.x*v.y-u.y*v.x;
	float handed = area<0.0 ? -1.0 : 1.0;
	vec3 lateral = a*v.y-b*u.y;
	vec3 along = b*u.x-a*v.x;
	lateral = lateral*(handed/max(length(lateral),.0000001));
	along = along*(handed/max(length(along),.0000001));
	return mat3(lateral,along,face);
}

float dual_pool(float x, float along, vec2 poles, vec2 size) {
	return lamp_falloff(vec2(x-poles.x,along),size)+lamp_falloff(vec2(x-poles.y,along),size);
}

float nearest_lot(vec4 stations, float station) {
	vec4 d = abs(stations-vec4(station));
	return min(min(d.x,d.y),min(d.z,d.w));
}

vec3 skyline_return(vec2 point, float glancing, float grain) {
	float west_dx = abs(point.x+24.0+grain*.42);
	float east_dx = abs(point.x-53.0+grain*.49);
	float west = (1.0-smoothstep(3.0,13.8,west_dx))*(1.0-smoothstep(2.8,14.2,nearest_lot(west_facades,point.y)));
	float east = (1.0-smoothstep(4.0,17.4,east_dx))*(1.0-smoothstep(3.1,15.2,nearest_lot(east_facades,point.y)));
	// Two banks around real plan-lot stations. These are broad window
	// colors for no-SSR renderers, not mirror images of the buildings.
	return (vec3(.143,.208,.272)*west+vec3(.205,.095,.096)*east)*glancing;
}

float car_return(vec4 pose, vec3 camera, float ripple, float to_cam) {
	float valid = step(.5,dot(pose.zw,pose.zw));
	if (valid < .5) { return 0.0; }
	vec2 dir = normalize(pose.zw);
	vec2 side = vec2(-dir.y,dir.x);
	vec2 delta = world_ground.xz-pose.xy;
	float behind = -dot(delta,dir)-1.67;
	float span = .185+.061*max(behind,0.0);
	float lane = abs(dot(delta,side))-.65+ripple*.108;
	float width = 1.0-smoothstep(.027,span,abs(lane));
	float falloff = smoothstep(-.16,.22,behind)*(1.0-smoothstep(.3,8.35,behind));
	// The elongated red reflection fades from either side and cannot
	// illuminate the front of the vehicle or cross to an unrelated lane.
	float facing = smoothstep(-.7,.1,dot(camera.xz-pose.xy,-dir)*.18);
	return width*falloff*facing*(1.0-smoothstep(48.0,91.0,to_cam));
}

void fragment() {
	float night = decorative_lighting();
	float safety = lamp_context.y;
	float supply = max(night,step(.5,safety)*.69);
	float extra = mix(entry_extra,exit_extra,smoothstep(0.0,260.0,UV.y));
	float x = mix(-6.15-extra,19.55,UV.x);
	float station = UV.y;
	vec2 metres = vec2(x,road_context.x+station);
	float carriageway = x>6.7 ? 13.4 : 0.0;
	float travel_x = x-carriageway;
	float viewport_footprint = urban_footprint(metres);
	vec3 base = urban_base(metres,URBAN_ASPHALT);
	vec4 finish = urban_surface(metres,URBAN_ASPHALT);
	float grit = finish.a;
	float repair_noise = urban_macro(metres*vec2(.78,.68));
	vec3 patched = repair(metres,travel_x);
	float axles = abs(mod(travel_x+1.75,3.5)-1.75)-.73;
	float polished = 1.0-smoothstep(.11,.45,abs(axles));
	float damp = smoothstep(.23,.72,.48+repair_noise*.26+(grit-.5)*.32+polished*.068+patched.x*.074);
	float film = clamp((.09+.73*damp)*mix(.77,1.0,supply),.0,.90);
	vec3 pavement = base*(.99+repair_noise*.073-polished*.075)*mix(1.0,.72,film);
	pavement *= 1.0-.17*patched.x-.35*patched.y;
#ifdef NIGHTSHIFT_ROAD_PC
	vec4 physical = ns_road_weather(metres,travel_x,viewport_footprint);
	vec4 alternate = ns_road_second_aggregate(metres,viewport_footprint);
	float pitting = (grit*.67+alternate.a*.33)-.5;
	float puddle = smoothstep(.13,.78,.344+physical.y*1.05+physical.x*.17+pitting*.17+patched.x*.11);
	// A reflective film sits in the stable polished wheel paths, with
	// granules breaking through on open shoulders and the drier tunnel.
	film = clamp((.048+.90*puddle)*mix(.84,1.0,supply)*mix(1.0,.62,step(1.5,safety)),.02,.86);
	float deposit = 1.0 + physical.y*.35 + pitting*.146 - physical.x*.17;
	pavement = base*deposit*mix(1.0,.754,film);
	pavement *= 1.0-.144*patched.x-.36*patched.y-.47*physical.z;
	pavement *= 1.0+.12*abs(physical.w);
#endif

	float dash_at = mod(station,13.0);
	float dash = smoothstep(.044,.149,dash_at)*(1.0-smoothstep(3.09,3.22,dash_at));
	float divider = min(abs(travel_x-1.85),abs(travel_x+1.85));
	float outside1 = abs(x+5.25);
	float outside2 = abs(x+8.75);
	float outer_lane1 = smoothstep(.5,2.5,extra);
	float outer_lane2 = smoothstep(4.0,6.0,extra);
	float lane = max(mask_line(divider,.065),max(mask_line(outside1,.065)*outer_lane1,mask_line(outside2,.065)*outer_lane2));
	float white_edge = min(abs(x+5.65+extra),abs(x-19.05));
	float center_yellow = min(abs(x-5.65),abs(x-7.75));
	float white = max(lane*dash,mask_line(white_edge,.085));
	float yellow = mask_line(center_yellow,.090);
	#ifdef NIGHTSHIFT_ROAD_PC
	// Single stripes and dashes are filtered independently in true route
	// metres, even at grazing angles. Keep original authored line positions.
	vec2 road_pixel = fwidth(metres);
	float dash_area = ns_surface_repeat(station,road_pixel.y,13.0,.084,3.155);
	float lane_coverage = ns_surface_interval(travel_x,road_pixel.x,-1.915,-1.785)
		+ns_surface_interval(travel_x,road_pixel.x,1.785,1.915);
	lane_coverage += ns_surface_interval(x,road_pixel.x,-5.315,-5.185)*outer_lane1
		+ns_surface_interval(x,road_pixel.x,-8.815,-8.685)*outer_lane2;
	float edge_coverage = ns_surface_interval(x+extra,road_pixel.x,-5.735,-5.565)
		+ns_surface_interval(x,road_pixel.x,18.965,19.135);
	white = min(1.0,edge_coverage+lane_coverage*dash_area);
	yellow = min(1.0,ns_surface_interval(x,road_pixel.x,5.56,5.74)
		+ns_surface_interval(x,road_pixel.x,7.66,7.84));
#endif
	float paint = max(white,yellow);
	vec3 white_mul = white_paint.rgb*(.82+.19*grit);
	vec3 yellow_mul = yellow_paint.rgb*(.84+.16*grit);
	float erosion = mix(.91,1.0,smoothstep(.15,.55,grit));
#ifdef NIGHTSHIFT_ROAD_PC
	erosion *= ns_road_paint_wear(grit,alternate.a,physical.x,physical.z,viewport_footprint);
	white_mul *= 1.0-.12*physical.x-.065*film;
	yellow_mul *= 1.0-.095*physical.x-.062*film;
#endif
	ALBEDO = mix(mix(pavement,white_mul,white*erosion),yellow_mul,yellow*erosion);

	vec3 face = urban_face(VERTEX,VIEW);
	mat3 frame = road_frame(metres,VERTEX,face);
	vec2 bump = (finish.rg*2.0-1.0)*mix(.62,.44,film)*(1.0-.37*paint);
	NORMAL = normalize(face+frame[0]*bump.x+frame[1]*bump.y);
	ROUGHNESS = clamp(mix(max(finish.b,.685),.178,film)+paint*.094+patched.y*.081,.245,.96);
	SPECULAR = mix(.27,.51,film);
	AO = clamp(.958+(grit-.5)*.17-patched.y*.082,.79,1.0);
#ifdef NIGHTSHIFT_ROAD_PC
	// Second aggregate scale and tiny raised seam lips are resolved using
	// the deck's real derivative-derived tangent basis, including bank.
	vec2 second_bump = (alternate.rg*2.0-1.0)*(.20+.20*(1.0-film));
	second_bump *= 1.0-.55*paint;
	bump += second_bump+vec2(0.0,physical.w*.14);
	NORMAL = normalize(face+frame[0]*bump.x+frame[1]*bump.y);
	float peaks = .7*finish.b+.3*alternate.b;
	float dry_finish = max(.685,peaks)+.055*physical.y;
	float wet_finish = .178+.087*(1.0-physical.x)+.055*grit;
	// Variance removed from the minified aggregate normals belongs in
	// roughness, not a sharp, sparkling highlight at the road's horizon.
	float crest = smoothstep(.074,.92,viewport_footprint);
	float rough = mix(dry_finish,wet_finish,film)+paint*.105+physical.z*.14+patched.y*.082;
	ROUGHNESS = clamp(sqrt(rough*rough + crest*mix(.019,.046,film)),.219,.97);
	SPECULAR = mix(.30,.51,film)+.023*paint;
	AO = max(.72,AO-.091*physical.z);
#endif
	// A shallow dielectric water film, not metallic or mirror-flat tarmac.
	if (!lean_surface) {
		CLEARCOAT = film*.23;
		CLEARCOAT_ROUGHNESS = .18+.19*(1.0-film);
#ifdef NIGHTSHIFT_ROAD_PC
		CLEARCOAT = film*(.29-.11*paint)*(.82+.18*grit);
		CLEARCOAT_ROUGHNESS = .14+.23*(1.0-film)+.08*paint+.096*crest;
#endif
	}

	vec3 camera = CAMERA_POSITION_WORLD;
	float to_cam = length(camera-world_ground);
	float reflect_range = 1.0-smoothstep(42.0,105.0,to_cam);
	float eye_angle = max(dot(face,VIEW),.055);
	float glancing = 1.0-smoothstep(.23,.93,eye_angle);
	vec3 bounce = ALBEDO*(OUTPUT_IS_SRGB ? (.059+.081*supply) : (.021+.031*supply));
	bounce += ALBEDO*paint*supply*.044;
	if (supply>.001) {
		float low_angle = smoothstep(.07,.46,eye_angle);
		vec2 view_route = vec2(dot(VIEW,frame[0]),dot(VIEW,frame[1]));
		vec2 mirror = -view_route*clamp(7.8/eye_angle,0.0,140.0);
		vec2 lamp_ripple = vec2((grit-.5)*.71,repair_noise*1.72);
		vec2 predicted = vec2(x,station)+mirror+lamp_ripple;
		float texture_return = film*(.57+(.58+grit*.43)*glancing)*(.77+.23*repair_noise);
		float soft_pool;
		float core_return;
		vec3 hue;
		if (safety>1.5) {
			float at = mod(station,10.0)-5.0;
			float mirror_at = mod(predicted.y,10.0)-5.0;
			soft_pool = .28+.52*dual_pool(x,at,vec2(-4.0,17.0),vec2(8.7,7.5));
			core_return = dual_pool(predicted.x,mirror_at,vec2(-4.0,17.0),vec2(2.0,4.0));
			hue = vec3(.34,.45,.58);
		} else {
			float coastal = 1.0-step(0.0,lamp_context.x);
			float pitch = mix(50.0,60.0,coastal);
			float phase = mix(lamp_context.x,15.0,coastal);
			// Matches the actual double fixtures in the bridge/city and
			// inherited coastal kits instead of drifting independently.
			vec2 poles = mix(vec2(4.3,9.1),vec2(4.0,9.4),coastal);
			float at = mod(station-phase+pitch*.5,pitch)-pitch*.5;
			float mirror_at = mod(predicted.y-phase+pitch*.5,pitch)-pitch*.5;
			soft_pool = .69*dual_pool(x,at,poles,vec2(5.1,13.5));
			core_return = dual_pool(predicted.x,mirror_at,poles,vec2(1.25,4.6));
			hue = vec3(.53,.276,.119);
		}
		float scenery = clamp(analytic_reflections,0.0,1.0);
		bounce += hue*supply*soft_pool*(.138+.21*texture_return);
		bounce += hue*supply*core_return*texture_return*reflect_range*low_angle*scenery*.94;
		if (road_context.y>.5 && scenery>.05) {
			bounce += skyline_return(predicted,glancing,repair_noise)*reflect_range*texture_return*scenery*night*.69;
		}
	}
	float moving = car_return(rear_pose,camera,repair_noise,to_cam)*brake_gain;
	moving += car_return(traffic_pose,camera,repair_noise,to_cam)*.72;
	bounce += vec3(.69,.027,.014)*min(moving,2.0)*(film*.62+.13)*max(.31,glancing)*max(night,.19)*analytic_reflections;

#ifndef NIGHTSHIFT_ROAD_PC
	// Low raised cat-eye housings and two retro faces are covered by this
	// same road draw. They have no gameplay/collision effect. A tiny bevel
	// changes the normal at close range and disappears before it shimmers.
	if (to_cam<86.0) {
		float transverse = min(divider,min(mix(12.0,outside1,outer_lane1),mix(12.0,outside2,outer_lane2)));
		float amber = step(center_yellow,transverse);
		float stud_x = min(center_yellow,transverse);
		float stud_z = abs(mod(station-4.9+6.5,13.0)-6.5);
		float resolve = 1.0-smoothstep(.046,.195,viewport_footprint);
		float socket = mask_line(stud_x,.066)*mask_line(stud_z,.083)*resolve;
		float lens = mask_line(stud_x,.045)*mask_line(stud_z,.043)*socket;
		vec3 marker = mix(vec3(.50,.54,.58),vec3(.55,.28,.07),amber);
		ALBEDO = mix(ALBEDO,marker*(.42+.54*lens),socket);
		ROUGHNESS = mix(ROUGHNESS,.34,socket);
		NORMAL = normalize(NORMAL+frame[1]*(lens-stud_z*5.2)*socket*.23);
		// Integral-like coverage for the glass glint after the housing
		// becomes subpixel. Broadening samples without maintaining peak
		// intensity avoids a dotted-screen shimmer at highway speeds.
		float px = clamp(fwidth(x)*.68,.005,.34);
		float py = clamp(fwidth(station)*.64,.008,1.56);
		float optics = (1.0-smoothstep(.024,px+.048,stud_x))*(1.0-smoothstep(.033,py+.058,stud_z));
		optics *= .062/(.062+px*.26)*.082/(.082+py*.26);
		float source = .62;
		if (dot(rear_pose.zw,rear_pose.zw)>.5) {
			vec2 front = normalize(rear_pose.zw);
			vec2 to_stud = world_ground.xz-rear_pose.xy;
			float ahead = dot(to_stud,front);
			float spread = abs(dot(to_stud,vec2(-front.y,front.x)));
			source = .30+.70*smoothstep(.0,7.0,ahead)*(1.0-smoothstep(5.2,12.5,spread));
		}
		float return_gain = supply*source*(.43+.75*glancing)*(1.0-smoothstep(40.0,86.0,to_cam));
		bounce += mix(vec3(.77,.85,.90),vec3(.98,.58,.13),amber)*max(lens,optics)*return_gain;
	}
#endif
	EMISSION = bounce;
}

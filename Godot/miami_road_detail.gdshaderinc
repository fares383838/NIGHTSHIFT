// Forward+ dielectric asphalt: independent scales for the aggregate, wheel
// polishing, porosity, repaired longitudinal joins and frost/settlement cuts.
// All coordinates are authored route metres; no screen texture, depth read,
// animation, stochastic per-frame sampling or full-screen effect.
float ns_road_hash(vec2 p) {
	vec3 v = fract(vec3(mod(p,2048.0).xyx)*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float ns_road_noise(vec2 position) {
	vec2 cell = floor(position);
	vec2 blend = fract(position);
	blend *= blend*(3.0-2.0*blend);
	float lo = mix(ns_road_hash(cell),ns_road_hash(cell+vec2(1.,0.)),blend.x);
	float hi = mix(ns_road_hash(cell+vec2(0.,1.)),ns_road_hash(cell+1.0),blend.x);
	return mix(lo,hi,blend.y);
}

float ns_road_seal(float distance_m, float radius_m, float footprint_m) {
	float px = clamp(footprint_m*.48,.001,.35);
	// Subpixel attenuation prevents a thin crack from turning into a black
	// broad stripe at the chase camera's horizon, even with no temporal AA.
	float cover = radius_m/(radius_m+px*.57);
	return (1.0-smoothstep(radius_m*.46,radius_m+px,abs(distance_m)))*cover;
}

vec4 ns_road_weather(vec2 metres, float lane_x, float footprint_m) {
	float noise12 = ns_road_noise(metres*vec2(.284,.071)+vec2(5.2,7.3));
	float noise38 = ns_road_noise(metres*vec2(.063,.032)+vec2(9.2,14.1));
	float porosity = (noise12*.53+noise38*.47)-.5;

	float tyre_roll = mod(lane_x+1.75,3.5)-1.75;
	float drift = (noise12-.5)*.24;
	float tyre = abs(abs(tyre_roll-drift)-.71);
	float rubber = (1.0-smoothstep(.15,.43,tyre))*(.36+.64*noise38);
	float tail = 0.0;
	float shoulder = 0.0;
	if (footprint_m<.64) {
		float local_y = mod(metres.y,131072.);
		float row = floor(local_y/61.);
		float row_at = mod(local_y,61.0);
		float phase = ns_road_hash(vec2(row,17.4));
		float warp = ns_road_noise(vec2(metres.x*.55,row+3.1))-.5;
		float kink = ns_road_noise(vec2(metres.x*1.52,row+9.74))-.5;
		float transverse = row_at - mix(19.2,45.9,phase) - 2.78*warp - .27*kink;
		float reach = smoothstep(.30,.65,ns_road_noise(vec2(metres.x*.195,row+18.1)));
		float split = (1.0-smoothstep(.08,1.19,abs(metres.x-12.0*(phase-.27))))*
			smoothstep(.61,.74,phase);
		float fork = transverse-.17-.34*warp;
		float main_cut = ns_road_seal(transverse,.014,footprint_m)*reach*step(.22,phase);
		float branch_cut = ns_road_seal(fork,.010,footprint_m)*split*reach;
		float cell = floor((local_y+5.0)/23.4);
		float lane_index = floor((lane_x+1.75)/3.5);
		float seal_luck = ns_road_hash(vec2(cell,lane_index+27.1));
		float longitudinal = tyre_roll-drift*.53+.20*(seal_luck-.52);
		float end_fade = 1.0-smoothstep(3.50,7.50,abs(mod(local_y+5.0,23.4)-11.0));
		float longitudinal_cut = ns_road_seal(longitudinal,.012,footprint_m)*end_fade*
			smoothstep(.55,.74,seal_luck);
		tail = max(main_cut,max(branch_cut,longitudinal_cut));
		shoulder = ns_road_seal(transverse-.026,.023,footprint_m)*reach*step(.22,phase)*sign(-transverse);
	}
	return vec4(rubber,porosity,tail,shoulder);
}

vec4 ns_road_second_aggregate(vec2 metres, float footprint_m) {
	if (footprint_m>.44) { return vec4(.5,.5,.75,.50); }
	// Incommensurate orientation means a stone glint or paint chip cannot
	// repeat every tile of the baseline normal field.
	vec2 UV_geo = mat2(vec2(.838,.546),vec2(-.546,.838))*metres*.876;
	vec4 result = texture(surface_nrh, vec3(UV_geo+vec2(.19,.62),float(URBAN_ASPHALT)));
	result.rg = mix(result.rg,vec2(.5),smoothstep(.096,.442,footprint_m));
	return result;
}

float ns_road_paint_wear(float aggregate, float cement, float tyre, float seal, float footprint_m) {
	float scuffs = smoothstep(.08,.38,aggregate*.75+cement*.25);
	float fine = 1.0-(1.0-scuffs)*mix(.44,.67,tyre);
	float wear = fine*(1.0-.52*seal);
	return mix(wear,max(.91,wear),smoothstep(.085,.36,footprint_m));
}

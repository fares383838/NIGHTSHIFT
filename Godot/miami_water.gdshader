shader_type spatial;
render_mode specular_disabled;
#include "res://miami_coastal_surf.gdshaderinc"
#include "res://miami_horizon_filter.gdshaderinc"

uniform float daylight : hint_range(0.0,1.0) = 0.0;
uniform float twilight : hint_range(0.0,1.0) = 1.0;
uniform float nightfall : hint_range(0.0,1.0) = 0.0;
uniform float dawn_mix : hint_range(0.0,1.0) = 0.0;
uniform vec3 sun_dir = vec3(-.42,.104,-.902);
uniform vec3 moon_dir = vec3(.56,.34,.755);
uniform bool mobile = false;

varying vec3 world_surface;

void vertex() {
	// Keep the authored -3.8 m plane and exact bank contact. Apparent wave
	// lobes come from analytic slopes/specular, not displaced road geometry.
	world_surface = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

float stripe(vec3 reflected, vec3 light_dir, float wave, float rough, float wind_break) {
	float bearing = max(0.0,dot(normalize(reflected.xz+vec2(.0001)),normalize(light_dir.xz+vec2(.0001))));
	float elev_delta = abs(reflected.y-light_dir.y);
	float shallow = 1.0-smoothstep(.23,.82,light_dir.y);
	float main_lobe = pow(max(dot(reflected,light_dir),0.0),mix(51.0,29.0,rough));
	float forward_elongation = max(exp(-5.3*elev_delta),.095*shallow);
	float long_tail = pow(bearing,29.0)*forward_elongation*shallow;
	float small_glints = .21+.79*smoothstep(-.2,.96,wave+wind_break*.41);
	return main_lobe*(.46+.47*small_glints)+long_tail*.78*small_glints;
}

void fragment() {
	vec2 sea = world_surface.xz;
	float swell = atlantic_swell(sea,TIME);
	float drift = sin(dot(sea,vec2(.071,.064))-TIME*.39);
	float current = sin(dot(sea,vec2(-.212,.177))+TIME*.43 + swell*.74);
	float clumps = sin(dot(sea,vec2(.068,-.133))+TIME*.31+1.3*current);
	vec2 wind = vec2(dot(sea,vec2(.48,.83)),dot(sea,vec2(-.77,1.62)));
	vec2 pixel = fwidth(wind);
	vec2 aa = 1.0-smoothstep(vec2(.40),vec2(2.65),pixel);
	// Wind rows are distorted by curved, crossing patch fronts. Their
	// changing local amplitude keeps the sunglint from looking like evenly
	// drawn stripes but does not introduce frame-random noise or crawling.
	vec2 phase = vec2(1.46*swell+1.32*current+.84*clumps-TIME*1.56,
		1.90*swell-1.11*current+.88*drift+TIME*1.93);
	vec2 banks = vec2(.75+.25*clumps,.79+.21*current);
	vec2 waves = sin(wind+phase)*banks*aa;
	float fine = 0.0;
	float sparkle = 0.0;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	if (!mobile) {
		vec2 texture_wave = vec2(dot(sea,vec2(2.75,3.12)),dot(sea,vec2(-3.92,1.23)));
		vec2 detail_aa = 1.0-smoothstep(vec2(.48),vec2(2.09),fwidth(texture_wave));
		vec2 chip = sin(texture_wave+vec2(TIME*3.02, -TIME*2.52)+swell)*detail_aa;
		fine = dot(chip,vec2(.021,.018));
		sparkle = dot(chip,vec2(.43,.39));
	}
#endif
	float shape = .65*waves.x+.37*waves.y+.32*swell;
	vec3 slope = vec3(.048*waves.x-.037*waves.y+.44*fine+.019*swell,0.0,
		.058*waves.x+.071*waves.y+fine-.014*swell);
	vec3 normal_w = normalize(vec3(0.0,1.0,0.0)+slope);
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(slope,0.0)).xyz);

	vec3 view = normalize(CAMERA_POSITION_WORLD-world_surface);
	vec3 mirrored = reflect(-view,normal_w);
	vec3 sun = normalize(sun_dir);
	vec3 moon = normalize(moon_dir);
	float day = clamp(daylight,0.0,1.0);
	float night = clamp(nightfall,0.0,1.0);
	float dawn = clamp(dawn_mix,0.0,1.0);
	float dusk = clamp(twilight,0.0,1.0);
	float facing = clamp(dot(view,normal_w),0.0,1.0);
	float fresnel = .035+.965*pow(1.0-facing,4.2);
	float tops = clamp(.53+.33*shape,0.0,1.0);
	vec3 atlantic = mix(vec3(.018,.138,.176),vec3(.039,.30,.331),tops);
	vec3 shore_glass = mix(vec3(.031,.109,.147),vec3(.093,.195,.214),tops);
	vec3 dawn_glass = mix(vec3(.036,.097,.160),vec3(.103,.187,.246),tops);
	vec3 deep = mix(vec3(.014,.042,.078),vec3(.034,.091,.143),tops);
	vec3 water_pigment = mix(mix(mix(shore_glass,dawn_glass,dawn),atlantic,day),deep,night);
	ALBEDO = water_pigment*mix(1.0,.44,fresnel);
	ROUGHNESS = mix(.29,.42,night);
	METALLIC = .17*(1.0-day)*(1.0-night)*(1.0-dawn)*dusk;
	SPECULAR = .29;

	float toward = max(dot(mirrored,sun),0.0);
	float warmth = pow(toward,5.5);
	float zenith = smoothstep(.03,.76,clamp(mirrored.y,0.0,1.0));
	vec3 sky_reflect = mix(mix(vec3(.27,.151,.239)+vec3(.38,.158,.054)*warmth,vec3(.071,.113,.211),zenith),
		mix(vec3(.43,.60,.67),vec3(.061,.244,.444),zenith),day);
	sky_reflect = mix(sky_reflect,mix(vec3(.062,.105,.173),vec3(.034,.073,.132),zenith),night);
	float sun_boost = (1.0-night)*smoothstep(-.064,.07,sun.y);
	float solar_path = stripe(mirrored,sun,shape,mix(.52,.37,day),sparkle);
	float lunar_path = 0.0;
	if (night>.07) {
		lunar_path = stripe(mirrored,moon,shape,.58,sparkle)*smoothstep(.10,.91,night)*smoothstep(-.03,.10,moon.y);
	}
	vec3 sunlight = mix(mix(vec3(.95,.428,.121),vec3(.79,.378,.235),dawn),vec3(.86,.78,.58),day);
	vec3 moonlight = vec3(.228,.379,.568);
	float reflection_amount = .085+.48*fresnel;
	float crest = smoothstep(.71,1.20,shape+.12*sparkle) * .082 * (1.0-night*.64);
	EMISSION = reflection_amount*sky_reflect+sunlight*solar_path*sun_boost+moonlight*lunar_path;
	EMISSION += crest*mix(vec3(.13,.21,.23),vec3(.08,.118,.17),night);

	if (nightshift_miami_visual_range>0.0) {
		float depth = max(-VERTEX.z,0.0)/nightshift_miami_visual_range;
		// Blend the opaque sea into the same phase-dependent air as the
		// sky, before the final few percent are gently coverage-faded.
		float air_mix = smoothstep(.70,.976,depth);
		if (air_mix>.0) {
			vec3 horizon = ns_bay_horizon_air(-view,sun,moon,vec4(day,dusk,night,dawn));
			ALBEDO *= 1.0-air_mix;
			EMISSION = mix(EMISSION,horizon,air_mix);
			float closing = smoothstep(.921,.997,depth);
			if (closing>0.0 && ns_bay_dither(FRAGCOORD.xy)<closing) { discard; }
		}
	}
}

shader_type spatial;
// Wangan's own endless bay. Shade sky reflection analytically: the direct
// road lamp/sun and WorldEnvironment fog must not multiply the water red.
// The Miami and original finite-course water use their separate shaders.
render_mode unshaded, shadows_disabled, fog_disabled;

global uniform vec4 nightshift_sky_cycle;
global uniform vec3 nightshift_sky_sun;
global uniform vec3 nightshift_sky_moon;
global uniform vec3 nightshift_wangan_weather;
varying vec3 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

vec2 safe_dir(vec2 p) {
	return p * inversesqrt(max(dot(p,p),.0004));
}

vec3 to_srgb(vec3 c) {
	vec3 straight = max(c,vec3(0.0));
	vec3 lower = straight*12.92;
	vec3 upper = 1.055*pow(straight,vec3(1./2.4))-.055;
	return mix(lower,upper,step(vec3(.0031308),straight));
}

void fragment() {
	vec2 p = world_at.xz;
	vec3 eye_delta = CAMERA_POSITION_WORLD - world_at;
	vec3 eye = normalize(eye_delta);
	float dist = length(eye_delta.xz);
	float bank_haze = smoothstep(275.0,4510.0,dist);
	float fresnel = pow(1.-clamp(eye.y,.0,1.),3.25);
	float shine = mix(.29,1.0,fresnel);
	float day = clamp(nightshift_sky_cycle.x,0.,1.);
	float evening = clamp(nightshift_sky_cycle.y,0.,1.);
	float night = clamp(nightshift_sky_cycle.z,0.,1.);
	float dawn = clamp(nightshift_sky_cycle.w,0.,1.);
	float storm = clamp(nightshift_wangan_weather.x,0.,1.);
	float rain = clamp(nightshift_wangan_weather.y,0.,1.);
	float flash = clamp(nightshift_wangan_weather.z,0.,1.);
	float iron_sky = evening * (1.-.7*night);
	vec2 sun = safe_dir(nightshift_sky_sun.xz);
	vec2 moon = safe_dir(nightshift_sky_moon.xz);
	vec2 look = -safe_dir(eye.xz);
	float into_sun = max(dot(look,sun),0.);
	float into_moon = max(dot(look,moon),0.);

	// Interfering wind waves retain shape at tire level but fade before
	// they become subpixel. Broad swells remain visible from a viaduct.
	float t = TIME * (1.0+.26*rain);
	float swell_a = dot(p,vec2(.042,.061))+.45*t;
	float swell_b = dot(p,vec2(-.155,.076))-.74*t;
	float sway = sin(swell_a)*.37 + sin(swell_b)*.26;
	float phase_a = dot(p,vec2(.399,.257))+.88*t+sway;
	float phase_b = dot(p,vec2(-.246,.725))-1.02*t-sway*.70;
	float af = (1.-smoothstep(.24,1.45,max(fwidth(phase_a),fwidth(phase_b))))
		*(1.-smoothstep(122.,1050.,dist));
	float grain = sin(phase_a)*sin(phase_b)*af;
	float surf = sway*.52 + grain*.44;
	float crease = max(0.,sin(swell_b*.59+surf*1.6));
	float bright_edges = smoothstep(.49,.94,crease)*(.24+.76*af);
	vec2 slopes = vec2(cos(phase_a)*.025,cos(phase_b)*.034)*af;
	slopes += vec2(cos(swell_a),cos(swell_b))*.037;
	vec3 N = normalize(vec3(slopes.x,1.,slopes.y));

	// Night starts deep ink blue, not magenta. A cool air-light color toward
	// the horizon is part of the reflection, not a second unrelated fog.
	vec3 near_day = vec3(.033,.107,.145);
	vec3 near_twilight = vec3(.015,.036,.061);
	vec3 near_night = vec3(.0078,.0164,.0303);
	vec3 air_day = vec3(.126,.218,.268);
	vec3 air_twilight = vec3(.055,.078,.115);
	vec3 air_night = vec3(.021,.040,.070);
	vec3 base = mix(mix(near_twilight,near_day,day),near_night,night);
	vec3 distance_sky = mix(mix(air_twilight,air_day,day),air_night,night);
	vec3 tint = mix(base,distance_sky,bank_haze*mix(.68,.95,fresnel));
	tint *= 1.0+surf*.125*(1.-bank_haze*.83);
	tint += mix(vec3(.011,.026,.040),vec3(.039,.075,.091),day)
		*shine*bright_edges*(1.-bank_haze*.76)*(.53+.22*rain);

	float sun_height = max(nightshift_sky_sun.y,.025);
	float moon_height = max(nightshift_sky_moon.y,.025);
	vec3 sunlight = normalize(vec3(sun.x,sun_height,sun.y));
	vec3 moonlight = normalize(vec3(moon.x,moon_height,moon.y));
	float hsun = max(dot(N,normalize(eye+sunlight)),0.);
	float hmoon = max(dot(N,normalize(eye+moonlight)),0.);
	float broken_crest = smoothstep(.11,.84,.42+grain*.53+sway*.23);
	float sun_path = pow(into_sun,28.)*pow(hsun,42.)*mix(.21,1.,broken_crest);
	float moon_path = pow(into_moon,39.)*pow(hmoon,57.)*mix(.18,1.,broken_crest);
	vec3 sun_color = mix(vec3(.184,.226,.237),vec3(.172,.102,.056),iron_sky);
	tint += sun_color*sun_path*shine*clamp(day+iron_sky*.29+dawn*.08,0.,1.)*(1.-storm*.83);
	tint += vec3(.040,.077,.121)*moon_path*shine*night*(1.-storm*.72);
	// A trace of evening in the solar direction is enough. An entire red
	// ocean is never a twilight fallback, even in the compatibility renderer.
	tint += vec3(.026,.017,.024)*iron_sky*pow(into_sun,11.)*bank_haze*.60;
	tint *= mix(vec3(1.),vec3(.69,.78,.88),storm);
	tint += vec3(.040,.055,.083)*flash*(.62+.38*fresnel);
	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(tint) : tint;
}

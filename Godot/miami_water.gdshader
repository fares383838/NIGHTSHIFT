shader_type spatial;
render_mode specular_disabled;

uniform float daylight : hint_range(0.0,1.0) = 0.0;
uniform float twilight : hint_range(0.0,1.0) = 1.0;
uniform float nightfall : hint_range(0.0,1.0) = 0.0;
uniform float dawn_mix : hint_range(0.0,1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.42,0.104,-0.902);
uniform vec3 moon_dir = vec3(0.56,0.34,0.755);

varying vec3 world_surface;

void vertex() {
	world_surface = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

float light_path(vec3 reflected, vec3 light_dir, float wave, float width, float trail_floor) {
	// Noticeably directional along the coast, stretched toward the horizon
	// by wave slope; a nearly overhead light does not cause a horizon streak.
	float horizontal_norm = inversesqrt(max(.00001,dot(reflected.xz,reflected.xz)*dot(light_dir.xz,light_dir.xz)));
	float bearing = max(0.0,dot(reflected.xz,light_dir.xz)*horizontal_norm);
	float elevation = reflected.y-light_dir.y;
	float stretch = exp(-6.0*abs(elevation));
	float grazing = 1.0-smoothstep(.25,.94,light_dir.y);
	float direct = pow(max(dot(reflected,light_dir),0.0),31.0);
	float streak = pow(bearing,width)*max(stretch,trail_floor*grazing);
	return direct*.24+streak*(.065+.935*smoothstep(.24,1.26,wave));
}

void fragment() {
	vec2 sea = world_surface.xz;
	vec2 chop = vec2(dot(sea,vec2(.38,.61)),dot(sea,vec2(-.61,1.43)));
	vec2 fade = 1.0-smoothstep(vec2(.38),vec2(2.5),fwidth(chop));
	float swell = sin(dot(sea,vec2(.21,-.13))+TIME*.54);
	float shear = sin(dot(sea,vec2(.073,.052))-TIME*.38);
	vec2 two_waves = sin(chop+vec2(swell+TIME+.59*shear,2.2*swell+TIME*1.32-.46*shear))*fade;
	float wave = dot(two_waves,vec2(.75,.37))+.27*swell;
	vec3 normal_tilt = vec3(.047*two_waves.x-.035*two_waves.y,.0,.057*two_waves.x+.059*two_waves.y);
	vec3 world_normal = normalize(vec3(.0,1.0,.0)+normal_tilt);
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(normal_tilt,0.0)).xyz);

	vec3 look = normalize(CAMERA_POSITION_WORLD-world_surface);
	vec3 reflected = reflect(-look,world_normal);
	vec3 sun = normalize(sun_dir);
	vec3 moon = normalize(moon_dir);
	float day = clamp(daylight,0.0,1.0);
	float night = clamp(nightfall,0.0,1.0);
	float dawn = clamp(dawn_mix,0.0,1.0);
	float tau = clamp(twilight,0.0,1.0);
	float fresnel = pow(1.0-clamp(dot(look,world_normal),0.0,1.0),3.0);
	float crest = clamp(.5+.24*wave,0.0,1.0);
	vec3 daylight_sea = mix(vec3(.021,.196,.275),vec3(.030,.31,.369),crest);
	vec3 sunset_sea = mix(vec3(.045,.155,.22),vec3(.21,.15,.26),crest);
	vec3 dawn_sea = mix(vec3(.052,.126,.22),vec3(.151,.187,.30),crest);
	vec3 night_sea = mix(vec3(.028,.073,.15),vec3(.056,.136,.247),crest);
	vec3 dusk_sea = mix(sunset_sea,dawn_sea,dawn)*mix(vec3(.76,.88,1.0),vec3(1.0),tau);
	ALBEDO = mix(mix(dusk_sea,daylight_sea,day),night_sea,night);

	float sun_boost = (1.0-night)*smoothstep(-.065,.07,sun.y);
	float solar_path = light_path(reflected,sun,wave,mix(26.0,37.0,day),.13);
	float lunar_path = 0.0;
	if (night>.095) {
		lunar_path = light_path(reflected,moon,wave,36.0,.12)*smoothstep(.09,.83,night)*smoothstep(-.034,.10,moon.y);
	}
	vec3 solar = mix(mix(vec3(.66,.244,.118),vec3(.75,.355,.27),dawn),vec3(.94,.83,.57),day)*solar_path*sun_boost;
	vec3 lunar = vec3(.26,.46,.68)*lunar_path;
	// Tiny sky-tinted fallback sheen also works without SSR or probe support.
	vec3 horizon_ink = mix(mix(vec3(.034,.024,.052),vec3(.032,.077,.102),day),vec3(.048,.104,.192),night);
	EMISSION = horizon_ink*(.38+.62*fresnel)+solar+lunar;
	// The static sky probe is authored for sunset. Use analytic reflections
	// at the other phases so the retained probe cannot dye midday sea red.
	float dusk_probe = (1.0-day)*(1.0-night)*(1.0-dawn)*tau;
	METALLIC = .27*dusk_probe;
	ROUGHNESS = mix(.35,.29,night);
	SPECULAR = .34*dusk_probe;
}

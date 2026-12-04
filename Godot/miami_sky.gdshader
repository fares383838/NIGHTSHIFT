shader_type sky;

// Keep the live background and authored radiance probe separate. No TIME
// dependency: the existing 64px probe/checkpoint policy stays inexpensive.
uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
uniform float daylight : hint_range(0.0,1.0) = 0.0;
uniform float twilight : hint_range(0.0,1.0) = 1.0;
uniform float nightfall : hint_range(0.0,1.0) = 0.0;
uniform float dawn_mix : hint_range(0.0,1.0) = 0.0;
uniform vec3 sun_dir = vec3(-.42,.104,-.902);
uniform vec3 moon_dir = vec3(.56,.34,.755);
uniform bool use_global_cycle = false;
uniform bool mobile = false;
uniform bool sun_lens = false;
global uniform vec4 nightshift_sky_cycle;
global uniform vec3 nightshift_sky_sun;
global uniform vec3 nightshift_sky_moon;

vec3 star_hash(vec2 p) {
	vec3 q = fract(vec3(p.x,p.y,p.x) * vec3(.1031,.1030,.0973));
	q += dot(q,q.yxz+33.33);
	return fract((q.xxy+q.yzz)*q.zyx);
}

vec3 starfield(vec3 d, float blocked, float night, float moon_halo) {
	// Stable sky-space points (no scrolling or horizon seam); each sharp
	// sprite integrates its screen coverage before it reaches sub-pixel size.
	vec2 grid = d.xz*113.0/(abs(d.x)+abs(d.y)+abs(d.z));
	vec3 seed = star_hash(floor(grid));
	vec2 offset = fract(grid)-mix(vec2(.23),vec2(.77),seed.xy);
	float giant = smoothstep(.992,.9997,seed.z);
	float radius = .042 + .049*fract(seed.z*17.64) + .048*giant;
	float aa = clamp(.53*length(fwidth(grid)),.014,.23);
	float dot_star = 1.0-smoothstep(max(0.0,radius-aa),radius+aa,length(offset));
	float power = step(.885,seed.z)*dot_star*(.30+.54*seed.y+1.12*giant);
	power *= radius*radius/(radius*radius+aa*aa);
	float haze = smoothstep(.035,.28,d.y)*smoothstep(.20,.93,night);
	float milky = exp(-12.0*abs(dot(d,normalize(vec3(.48,.71,-.51)))));
	float clear = (1.0-.98*blocked)*(1.0-.84*moon_halo);
	vec3 star_tint = mix(vec3(.54,.77,1.0),vec3(1.0,.76,.53),seed.x);
	return (star_tint*power*1.72 + vec3(.007,.009,.017)*milky)*haze*clear;
}

vec3 air_palette(vec3 d, vec3 sun_v, vec3 moon_v, vec4 clock) {
	float h = max(0.0,d.y);
	float day = clock.x;
	float night = clock.z;
	float dawn = clock.w;
	float forward = max(0.0,dot(d,sun_v));
	float bearing = max(0.0,dot(normalize(d.xz+vec2(.0001)),normalize(sun_v.xz+vec2(.0001))));
	float low = 1.0-smoothstep(.02,.38,h);
	float upper = smoothstep(.04,.77,h);
	float orange = pow(bearing,3.8)*low;
	float aureole = pow(forward,39.0);

	// AgX-friendly palette: concentrated warmth toward the sun rather than
	// a pink filter across the entire sky; humid turquoise in the anti-sun.
	vec3 post_sunset = mix(vec3(.49,.34,.488),vec3(.091,.118,.332),upper);
	post_sunset += orange*mix(vec3(.88,.31,.043),vec3(.73,.34,.15),dawn)*(.58+.42*clock.y);
	post_sunset += vec3(.31,.09,.11)*sin(upper*PI)*pow(bearing,1.6);
	post_sunset = mix(post_sunset,vec3(.037,.045,.153),smoothstep(.45,1.0,h)*.48);
	vec3 morning = mix(vec3(.52,.46,.54),vec3(.08,.191,.43),upper);
	morning += orange*vec3(.85,.38,.16);
	vec3 warm = mix(post_sunset,morning,dawn*.78);
	vec3 noon = mix(vec3(.49,.745,.91),vec3(.044,.27,.68),upper);
	noon += vec3(.28,.29,.238)*aureole + vec3(.12,.19,.16)*low*low;
	vec3 night_air = mix(vec3(.036,.080,.15),vec3(.012,.030,.072),upper);
	float moonfall = pow(max(dot(d,moon_v),0.0),23.0);
	night_air += vec3(.020,.039,.072)*moonfall;
	night_air += vec3(.024,.016,.046)*low*low*(1.0-.65*bearing);
	vec3 base = mix(mix(warm,noon,day),night_air,night);
	float indigo = smoothstep(.20,.60,night)*(1.0-smoothstep(.78,.97,night));
	vec3 blue_hour = mix(vec3(.14,.20,.34),vec3(.031,.085,.224),upper);
	blue_hour += orange*vec3(.24,.073,.021);
	return mix(base,blue_hour,.67*indigo);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	bool live = use_global_cycle && !AT_CUBEMAP_PASS;
	vec4 clock = clamp(live ? nightshift_sky_cycle : vec4(daylight,twilight,nightfall,dawn_mix),vec4(0.0),vec4(1.0));
	vec3 sun_v = normalize(live ? nightshift_sky_sun : sun_dir);
	vec3 moon_v = normalize(live ? nightshift_sky_moon : moon_dir);
	vec3 air = air_palette(d,sun_v,moon_v,clock);
	float h = max(0.0,d.y);
	float day = clock.x;
	float night = clock.z;
	float dawn = clock.w;
	float sun_facing = max(0.0,dot(d,sun_v));
	float moon_facing = max(0.0,dot(d,moon_v));
	float aureole = pow(sun_facing,49.0);
	float lunar_halo = pow(moon_facing,36.0);
	if (AT_CUBEMAP_PASS) {
		// Static, low-frequency reflection/ambient content: no star/cirrus
		// details or hot disk fireflies reflected back into a game window.
		COLOR = air*.49 + vec3(.21,.14,.091)*aureole*(1.0-night) + vec3(.029,.053,.085)*lunar_halo*night;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		if (sun_lens && !mobile) {
			// Diffuse radiance from the full state, not the over-bright sun disk.
			COLOR = air*.68 + vec3(.22,.158,.121)*aureole*(1.0-night)
				+ vec3(.036,.054,.084)*lunar_halo*night;
		}
#endif
	} else {
		// Two sheets at different altitudes. The lower Atlantic cumulus has
		// billowy dense bases, lit edges and eroded detail; the higher cirrus
		// is thin horizontal ice. Both fade at the horizon, never flip there.
		mat2 wind = mat2(vec2(.849,.528),vec2(-.528,.849));
		vec2 view = wind*d.xz;
		vec2 p = view*vec2(.214,.262)/(.101+h) + vec2(.37,.154);
		vec2 warped = p + (texture(wisps,p*.62 + vec2(.17,.11)).gr-.5)*.24;
		vec2 coarse = texture(wisps,warped).rg;
		vec2 detail = texture(wisps,warped*3.35+vec2(.41,.19)).rg;
		float mass = dot(coarse,vec2(.48,.25)) + dot(detail,vec2(.18,.09));
		float erosion = 0.0;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		if (!mobile) {
			vec2 crumbs = texture(wisps,11.0*warped+vec2(.28,.20)).rg;
			float fine = texture(wisps,warped*24.0+vec2(.20,.47)).r;
			erosion = dot(crumbs-.5,vec2(.098,.072)) + .074*(fine-.5);
		}
#endif
		mass += erosion;
		vec2 sunray = normalize(mix(sun_v.xz,moon_v.xz,night*.67)+vec2(.0001));
		float light_fetch = texture(wisps,warped+.044*wind*sunray).r;
		float edge_lit = clamp(.47+(coarse.r-light_fetch)*5.45,0.0,1.0);
		float billow = smoothstep(.42,.64,mass);
		float cumulus = smoothstep(.475,.612,mass);
		cumulus *= smoothstep(.010,.081,h)*(1.0-.35*smoothstep(.55,.93,h));

		vec2 feather_uv = view*vec2(.275,.657)/(.48+h) + vec2(.05,.70);
		vec2 feather = texture(wisps,feather_uv).rg;
		float ice = dot(feather,vec2(.73,.27));
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		if (!mobile) {
			ice = .82*ice+.18*texture(wisps,feather_uv*vec2(2.07,5.93)+.177).g;
		}
#endif
		float cirrus = smoothstep(.48,.67,ice)*smoothstep(.083,.30,h);
		float rim = smoothstep(.45,.88,edge_lit)*(1.0-smoothstep(.56,.76,mass));
		float looking_toward_light = pow(sun_facing,2.1);
		vec3 cloud_warm = mix(vec3(.105,.080,.188),vec3(.89,.365,.255),edge_lit*.75);
		cloud_warm += (vec3(.39,.075,.132) + vec3(.72,.332,.078)*looking_toward_light)*rim;
		cloud_warm = mix(cloud_warm,vec3(.49,.35,.463)+vec3(.61,.24,.14)*rim,dawn*.52);
		vec3 cloud_day = mix(vec3(.30,.43,.57),vec3(1.19,1.27,1.32),smoothstep(.15,.83,edge_lit));
		cloud_day = mix(cloud_day,vec3(.29,.386,.501),billow*.27);
		vec3 cloud_night = mix(vec3(.022,.035,.067),vec3(.070,.115,.194),edge_lit*(.41+.59*lunar_halo));
		vec3 cloud = mix(mix(cloud_warm,cloud_day,day),cloud_night,night);
		vec3 ice_tint = mix(mix(vec3(.69,.34,.46)+vec3(.30,.16,.05)*looking_toward_light,
			vec3(.94,1.09,1.23),day),vec3(.055,.078,.135),night);
		air = mix(air,ice_tint,cirrus*mix(.56,.38,night));
		air = mix(air,cloud,cumulus*mix(.94,.77,night));

		float sun_visible = smoothstep(-.032,.04,sun_v.y)*(1.0-night);
		float sun_disk = smoothstep(.99969,.99995,sun_facing);
		float broad_glow = pow(sun_facing,11.5);
		vec3 sun_core = mix(mix(vec3(2.15,1.10,.36),vec3(2.10,1.30,.64),dawn),vec3(3.21,3.0,2.47),day);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		if (sun_lens && !mobile) {
			// Finite solar disc and a normalized forward-scattering phase.
			// Keep the glancing warmth near the sun, not as a screen tint.
			float delta = max(0.0,1.0-sun_facing);
			float aa = max(fwidth(sun_facing)*.64,.0000018);
			float physical_disc = 1.0-smoothstep(max(0.0,.000020-aa),.000020+aa,delta);
			float g = mix(.935,.89,day);
			float d0 = (1.0-g)*(1.0-g);
			float mie = pow(d0/(d0+2.0*g*delta),1.5);
			float transmit = (1.0-.90*cumulus)*(1.0-.19*cirrus);
			vec3 aureole_color = mix(vec3(.88,.315,.075),vec3(.42,.51,.63),day);
			air += sun_core*2.35*physical_disc*sun_visible*transmit;
			air += aureole_color*(.69*mie+.11*aureole)*sun_visible*(1.0-.76*cumulus);
			air += vec3(.161,.075,.025)*broad_glow*sun_visible*(1.0-day)*(1.0-.68*cumulus);
		} else
#endif
		{
			air += sun_core*sun_disk*sun_visible*(1.0-.91*cumulus-.15*cirrus);
			air += mix(vec3(.38,.132,.029),vec3(.16,.18,.17),day)*aureole*sun_visible*(1.0-.72*cumulus);
			air += vec3(.16,.065,.018)*broad_glow*sun_visible*(1.0-day)*(1.0-.66*cumulus);
		}

		float moon_visible = smoothstep(.20,.92,night)*smoothstep(-.01,.07,moon_v.y);
		float moon_disk = smoothstep(.99976,.99992,moon_facing);
		if (moon_disk>.0 && moon_visible>.0) {
			vec3 east = normalize(vec3(-moon_v.z,0.0,moon_v.x)+vec3(.00001,0.0,0.0));
			vec2 uv = vec2(dot(d,east),dot(d,cross(east,moon_v)))*58.0;
			float mares = .17*(1.0-smoothstep(.08,.48,length(uv-vec2(.28,-.22))));
			mares += .13*(1.0-smoothstep(.10,.39,length(uv+vec2(.30,-.27))));
			float phase = smoothstep(-.88,-.61,uv.x+.31*uv.y);
			air += vec3(.74,1.04,1.38)*moon_disk*moon_visible*(1.0-.88*cumulus-.20*cirrus)*(1.0-mares)*(.36+.64*phase);
		}
		if (night>.20) {
			float obscured = clamp(.88*cumulus+.54*cirrus,0.0,1.0);
			air += starfield(d,obscured,night,lunar_halo*moon_visible);
		}
		COLOR = max(air,vec3(0.0));
	}
}

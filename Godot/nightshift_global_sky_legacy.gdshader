shader_type sky;

uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
uniform float daylight : hint_range(0.0,1.0) = 0.0;
uniform float twilight : hint_range(0.0,1.0) = 1.0;
uniform float nightfall : hint_range(0.0,1.0) = 0.0;
uniform float dawn_mix : hint_range(0.0,1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.42,0.104,-0.902);
uniform vec3 moon_dir = vec3(0.56,0.34,0.755);
uniform bool use_global_cycle = false;
// Independent Wangan Sky resource.
uniform bool tokyo_canyon = false;
global uniform vec4 nightshift_sky_cycle;
global uniform vec3 nightshift_sky_sun;
global uniform vec3 nightshift_sky_moon;
global uniform vec3 nightshift_wangan_weather;

vec3 star_hash(vec2 p) {
	vec3 q = fract(vec3(p.x,p.y,p.x) * vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yxz+33.33);
	return fract((q.xxy+q.yzz)*q.zyx);
}

vec3 stars(vec3 d, float h, float obscured, float blue_hour, float moon_facing) {
	// The upper octahedral projection has no azimuth seam or polar pinch.
	vec2 grid = d.xz*82.0/(abs(d.x)+abs(d.y)+abs(d.z));
	vec3 seed = star_hash(floor(grid));
	vec2 offset = fract(grid)-mix(vec2(.26),vec2(.74),seed.xy);
	float radius = mix(.042,.114,seed.z);
	float aa = clamp(.54*length(fwidth(grid)),.014,.18);
	float dot_star = 1.0-smoothstep(max(0.0,radius-aa),radius+aa,length(offset));
	float scatter = mix(.29,1.0,smoothstep(.86,1.0,seed.z));
	float power = step(.847,seed.z)*dot_star*scatter*(radius*radius/(radius*radius+aa*aa));
	float visibility = smoothstep(.055,.32,h)*(1.0-obscured*.94)*(1.0-.65*moon_facing);
	visibility *= smoothstep(.29,.92,blue_hour);
	return mix(vec3(.50,.73,1.0),vec3(1.0,.82,.67),seed.x)*power*visibility*1.36;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	// Updating shader globals moves the visible sky without dirtying the
	// material (and its authored dusk radiance probe) every clock tick.
	bool live = use_global_cycle && !AT_CUBEMAP_PASS;
	vec4 clock = live ? nightshift_sky_cycle : vec4(daylight,twilight,nightfall,dawn_mix);
	vec3 sun_v = normalize(live ? nightshift_sky_sun : sun_dir);
	vec3 moon_v = normalize(live ? nightshift_sky_moon : moon_dir);
	float h = max(d.y,0.0);
	float sun_facing = max(dot(d,sun_v),0.0);
	float moon_facing = max(dot(d,moon_v),0.0);
	float warm = pow(sun_facing,2.6);
	float sun_haze = pow(sun_facing,62.0);
	float moon_haze = pow(moon_facing,36.0);
	float blue_hour = clamp(clock.z,0.0,1.0);
	float day = clamp(clock.x,0.0,1.0);
	float horizon = 1.0-smoothstep(.0,.53,h);
	float solar_twilight = clamp(clock.y,0.0,1.0);
	float sunrise = clamp(clock.w,0.0,1.0);

	// Keep the familiar pink/gold Miami sunset when only the defaults are used.
	vec3 dusk = mix(vec3(.83,.34,.49),vec3(1.90,.91,.38),warm);
	dusk = mix(dusk,mix(vec3(.69,.13,.41),vec3(1.83,.45,.42),warm),smoothstep(.01,.23,h));
	dusk = mix(dusk,vec3(.23,.09,.47),smoothstep(.15,.52,h));
	dusk = mix(dusk,vec3(.075,.035,.235),smoothstep(.45,.95,h));

	vec3 dawn = mix(vec3(.44,.45,.68),vec3(1.47,.72,.56),warm);
	dawn = mix(dawn,mix(vec3(.21,.32,.61),vec3(.91,.40,.45),warm),smoothstep(.013,.24,h));
	dawn = mix(dawn,vec3(.082,.18,.46),smoothstep(.145,.71,h));
	dawn += vec3(.24,.065,.067)*horizon*warm*warm;

	vec3 blue = mix(vec3(.16,.47,1.0),vec3(.027,.195,.69),smoothstep(.04,.92,h));
	blue += mix(vec3(.25,.36,.33),vec3(.48,.46,.39),warm)*horizon*horizon;
	blue += vec3(.22,.19,.12)*sun_haze;

	vec3 night = mix(vec3(.121,.211,.357),vec3(.045,.085,.173),smoothstep(.018,.79,h));
	night += vec3(.041,.060,.094)*moon_haze+vec3(.029,.012,.044)*warm*horizon*(1.0-blue_hour*.63);
	vec3 amber = mix(dusk,dawn,sunrise);
	amber = mix(amber*vec3(.78,.89,1.1),amber,solar_twilight);
	if (tokyo_canyon) {
		vec3 harbour_haze = mix(vec3(.092,.119,.182),vec3(.183,.137,.107),warm*.32);
		night = mix(vec3(.013,.023,.049),harbour_haze,horizon*horizon);
		night += vec3(.035,.045,.086)*moon_haze+vec3(.022,.030,.057)*pow(1.0-h,8.0);
		amber = mix(amber,vec3(.47,.31,.36),0.38 + h*.14);
		blue = mix(blue,vec3(.38,.51,.64),horizon*.33);
	}
	vec3 air = mix(mix(amber,blue,day),night,blue_hour);
	float cool_twilight = smoothstep(.16,.57,blue_hour)*(1.0-smoothstep(.72,1.0,blue_hour));
	vec3 indigo = mix(vec3(.19,.254,.49),vec3(.054,.14,.36),smoothstep(.025,.75,h));
	indigo += vec3(.32,.10,.045)*warm*horizon*horizon;
	air = mix(air,indigo,cool_twilight*.84);

	// The environment uses source-color ambient and refreshes the radiance map
	// at a fixed cadence. No TIME, stars, disks or texture taps in its capture.
	if (AT_CUBEMAP_PASS) {
		COLOR = air*.55 + vec3(.21,.141,.096)*sun_haze*(1.0-blue_hour)*(.45+.44*day);
		COLOR += vec3(.046,.065,.090)*moon_haze*blue_hour;
	} else {
		// Different altitude hue and lining for the same stable bank of wisps.
		vec2 uv = d.xz*vec2(.105,.16)/(.13+h);
		vec2 warp = texture(wisps,uv*.63).rg-.5;
		vec2 p = uv+warp*.28;
		p += .055*(texture(wisps,p*3.1).gr-.5);
		float mass = texture(wisps,p).r*.61+texture(wisps,2.85*p+.23).g*.24+texture(wisps,9.0*p).r*.10+texture(wisps,24.0*p).g*.05;
		float lighting = texture(wisps,p+.027*mix(sun_v.xz,moon_v.xz,blue_hour)).r;
		float edge = clamp(.48+6.0*(mass-lighting),0.0,1.0);
		float coverage = smoothstep(.425,.59,mass)*smoothstep(.001,.082,h);
		vec3 sunset_cloud = mix(vec3(.19,.085,.285),vec3(1.65,.56,.50),edge);
		sunset_cloud += vec3(.73,.32,.095)*warm*(1.0-smoothstep(.49,.68,mass));
		vec3 morning_cloud = mix(vec3(.24,.26,.41),vec3(1.36,.74,.72),edge);
		morning_cloud += vec3(.24,.094,.084)*warm;
		vec3 day_cloud = mix(vec3(.34,.48,.68),vec3(1.37,1.48,1.58),smoothstep(.2,.94,edge));
		vec3 night_cloud = mix(vec3(.066,.113,.201),vec3(.155,.233,.37),edge*(.52+.48*moon_haze));
		if (tokyo_canyon) {
			night_cloud = mix(vec3(.019,.028,.052),vec3(.097,.109,.161),edge*(.57+.43*moon_haze));
			night_cloud += vec3(.060,.028,.015)*horizon*horizon;
		}
		vec3 indigo_cloud = mix(vec3(.11,.155,.31),vec3(.46,.29,.48),edge*(.55+.45*warm));
		vec3 cloud = mix(mix(mix(sunset_cloud,morning_cloud,sunrise),day_cloud,day),night_cloud,blue_hour);
		cloud = mix(cloud,indigo_cloud,cool_twilight*.72);
		air = mix(air,cloud,coverage*mix(.86,.54,blue_hour));

		float sun_visible = smoothstep(-.032,.04,sun_v.y)*(1.0-blue_hour);
		float sun_disk = smoothstep(.99977,.99994,sun_facing);
		vec3 sun_glitter = mix(mix(vec3(1.48,.72,.29),vec3(1.56,1.02,.68),sunrise),vec3(3.0,2.79,2.24),day);
		air += sun_glitter * sun_disk * sun_visible * (1.0-.87*coverage);
		air += mix(vec3(.42,.18,.06),vec3(.31,.30,.23),day)*sun_haze*sun_visible*(1.0-.76*coverage);

		// Slightly stylized angular size, readable on a moving camera; craters
		// are analytic and evaluated only in the moon's tiny disc.
		float moon_visible = smoothstep(.15,.88,blue_hour)*smoothstep(-.01,.07,moon_v.y);
		float moon_disk = smoothstep(.99983,.99991,moon_facing);
		if (moon_disk > 0.0 && moon_visible > 0.0) {
			vec3 east = normalize(vec3(-moon_v.z,0.0,moon_v.x)+vec3(.00001,0.0,0.0));
			vec2 crater_uv = vec2(dot(d,east),dot(d,cross(east,moon_v)))*61.0;
			float mark = .12*(1.0-smoothstep(.10,.43,length(crater_uv-vec2(.22,-.13))));
			mark += .14*(1.0-smoothstep(.06,.30,length(crater_uv+vec2(.37,-.31))));
			float phase = smoothstep(-.89,-.62,crater_uv.x+.27*crater_uv.y);
			air += vec3(.87,1.17,1.56) * moon_disk * moon_visible * (1.0-.87*coverage) * (1.0-mark) * (.35+.65*phase);
		}
		if (blue_hour > .29 && h > .055) {
			float city_star_visibility = tokyo_canyon ? smoothstep(.16,.78,h)*.34 : 1.0;
			air += stars(d,h,coverage,blue_hour,moon_haze*moon_visible)*city_star_visibility;
		}
		COLOR = air;
	}
	if (live && nightshift_wangan_weather.x > .001) {
		float clouds = texture(wisps,d.xz*0.09/(.19+h)+vec2(.07,.01)).r;
		float cloud_roll = smoothstep(.18,.70,clouds);
		vec3 cover = mix(vec3(.096,.126,.177),vec3(.220,.255,.318),cloud_roll);
		cover *= mix(1.0,.38,blue_hour);
		COLOR = mix(COLOR,cover,nightshift_wangan_weather.x*(.72+.24*cloud_roll));
		COLOR += vec3(.29,.40,.65)*nightshift_wangan_weather.z*(.32+.68*cloud_roll);
	}

}

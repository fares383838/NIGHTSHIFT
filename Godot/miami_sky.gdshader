shader_type sky;
uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
uniform float nightfall : hint_range(0.,1.) = 0.;
uniform vec3 sunset_dir = vec3(-0.42,0.104,-0.902);
void sky(){
	vec3 d=normalize(EYEDIR);
	float h=max(d.y,0.);
	float sun=max(dot(d,normalize(sunset_dir)),0.);
	float warm=pow(sun,2.6);
	vec3 air=mix(vec3(.83,.34,.49),vec3(1.90,.91,.38),warm);
	air=mix(air,mix(vec3(.69,.13,.41),vec3(1.83,.45,.42),warm),smoothstep(.01,.23,h));
	air=mix(air,vec3(.23,.09,.47),smoothstep(.15,.52,h));
	air=mix(air,vec3(.075,.035,.235),smoothstep(.45,.95,h));
	vec2 uv=d.xz*vec2(.105,.16)/(.13+h);
	vec2 warp=texture(wisps,uv*.63).rg-.5;
	vec2 p=uv+warp*.28;
	p+=.055*(texture(wisps,p*3.1).gr-.5);
	float mass=texture(wisps,p).r*.61+texture(wisps,2.85*p+.23).g*.24+texture(wisps,9.*p).r*.10+texture(wisps,24.*p).g*.05;
	float light=texture(wisps,p+.027*sunset_dir.xz).r;
	float edge=clamp(.48+6.*(mass-light),0.,1.);
	float coverage=smoothstep(.425,.59,mass)*smoothstep(.001,.082,h);
	vec3 cloud=mix(vec3(.19,.085,.285),vec3(1.65,.56,.50),edge);
	cloud+=vec3(.73,.32,.095)*warm*(1.-smoothstep(.49,.68,mass));
	air=mix(air,cloud,coverage*.86);
	float haze=pow(sun,78.)*(1.-.76*coverage);
	COLOR=air+vec3(.42,.18,.06)*haze+vec3(1.48,.72,.29)*smoothstep(.99977,.99994,sun)*(1.-.87*coverage);
	if (nightfall>0.) {
		vec3 night=mix(vec3(.165,.105,.24),vec3(.018,.022,.075),smoothstep(.01,.63,h));
		night+=vec3(.11,.045,.065)*edge*coverage;
		COLOR=mix(COLOR,night,nightfall);
	}
	// The radiance map lights the scene without mirroring the full sky brightness.
	if (AT_CUBEMAP_PASS) {
		COLOR *= 0.55;
	}
}
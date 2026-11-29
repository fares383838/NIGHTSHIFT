shader_type sky;
uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
uniform vec3 sunset_dir = vec3(-0.28,0.075,-0.957);
void sky(){
	vec3 d=EYEDIR;
	float h=max(d.y,0.0);
	float facing=max(dot(d,normalize(sunset_dir)),0.0);
	vec3 horizon=mix(vec3(.62,.29,.52),vec3(1.65,.58,.29),pow(facing,3.0));
	vec3 air=mix(horizon,vec3(.86,.31,.56),smoothstep(.015,.16,h));
	air=mix(air,vec3(.25,.11,.44),smoothstep(.10,.45,h));
	air=mix(air,vec3(.055,.035,.19),smoothstep(.36,.95,h));
	vec2 uv=d.xz/max(.10,h+.06)*vec2(.085,.23);
	float n=texture(wisps,uv).r*.72+texture(wisps,uv*2.7+vec2(.17,.82)).g*.28;
	float cloud=smoothstep(.25,.68,n)*smoothstep(.015,.12,h);
	air=mix(air,mix(vec3(.42,.19,.47),vec3(1.55,.75,.67),n),cloud*.72);
	COLOR=air+vec3(2.2,1.05,.38)*smoothstep(.99984,.99996,facing)+vec3(.65,.19,.045)*pow(facing,100.);
}

shader_type sky;

uniform sampler2D veils : filter_linear_mipmap, repeat_enable;

float hash_star(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1057,.0973));
	v += dot(v,v.yzx+31.71);
	return fract((v.x+v.z)*v.y);
}

void sky() {
	vec3 d=EYEDIR;
	float elevation=asin(clamp(d.y,-1.,1.));
	float az=atan(d.x,-d.z);
	float skyline=exp(-abs(elevation+.045)*8.8);
	float neon_direction=.27+.73*pow(max(0.,dot(normalize(d.xz+vec2(.0001)),vec2(-.61,-.792))),2.6);
	vec3 air=mix(vec3(.006,.010,.030),vec3(.012,.026,.057),(1.0-smoothstep(-.14,.15,elevation)));
	air+=skyline*mix(vec3(.006,.025,.052),vec3(.083,.027,.077),neon_direction);
	vec2 cloud_at=vec2(az*.72+elevation*.31,elevation*2.85-az*.08);
	float cloud=texture(veils,cloud_at+vec2(.20,.33)).r*.75+texture(veils,cloud_at*2.18+vec2(.20,.10)).r*.25;
	float cloud_band=exp(-pow((elevation-.14)/.19,2.0));
	air += smoothstep(.5,.76,cloud)*cloud_band*vec3(.043,.024,.064)*neon_direction;
	vec2 cells=vec2(az*47.,elevation*67.);
	vec2 cell=floor(cells);
	float seed=hash_star(cell);
	vec2 star_center=vec2(.22+hash_star(cell+.71)*.55,.22+hash_star(cell+3.81)*.55);
	float star=(1.-smoothstep(.025,.135,length(fract(cells)-star_center)))*step(.961,seed);
	if (AT_CUBEMAP_PASS) {
		// Stable radiance for the car's stock paint; no per-frame probe refresh.
		COLOR=air+vec3(.024,.024,.038)+skyline*vec3(.018,.021,.036);
	} else {
		COLOR=air+star*smoothstep(.04,.40,elevation)*vec3(.43,.58,.82)*.32;
	}
}

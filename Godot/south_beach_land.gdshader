shader_type spatial;
// Legacy quay/paving bands are retained exactly around Ocean Drive. Only the
// seaward sand becomes the approved dry shelf and gentle tidal transition.
uniform sampler2D grains : repeat_enable, filter_linear_mipmap;
uniform float water_level = -3.8;
uniform float chapter_start = 0.0;
uniform float chapter_length = 1.0;
varying float elevation;

void vertex() { elevation = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }

void fragment() {
	float x = UV.x;
	float grit = texture(grains, UV * .41).r;
	vec3 tint = vec3(.73,.55,.34);
	if (x < -18.0) {
		float tide = smoothstep(22.,37.,-x);
		tint *= mix(1.,.52,tide);
		tint += .018*sin(UV.x*2.7+UV.y*.13+grit*3.);
		float swash = elevation+3.8-.20-.14*sin(UV.y*.27+TIME*.81)-.10*sin(UV.y*.69-TIME*.54);
		float foam = 1.-smoothstep(.035,.14,abs(swash));
		tint = mix(tint,vec3(.9,.76,.67),foam*smoothstep(.28,.66,grit));
	} else if (x < -14. || (x>19. && x<22.)) {
		tint = vec3(.10,.32,.28);
		float edge = min(abs(x+14.2),min(abs(x+17.8),abs(x-21.7)));
		tint = mix(tint,vec3(.8,.75,.57),1.-smoothstep(.045,.075,edge));
	} else if (x > 24. || (x > -10. && x < -6.)) {
		vec2 tile = UV / vec2(1.1,.55);
		tile.x += .5*mod(floor(tile.y),2.);
		vec2 seams = min(fract(tile),1.-fract(tile));
		vec2 aa = min(fwidth(tile),vec2(.4));
		vec2 joint = smoothstep(vec2(.022)-aa,vec2(.047)+aa,seams);
		float mortar = mix(joint.x*joint.y,.94,smoothstep(.12,.52,max(aa.x,aa.y)));
		tint = mix(vec3(.28,.25,.24),vec3(.6,.48,.43),mortar);
	} else if (x>20. || x < -10.) {
		tint = vec3(.25,.28,.135);
	}
	ALBEDO = tint*(.87+.22*grit);
	ROUGHNESS = mix(.83,.38,smoothstep(24.,38.,-x));

	float at = chapter_start + UV.y;
	float mix_to_beach = smoothstep(0.0,60.0,min(at,chapter_length-at))
		* (1.0-smoothstep(-20.0,-18.7,x));
	if (mix_to_beach > 0.0) {
		vec2 s = vec2(x,at);
		vec3 dry = vec3(.73,.55,.34);
		float salt = texture(grains,s*vec2(.37,.31)).r;
		float fine = texture(grains,s*vec2(5.3,4.7)).r;
		float ripples = sin(x*2.7+.85*sin(at*.37)+salt*2.2);
		float mist = smoothstep(.24,1.50,elevation-water_level);
		float swash = elevation-water_level-.10-.075*sin(at*.25+TIME*.65)-.055*sin(at*.63-TIME*.48);
		float foam = (1.-smoothstep(.024,.102,abs(swash)))*smoothstep(.24,.56,salt);
		vec3 wet = vec3(.37,.27,.20);
		vec3 tone = mix(wet,dry,mist);
		float footprint = clamp(fwidth(x),0.,1.);
		tone *= .91+.14*salt+(.075*fine+.018*ripples)*(1.-footprint);
		vec3 beach = mix(tone,vec3(.86,.74,.62),foam*.85);
		ALBEDO = mix(ALBEDO,beach,mix_to_beach);
		ROUGHNESS = mix(ROUGHNESS,mix(.36,.88,mist),mix_to_beach);
		SPECULAR = mix(.5,mix(.39,.21,mist),mix_to_beach);
	}
}

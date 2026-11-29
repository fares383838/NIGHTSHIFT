shader_type spatial;
uniform sampler2D grains:repeat_enable,filter_linear_mipmap;
varying float elevation;
void vertex(){elevation=(MODEL_MATRIX*vec4(VERTEX,1.)).y;}
void fragment(){
	float x=UV.x;
	float grit=texture(grains,UV*.41).r;
	vec3 tint=vec3(.73,.55,.34);
	if(x < -18.) {
		float tide=smoothstep(22.,37.,-x);
		tint*=mix(1.,.52,tide);
		tint+=.018*sin(UV.x*2.7+UV.y*.13+grit*3.);
		float swash=elevation+3.8-.20-.14*sin(UV.y*.27+TIME*.81)-.10*sin(UV.y*.69-TIME*.54);
		float foam=1.-smoothstep(.035,.14,abs(swash));
		tint=mix(tint,vec3(.9,.76,.67),foam*smoothstep(.28,.66,grit));
	} else if(x < -14. || (x>19. && x<22.)){
		tint=vec3(.10,.32,.28);
		float edge=min(abs(x+14.2),min(abs(x+17.8),abs(x-21.7)));
		tint=mix(tint,vec3(.8,.75,.57),1.-smoothstep(.045,.075,edge));
	} else if(x > 24. || (x > -10. && x < -6.)){
		vec2 tile=UV/vec2(1.1,.55);
		tile.x+=.5*mod(floor(tile.y),2.);
		vec2 seams=min(fract(tile),1.-fract(tile));
		vec2 aa=min(fwidth(tile),vec2(.4));
		vec2 joint=smoothstep(vec2(.022)-aa,vec2(.047)+aa,seams);
		float mortar=mix(joint.x*joint.y,.94,smoothstep(.12,.52,max(aa.x,aa.y)));
		tint=mix(vec3(.28,.25,.24),vec3(.6,.48,.43),mortar);
	} else if(x>20. || x < -10.){
		tint=vec3(.25,.28,.135);
	}
	ALBEDO=tint*(.87+.22*grit);
	ROUGHNESS=mix(.83,.38,smoothstep(24.,38.,-x));
}

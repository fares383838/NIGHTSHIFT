shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// The same charcoal in both color spaces: encoded in GLES3, linear in RD.
uniform vec4 asphalt_charcoal : source_color = vec4(.250, .257, .284, 1.0);
instance uniform float entry_extra = 0.0;
instance uniform float exit_extra = 0.0;
// (fixture station in period; 0=open air, 1=bridge, 2=tunnel).
// A negative station denotes fixed coastal lamps rather than the city kit.
instance uniform vec2 lamp_context = vec2(-1.0, 0.0);
float stripe(float x,float center,float width){
	float aa=max(fwidth(x),.005);
	return 1.-smoothstep(width-aa,width+aa,abs(x-center));
}
void fragment(){
	float extra=mix(entry_extra,exit_extra,smoothstep(0.,260.,UV.y));
	float x=mix(-6.15-extra,19.55,UV.x);
	float a=texture(grain,vec2(x,UV.y)*.32).r;
	float d=mod(UV.y,13.);
	float dash=smoothstep(.05,.15,d)*(1.-smoothstep(3.1,3.22,d));
	float lane=0.;
	for(int i=0;i<2;i++){
		float c=float(i)*13.4;
		lane+=dash*(stripe(x,c-1.85,.065)+stripe(x,c+1.85,.065));
	}
	lane+=dash*(stripe(x,-5.25,.065)*smoothstep(.5,2.5,extra)+stripe(x,-8.75,.065)*smoothstep(4.,6.,extra));
	float white=max(lane,max(stripe(x,-5.65-extra,.085),stripe(x,19.05,.085)));
	float yellow=max(stripe(x,5.65,.09),stripe(x,7.75,.09));
	ALBEDO=mix(mix(asphalt_charcoal.rgb*(0.72+a),vec3(.76,.73,.69),clamp(white,0.,1.)),vec3(.92,.54,.08),yellow);
	float patch=smoothstep(.31,.65,texture(grain,vec2(x,UV.y)*vec2(.055,.022)).r);
	float paint=max(white,yellow);
	ROUGHNESS=mix(.61+a*.18,.33+.13*a,patch)*mix(1.,.90,paint);
	SPECULAR=.32;
	ALBEDO*=1.-.18*patch;
	float safety = lamp_context.y;
	float night = decorative_lighting();
	float supply = max(night, step(0.5,safety) * 0.66);
	if (supply > 0.001) {
		float pool = 0.0;
		vec3 tint = vec3(.20,.096,.043);
		if (safety > 1.5) {
			// Full-width vaults have a cool diffuse floor and two downward banks.
			float dz = mod(UV.y, 10.0) - 5.0;
			pool = .38 + lamp_falloff(vec2(x + 4.0, dz), vec2(8.7, 7.5)) * .64
				+ lamp_falloff(vec2(x - 17.0, dz), vec2(8.7, 7.5)) * .64;
			tint = vec3(.13,.16,.21);
		} else {
			float coastal = 1.0 - step(0.0,lamp_context.x);
			float pitch = mix(50.0,60.0,coastal);
			float phase = mix(lamp_context.x, 15.0, coastal);
			float dz = mod(UV.y - phase + pitch*.5, pitch) - pitch*.5;
			pool = lamp_falloff(vec2(x - mix(3.0,2.7,coastal), dz), vec2(5.2,14.0))
				+ lamp_falloff(vec2(x - mix(10.4,10.7,coastal), dz), vec2(5.2,14.0));
		}
		// Paint stays in ALBEDO all day; only the baked night return fades.
		EMISSION = (tint * pool * mix(.65,1.0,patch) + ALBEDO * min(paint,1.0) * .058) * supply;
	}
	vec2 slope=vec2(dFdx(a),dFdy(a));
	NORMAL=normalize(NORMAL+vec3(clamp(slope,vec2(-.16),vec2(.16))*.30,0.));
}

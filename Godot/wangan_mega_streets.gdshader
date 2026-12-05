shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://nightshift_scene_lighting.gdshaderinc"
uniform sampler2D finish_grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D concourse_ink : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D parking_sign : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D frontage_atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
global uniform vec3 nightshift_wangan_weather;
varying vec3 world_p;
varying vec4 tags;
varying vec3 pigment;
void vertex() {
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	tags=CUSTOM0;
	pigment=COLOR.rgb;
}
void fragment() {
	float night=decorative_lighting();
	float rain=clamp(nightshift_wangan_weather.y,0.,1.);
	vec3 ink=pigment;
	if (OUTPUT_IS_SRGB) { ink=pow(max(ink,vec3(.0001)),vec3(.4545)); }
	float mode=tags.x;
	ALBEDO=ink;
	METALLIC=.075;
	ROUGHNESS=.79;
	SPECULAR=.30;
	EMISSION=ink*.023;
	if (mode>13.5) {
		// 35 mm tactile cobbles with derivative-filtering for high speed.
		vec2 m=world_p.xz*28.5;
		vec2 d=fract(m)-.5;
		float dist=length(d);
		float res=1.-smoothstep(.26,.64,max(fwidth(m.x),fwidth(m.y)));
		float stud=(1.-smoothstep(.23,.36,dist))*res;
		float soft=clamp((d.x+d.y)*1.3,-.25,.25);
		ALBEDO=ink*mix(.87,1.08+soft,stud)*(1.-rain*.18);
		ROUGHNESS=mix(.85,.51,rain);
		SPECULAR=.34;
	} else if (mode>12.5) {
		// A traffic lens remains dark when inactive. No emitter node.
		float r=length(UV-.5)*2.;
		float lens=1.-smoothstep(.89,.99,r);
		float ridges=sin(UV.y*102.)*.075;
		float active_lens=step(.49,tags.y);
		ALBEDO=mix(vec3(.015,.020,.023),ink*(.16+.30*active_lens+ridges),lens);
		ROUGHNESS=.42;
		EMISSION=ink*lens*active_lens*(.84+night*1.52)*(1.-r*.26);
	} else if (mode>11.5) {
		// Galvanised drainage grates, serrated safety treads and cast
		// channels. Match local steel rather than a black painted quad.
		float rep=tags.y<.3 ? 9. : (tags.y<.7 ? 27. : 31.);
		float phase=UV.y*rep;
		float width=max(fwidth(phase),.045);
		float groove=(1.-smoothstep(.11,.13+width,abs(fract(phase)-.5)))*(1.-smoothstep(.30,.85,width));
		float edge=1.-smoothstep(.0,.11,min(UV.x,1.-UV.x));
		float speck=texture(finish_grain,world_p.xz*2.35).r;
		ALBEDO=ink*(.81+.24*speck)*(1.-groove*(1.-edge)*.52)*(1.-rain*.22);
		METALLIC=.28;
		ROUGHNESS=mix(.69,.33,rain);
		SPECULAR=.47;
	} else if (mode>10.5) {
		float face=floor(tags.y*15.+.5);
		vec2 sub=vec2(mod(face,4.),floor(face*.25));
		vec3 plate=texture(frontage_atlas,(sub+mix(vec2(.012),vec2(.988),UV))*.25).rgb;
		float luminance=dot(plate,vec3(.2126,.7152,.0722));
		float internal_backlight=1.-step(2.5,face);
		float advert=1.-step(6.5,face);
		ALBEDO=plate*mix(.73,.61,internal_backlight);
		ROUGHNESS=.46;
		SPECULAR=.28;
		EMISSION=plate*(.035+advert*(.16+.71*night)*smoothstep(.03,.33,luminance)+internal_backlight*.27);
	} else if (mode>9.5) {
		float face=floor(tags.y*3.+.5);
		vec2 sub=vec2(mod(face,2.),floor(face*.5));
		vec3 plate=texture(concourse_ink,(sub+mix(vec2(.003),vec2(.997),UV))*.5).rgb;
		ALBEDO=plate*.64; ROUGHNESS=.39; EMISSION=plate*(.16+1.1*night);
	} else if (mode>8.5) {
		vec2 m=world_p.xz;float grain=texture(finish_grain,m*.79).r;
		vec2 grid=m/vec2(.64,1.15);grid.y+=floor(grid.x)*.5;
		vec2 joint=abs(fract(grid+.5)-.5)/max(fwidth(grid),vec2(.001));
		float seam=1.-smoothstep(.15,.80,min(joint.x,joint.y));
		float pores=texture(finish_grain,m*4.1).r;
		float moist=rain*(.38+.53*grain);
		ALBEDO=ink*(.71+.28*grain+.13*pores)*(1.-.17*seam)*(1.-.33*moist);
		ROUGHNESS=mix(.72+.13*grain,.47,moist);SPECULAR=.36+.14*moist;
		NORMAL=normalize(NORMAL + vec3(-dFdx(pores),dFdy(pores),0.)*(.105-.03*rain));
		EMISSION=ALBEDO*(.026+.037*night);
	} else if (mode>7.5 && mode<8.5) {
		vec3 plate=texture(parking_sign,UV).rgb;
		ALBEDO=plate;
		ROUGHNESS=.54;
		EMISSION=plate*(.11+.62*night);
	} else if (mode>6.5 && mode<7.5) {
		vec2 m=world_p.xz;
		float grain=texture(finish_grain,m*.47).r;
		float fine=texture(finish_grain,m*3.71).r;
		float pit=sin(m.x*.51+m.y*.17)*sin(m.y*.28-m.x*.213);
		float film=rain*smoothstep(.15,.83,grain*.71+.31*pit+.18);
		ALBEDO=ink*(.84+.073*pit+.30*grain+.13*fine)*(1.-.38*film);
		ROUGHNESS=mix(clamp(.65+.13*grain+.07*pit,.58,.84),.21,film);
		SPECULAR=.33+.24*film;
		NORMAL=normalize(NORMAL + vec3(-dFdx(fine),dFdy(fine),0.)*(.15-.09*film));
		if (film>.03) { CLEARCOAT=.37*film; CLEARCOAT_ROUGHNESS=.23; }
		EMISSION=ALBEDO*(.075+.16*night);
	} else if (mode>3.5 && mode<4.5) {
		ALBEDO=ink*.83;
		ROUGHNESS=.43;
		EMISSION=ink*(.08+.34*night);
	} else if (mode>1.5 && mode<2.5) {
		ALBEDO=ink*.46;
		ROUGHNESS=.33;
		EMISSION=ink*(.28+night*1.35);
	} else if (mode>.5 && mode<1.5) {
		float fresnel=pow(1.-max(dot(NORMAL,VIEW),0.),4.);
		ALBEDO=ink*(.67+.34*fresnel);
		METALLIC=.25;
		ROUGHNESS=.29;
		SPECULAR=.46;
		EMISSION=ink*(.06+.20*fresnel);
	} else if (mode>4.5 && mode<5.5) {
		METALLIC=.27;
		ROUGHNESS=.26+.12*tags.y;
		SPECULAR=.53;
	}
}

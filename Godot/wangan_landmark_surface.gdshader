shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://nightshift_surface_filter.gdshaderinc"

uniform vec4 finish_color : source_color = vec4(.68,.70,.65,1.0);
uniform int architecture_finish = 0;
uniform sampler2D finish_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec2 metres = UV / .32;
	vec2 px = fwidth(metres);
	float grain = texture(finish_grain,metres*vec2(.48,.58)).r;
	float tint = .91+.091*sin(metres.y*.45+metres.x*.19)+.13*grain;
	float joint = 0.0;
	vec3 bounce = vec3(0.0);
	vec3 material = finish_color.rgb;
	float rough = .76;
	float sheen = .24;
	vec3 fill = vec3(.022,.028,.034);
	if (architecture_finish == 3) {
		// Actual baked duct face: a guarded five-vane rotor inside a
		// separately modeled metal duct. One opaque surface, no Node3D
		// count, physics updates, illuminated billboards or screen copy.
		vec2 p = (UV-.5)*2.0;
		float radius = length(p);
		float angular = atan(p.y,p.x);
		float turn = angular*5.0 + 2.8*radius - TIME*13.0;
		float sampling = max(fwidth(p.x),fwidth(p.y));
		float resolve = 1.0-smoothstep(.03,.23,sampling);
		float chord = smoothstep(.15,.55,cos(turn))*smoothstep(.15,.27,radius)*(1.-smoothstep(.74,.97,radius));
		chord = mix(.24,chord,resolve);
		float axle = 1.-smoothstep(.15,.23,radius);
		float rim = smoothstep(.76,.88,radius);
		float highlights = .5+.5*dot(normalize(p+vec2(.0001,.0)),vec2(-.49,.87));
		material*=.15 + .35*chord + .31*axle + rim*(.20+.05*highlights);
		tint = .92;
		rough = .62;
		sheen = .36;
		fill = vec3(.064,.090,.120);
	} else if (architecture_finish == 1) {
		// Finely grouted ceramic splashcourse, warm under the overhead
		// sodium strips. Footprint-integrated seams still read at a distance.
		// 42 × 20 cm glazed subway tile separates near-field glints
		// from the slower 1.8 metre concrete expansion-joint rhythm.
		// Filter coverage analytically to avoid bands swimming at speed.
		float course = floor(metres.x/.204);
		float shifted = metres.y+.204*mod(course,2.0);
		float fine = max(ns_surface_repeat(shifted,px.y,.412,.202,.210),
			ns_surface_repeat(metres.x,px.x,.204,.099,.105));
		float structure=ns_surface_repeat(metres.y,px.y,1.84,.904,.936);
		joint=max(.54*fine,structure*.85);
		vec2 cell=floor(vec2(shifted/.412,metres.x/.204));
		float tint_delta=fract((cell.x*.31+cell.y*.17)*(.32+fract(cell.y*.65)));
		float resolve=1.-smoothstep(.06,.32,max(px.x,px.y));
		tint*=1.+(tint_delta-.5)*.11*resolve;
		// Vitrified deep-denim plinth, double glazed cobalt coursing,
		// beveled grout and a warm ivory upper wall - not a uniform
		// paint fill or screen-space luminance effect.
		float plinth = 1.-smoothstep(1.03,1.12,metres.x);
		float ribbon = smoothstep(1.82,1.87,metres.x)*(1.-smoothstep(2.045,2.10,metres.x));
		float thin = smoothstep(2.16,2.18,metres.x)*(1.-smoothstep(2.22,2.24,metres.x));
		float bay=1.0-smoothstep(.15,4.90,abs(mod(metres.y+1.6,10.0)-5.0));
		float bank=smoothstep(.25,.82,.5+.5*cos((metres.y-12.0)*.1047198));
		vec3 lamp = mix(vec3(.09,.62,1.0),vec3(1.0,.40,.08),bank);
		vec3 glaze = mix(vec3(.79,.88,.92),vec3(.99,.88,.69),bank*.49);
		glaze = mix(glaze,vec3(.22,.31,.38),plinth);
		glaze = mix(glaze,vec3(.095,.38,.45),max(ribbon,thin*.8));
		material *= glaze;
		float shoulder = smoothstep(1.05,3.8,metres.x);
		float wash=.24+.76*bay*(.27+.73*shoulder);
		// Graze on tile ridges brightens along the lamp banks rather
		// than giving every wall panel the same brightness.
		float facing=clamp(dot(NORMAL,VIEW),0.,1.);
		float graze=(1.-facing)*(1.-facing);
		bounce=lamp*wash*(.093+.154*graze)*(1.-joint*.79)*(1.-plinth*.72);
		bounce+=lamp*graze*shoulder*bay*.070;
		float exit_band=1.-smoothstep(.0,.68,abs(metres.x-1.59));
		bounce+=lamp*exit_band*(.017+.045*bay);
		fill+=lamp*.048*wash;
		rough=mix(.32+.094*grain,.78,joint);
		sheen=.51;
	} else if (architecture_finish == 2) {
		// Low-reflectance ventilated soffit and utilities, with enough
		// baked lamp bounce to keep mobile tunnels readable.
		joint=ns_surface_repeat(metres.y,px.y,3.8,1.882,1.918);
		float pool=1.0-smoothstep(.9,4.76,abs(mod(metres.y+1.6,10.)-5.0));
		float warm=.5+.5*cos((metres.y-12.0)*.1047198);
		fill+=mix(vec3(.025,.046,.069),vec3(.059,.034,.019),warm)*pool+vec3(.011,.019,.031);
		float sidebeam=min(abs(metres.x+4.32),abs(metres.x-17.70));
		float can=1.-smoothstep(.18,5.15,sidebeam);
		float scatter=.23+.77*pool;
		bounce=mix(vec3(.055,.46,.88),vec3(.92,.34,.062),smoothstep(.25,.82,warm))*.21*can*scatter;
		bounce+=vec3(.017,.030,.044)*scatter*can;
		rough=.85;
		sheen=.24;
	} else {
		// Teal-grey perforated sound wall beside the elevated deck.
		float seam=ns_surface_repeat(metres.y,px.y,4.0,1.967,2.033);
		float rib=ns_surface_repeat(metres.x,px.x,.56,.272,.288);
		joint=max(seam,rib*.62);
		float facing=pow(1.0-max(dot(NORMAL,VIEW),0.0),2.6);
		material*=1.+.17*facing;
		fill+=vec3(.016,.043,.051)*facing;
		rough=.49+.10*grain;
		sheen=.44;
	}
	ALBEDO=material*tint*(1.-joint*.41);
	ROUGHNESS=rough;
	METALLIC=architecture_finish==0 ? .14 : .02;
	SPECULAR=sheen;
	EMISSION=ALBEDO*fill*mix(.81,1.58,decorative_lighting())+bounce;
}

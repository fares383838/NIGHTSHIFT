shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://nightshift_surface_filter.gdshaderinc"
global uniform vec4 nightshift_sky_cycle;
global uniform vec3 nightshift_sky_sun;
varying vec4 tint_kind;
varying vec3 local_point;
varying vec3 local_normal;
varying vec2 block;
float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void vertex() {
	tint_kind=COLOR;
	local_point=VERTEX;
	local_normal=NORMAL;
	block=floor(MODEL_MATRIX[3].xz*vec2(.17,.13));
}
void fragment() {
	float night=decorative_lighting();
	vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float a=atan(ray.x,ray.z);
	float sky_mix=smoothstep(-.075,.33,ray.y);
	float sun_fall=smoothstep(.70,1.0,dot(normalize(nightshift_sky_sun),ray));
	float sunset=nightshift_sky_cycle.y;
	float day=nightshift_sky_cycle.x;
	vec3 skyline_day=mix(vec3(.085,.18,.27),vec3(.31,.60,.83),sky_mix);
	vec3 skyline_dusk=mix(vec3(.18,.13,.22),vec3(.37,.31,.52),sky_mix);
	skyline_dusk+=vec3(.64,.26,.115)*sun_fall;
	vec3 skyline_night=mix(vec3(.016,.022,.053),vec3(.055,.108,.20),sky_mix);
	vec3 scene_reflection=mix(mix(skyline_night,skyline_dusk,sunset),skyline_day,day);
	float row_cut=.035+.027*sin(a*22.)+.022*sin(a*9.0);
	float skyline=1.0-smoothstep(row_cut,row_cut+.085,ray.y+local_point.y*.0018);
	float neon_strip=pow(.5+.5*cos(a*17.+2.),20.0)*skyline;
	scene_reflection=mix(scene_reflection,scene_reflection*.49,skyline*.60);
	scene_reflection+=neon_strip*night*vec3(.075,.023,.072);
	float lobby=step(.73,tint_kind.a);
	vec2 grid=UV/vec2(mix(1.70,2.55,lobby),mix(3.12,3.8,lobby));
	vec2 window_id=floor(grid);
	vec2 window_uv=fract(grid);
	// Derivatives must be taken before fract(): cell boundaries are not a
	// large pixel. Filter horizontal and vertical features independently.
	vec2 grid_pixel=max(fwidth(grid),vec2(.006));
	float mullion=ns_surface_repeat(grid.x,grid_pixel.x,1.,.030,.970);
	float sill=ns_surface_repeat(grid.y,grid_pixel.y,1.,.060,.940);
	float room_detail=1.0-smoothstep(.22,1.14,max(grid_pixel.x,grid_pixel.y));
	float wall=(1.0-step(.65,abs(local_normal.y)));
	float pane=mullion*sill*wall;
	float occupied=hash12(window_id+block*2.7+floor(local_point.z*.19));
	float meeting=hash12(window_id*.83+block+21.4);
	float lit=step(mix(.68,.24,lobby),occupied);
	float trim=1.0-0.45*step(.81,fract(window_uv.y*1.12+.05))*step(.6,meeting);
	vec3 lamp=mix(vec3(.62,.85,1.),vec3(1.,.52,.23),step(.43,meeting));
	float fresnel=pow(1.0-max(0.0,dot(normalize(NORMAL),normalize(VIEW))),3.);
	vec3 glass=mix(tint_kind.rgb*.72,scene_reflection,.42+.40*fresnel);
	glass*=.80+.20*mix(.50,meeting,room_detail);
	vec3 facade=mix(tint_kind.rgb*.30,glass,pane);
	float day_reflection = max(day,.56*sunset);
	vec3 ambient_reflection = (scene_reflection*.72 + tint_kind.rgb*.42)
		* (.10 + day_reflection*mix(.30,.44,lobby) + .13*fresnel);
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(facade,vec3(.0001)),vec3(.4545)) : facade;
	METALLIC=mix(.28,.60,pane);
	ROUGHNESS=mix(.53,.25+.10*mix(.50,occupied,room_detail)+.07*(1.0-room_detail),pane);
	SPECULAR=.48;
	vec3 average_lamp=mix(vec3(.62,.85,1.),vec3(1.,.52,.23),.57)*mix(.32,.76,lobby)*.955;
	vec3 room_lamp=mix(average_lamp,lamp*lit*trim,room_detail);
	EMISSION=ambient_reflection*pane+room_lamp*night*pane*mix(.56,1.08,lobby);
	// The horizontal pool top shares this material and draw batch. It
	// reads as moving, shallow water rather than a black roof cut-out.
	if (tint_kind.a < .24) {
		float a_wave=UV.x*3.1+UV.y*5.7;
		float b_wave=UV.y*8.6-UV.x*1.9;
		float waves=.55+.23*sin(a_wave+TIME*.68)*(1.0-smoothstep(1.16,5.1,fwidth(a_wave)))
			+.14*sin(b_wave-TIME*.55)*(1.0-smoothstep(1.16,5.1,fwidth(b_wave)));
		vec3 water=mix(vec3(.016,.11,.15),vec3(.085,.35,.40),waves);
		ALBEDO=OUTPUT_IS_SRGB ? pow(water,vec3(.4545)) : water;
		METALLIC=.12;
		ROUGHNESS=.22;
		SPECULAR=.55;
		EMISSION=water*(.14+.27*day_reflection)+scene_reflection*.12;
	}
}

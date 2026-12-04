shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, shadows_disabled;
#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://miami_horizon_filter.gdshaderinc"
#include "res://nightshift_surface_filter.gdshaderinc"
global uniform vec4 nightshift_sky_cycle;
global uniform vec3 nightshift_sky_sun;

instance uniform float outer_range = 1610.0;
uniform vec4 blue_glass : source_color = vec4(.130,.352,.603,1.);
uniform vec4 midnight_glass : source_color = vec4(.055,.122,.252,1.);
uniform vec4 bronze_glass : source_color = vec4(.490,.316,.200,1.);
uniform vec4 sky_zenith : source_color = vec4(.224,.467,.794,1.);
uniform vec4 sky_horizon : source_color = vec4(.546,.733,.853,1.);
uniform vec4 twilight_glass : source_color = vec4(.886,.543,.291,1.);
uniform vec4 moon_glass : source_color = vec4(.192,.334,.532,1.);

varying vec2 facade_m;
varying float top_face;
varying float tower_height;
varying flat vec4 building_look;
varying flat float east_face;
varying flat float trailing_m;

void vertex() {
	vec3 dims=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec3 m=VERTEX*dims;
	top_face=abs(NORMAL.y);
	tower_height=VERTEX.y;
	facade_m=vec2(mix(m.x,m.z,abs(NORMAL.x)),m.y);
	building_look=INSTANCE_CUSTOM;
	east_face=dot(normalize(MODEL_NORMAL_MATRIX*NORMAL),vec3(.83,.0,.55))*.5+.5;
	vec2 forward=-normalize(MODEL_MATRIX[2].xz);
	trailing_m=dot(CAMERA_POSITION_WORLD.xz-MODEL_MATRIX[3].xz,forward);
}

float tiny_hash(vec2 p) {
	vec2 x=fract(p*vec2(.1279,.1733)+vec2(.14,.46));
	x+=dot(x,x.yx+19.71);
	return fract(x.x*x.y);
}

// A rough, analytic reflected horizon, computed from the actual ray. Whole
// curtain-wall faces share the sky; an adjacent face has an independent ray.
// No per-window reflection noise, screen copy, texture lookup or real probe.
vec3 reflected_sky(vec3 ray, float twilight, float moon) {
	float elevation=smoothstep(-.044,.47,ray.y);
	float horizon=1.-smoothstep(.030,.395,abs(ray.y-.024));
	float ground=smoothstep(-.32,-.025,ray.y);
	vec3 day=mix(sky_horizon.rgb,sky_zenith.rgb,elevation);
	day=mix(midnight_glass.rgb*.77,day,ground);
	// A smooth and receding city horizon darkens the sky return immediately
	// below the reflected skyline, without pretending to reflect exact props.
	float silhouette=.013+.025*sin(dot(ray.xz,vec2(16.2,-11.6)))
		+.018*sin(dot(ray.xz,vec2(-8.1,-13.7)));
	float band=smoothstep(silhouette-.047,silhouette+.024,ray.y);
	day*=mix(.67,1.,band);
	vec2 azimuth=ray.xz * inversesqrt(max(dot(ray.xz,ray.xz),.001));
	vec2 toward_sunset=normalize(nightshift_sky_sun.xz+vec2(.001,0.));
	float sunward=smoothstep(.22,.975,dot(azimuth,toward_sunset));
	vec3 afterglow=mix(sky_zenith.rgb*.66,twilight_glass.rgb,
		horizon*(.34 + sunward*.64));
	afterglow=mix(midnight_glass.rgb*.65,afterglow,ground);
	vec3 night=mix(moon_glass.rgb,midnight_glass.rgb*.78,elevation);
	night=mix(midnight_glass.rgb*.46,night,ground);
	return mix(mix(day,afterglow,twilight*.89),night,moon*.94);
}

void fragment() {
	float range=length(VERTEX);
	float vanish=smoothstep(outer_range-310.,outer_range,range);
	// Match the camera-space far plane in either direction. A rearward
	// glance no longer erases every skyscraper starting at 325 m.
	if (nightshift_miami_visual_range>0.0) {
		float depth=max(-VERTEX.z,0.0)/nightshift_miami_visual_range;
		vanish=max(vanish,smoothstep(.90,.995,depth));
	} else {
		// The rolling Home preview keeps its authored original reach.
		vanish=max(vanish,smoothstep(325.,461.,trailing_m));
		if (outer_range<1300.) { vanish=max(vanish,smoothstep(742.,946.,-trailing_m)); }
	}
	if (vanish>.001) {
		float ordered=ns_bay_dither(FRAGCOORD.xy);
		if (vanish>ordered) { discard; }
	}
	float twilight=nightshift_sky_cycle.y;
	float moon=nightshift_sky_cycle.z;
	float supply=decorative_lighting();

	// Keep the physical storey grid, antialiasing and the identical interior
	// window masks/seeds. Wider continuous curtain-wall glass is separate
	// from the subset of windows that actually contain a lit room.
	vec2 spacing=mix(vec2(3.12,3.40),vec2(4.10,3.87),building_look.g);
	vec2 grid=facade_m/spacing;
	vec2 fp=fwidth(grid);
	float resolve=1.-smoothstep(.24,.84,max(fp.x,fp.y));
	vec2 panes=vec2(ns_surface_repeat(grid.x,fp.x,1.,.210,.790),
		ns_surface_repeat(grid.y,fp.y,1.,.209,.791));
	float shell=(1.-top_face) * smoothstep(.074,.21,tower_height);
	float room_glass=shell*panes.x*panes.y;
	vec2 wall_panels=vec2(ns_surface_repeat(grid.x,fp.x,1.,.050,.950),
		ns_surface_repeat(grid.y,fp.y,1.,.0715,.9285));
	float curtain_wall=(1.-top_face)*wall_panels.x*wall_panels.y;

	// Mostly polished ocean blue, some deeply tinted midnight towers and a
	// smaller family of bronze low-e glazing. The seed belongs to the tower.
	float bronze=smoothstep(.71,.84,building_look.r);
	float deep=smoothstep(.14,.70,building_look.r)*(1.-bronze);
	vec3 tint=mix(blue_glass.rgb,midnight_glass.rgb,deep*.95);
	tint=mix(tint,bronze_glass.rgb,bronze);
	vec3 frame=mix(midnight_glass.rgb*.70,bronze_glass.rgb*.39,bronze);
	vec3 glazed=tint*(.61+.17*tower_height)*mix(1.,.62,moon);
	vec3 normal=normalize(NORMAL);
	vec3 view_dir=normalize(VIEW);
	vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-view_dir,normal);
	float grazing=1.-clamp(abs(dot(normal,view_dir)),0.,1.);
	float fresnel=.14 + grazing*grazing*.63;
	vec3 reflection=reflected_sky(ray,twilight,moon);
	// Thin metal / glass coatings color the reflected sky without coloring
	// the sun uniformly across every surface. Daylight remains much brighter
	// than the midnight lobe and the blue stays blue under warm evening light.
	vec3 finish=mix(
		mix(vec3(.59,.84,1.08),vec3(.45,.74,1.05),deep),
		vec3(1.03,.70,.42),bronze);
	vec3 spec=reflection*finish;
	float haze=smoothstep(190.,outer_range,range)*(.44+.19*building_look.b);
	vec3 mist=mix(sky_horizon.rgb,mix(twilight_glass.rgb,moon_glass.rgb,moon),.46*twilight+.81*moon);

	vec3 facing_glass=glazed*(.93+.10*building_look.a)+spec*.084;
	ALBEDO=mix(mix(frame,facing_glass,curtain_wall),mist,haze*.31);
	ROUGHNESS=mix(.69,mix(.226,.333,bronze),curtain_wall);
	METALLIC=mix(.14,.24,curtain_wall);
	SPECULAR=mix(.28,.50,curtain_wall);

	float floor_id=floor(grid.y);
	vec2 apt=vec2(floor((grid.x+.25*mod(floor_id,2.0))*.58),floor_id);
	float tenant=tiny_hash(apt+vec2(building_look.r*47.7,building_look.g*49.7));
	float occupancy=smoothstep(.75,.963,tenant)*(.45+.55*building_look.a);
	float warm=step(.876,tenant);
	vec3 lamp=mix(vec3(.57,.74,.93),vec3(.96,.54,.27),warm);
	// Once several rooms fit in a pixel, crossfade both occupancy AND hue
	// to their expected energy. A single random amber lease must not flash.
	vec3 average_lamp=mix(vec3(.57,.74,.93),vec3(.96,.54,.27),.81);
	float average_dots=.042*(.45+.55*building_look.a)*shell;
	vec3 dots=mix(average_lamp*average_dots,lamp*occupancy*room_glass,resolve);
	float lamp_fade=(1.-smoothstep(600.,outer_range-50.,range))*(1.-haze*.38);
	vec3 room_light=dots*lamp_fade*supply*(OUTPUT_IS_SRGB ? .49 : .73);
	// Cubemap-free, scene-colored layer: just low radiance from the virtual
	// sky, no glow source. This carries the glass colors in Compatibility too.
	float return_scale=(OUTPUT_IS_SRGB ? .88 : 1.04)*(1.-moon*.51);
	vec3 sky_return=spec*(.235+fresnel*.63)*curtain_wall*return_scale*(1.-haze*.34);
	EMISSION=room_light+sky_return+mist*(.019+.013*moon)*haze;
}

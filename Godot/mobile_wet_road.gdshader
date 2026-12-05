shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://wangan_street_glow.gdshaderinc"
render_mode diffuse_lambert, specular_schlick_ggx;
// UVs from both road builders are 0.32 units per metre.
uniform sampler2D aggregate : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear_map : repeat_enable, filter_linear_mipmap;
uniform bool lane_markings = false;
uniform bool endless = false;
uniform vec4 galleries;
uniform float sheen = 0.65;
uniform float storm_film : hint_range(-1.0,1.0) = -1.0;
// Wangan Endless uses tile-local road coordinates. The fixed course has
// explicit global covered-gallery ranges and does not use this parameter.
instance uniform float baked_safe_pools = 0.0;
uniform vec4 rear_pose; // world XZ, unit forward XZ
uniform vec4 traffic_pose;
uniform float brake_gain = 1.0;
varying vec2 ground_xz;

void vertex() {
	ground_xz = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

float tail_streak(vec4 pose, float ripple) {
	vec2 delta = ground_xz - pose.xy;
	float behind = -dot(delta, pose.zw) - 1.9;
	float across = abs(dot(delta, vec2(-pose.w,pose.z)));
	float width = 0.23 + 0.052 * clamp(behind,0.0,7.0);
	float edge = 1.0 - smoothstep(0.0,width,abs(across-0.70+ripple*0.10));
	return step(0.5,dot(pose.zw,pose.zw)) * edge * smoothstep(-0.25,0.25,behind) * (1.0-smoothstep(0.0,8.0,behind));
}

float lamp_pool(vec2 road, float period, float origin, float lateral) {
	float z = mod(road.y-origin+0.5*period,period)-0.5*period;
	vec2 d = vec2((road.x-lateral)/3.0,(z+3.0)/12.0);
	float shape = max(1.0-dot(d,d),0.0);
	float core = 1.0-smoothstep(0.03,0.42,abs(d.x));
	return shape*(0.26*shape+0.64*core);
}

void fragment() {
	vec2 road = UV / 0.32;
	float grain = texture(aggregate, UV*1.6).r;
	float patch = texture(wear_map, road*vec2(0.11,0.026)).g;
	float wet = (0.23 + 0.77*smoothstep(0.14,0.62,patch)) * (storm_film < 0.0 ? sheen : mix(.17,.95,storm_film*(1.0-step(1.5,baked_safe_pools)*.86)));
	float flecks = smoothstep(0.045,0.19,grain);
	float facing = 1.0-clamp(dot(normalize(NORMAL),VIEW),0.0,1.0);
	vec3 base = mix(vec3(0.036,0.041,0.051),vec3(0.017,0.022,0.030),wet)*(0.66+2.2*grain);
	float paint = 0.0;
	float yellow = 0.0;
	if (lane_markings) {
		float x = abs(road.x-step(6.7,road.x)*13.4);
		float aa = max(fwidth(road.x)*0.55,0.012);
		float dash = 1.0-smoothstep(2.50,2.72,abs(mod(road.y-3.6+6.5,13.0)-6.5));
		yellow = float(!endless && road.x<0.0 && ((road.y>galleries.x-29.0 && road.y<galleries.y+13.0) || (road.y>galleries.z-29.0 && road.y<galleries.w+13.0)));
		float separator = (1.0-smoothstep(0.065-aa,0.085+aa,abs(x-1.75)))*max(dash,yellow);
		paint = max(separator,1.0-smoothstep(0.065-aa,0.085+aa,abs(x-5.25)));
		base = mix(base,mix(vec3(0.56),vec3(0.64,0.36,0.065),yellow*separator),paint*(0.73+0.2*grain));
	}
	float sodium = endless ? lamp_pool(road,52.0,13.0,-4.5)+lamp_pool(road,52.0,39.0,18.0) : lamp_pool(road,76.0,22.0,-3.7);
	float fixed_tunnel = float(!endless && ((road.y>galleries.x && road.y<galleries.y)||(road.y>galleries.z && road.y<galleries.w)));
	float tunnel = max(fixed_tunnel, step(1.5, baked_safe_pools));
	if (fixed_tunnel > 0.5) {
		float start = road.y<galleries.y ? galleries.x : galleries.z;
		sodium = lamp_pool(road,27.0,start+6.0,-2.8)+lamp_pool(road,27.0,start+19.5,2.8);
	}
	// Keep covered safety pools, but do not bake visible orange daylight spots.
	sodium *= max(decorative_lighting(), max(tunnel, step(0.5, baked_safe_pools) * 0.68));
	float film = wet*(0.18+1.45*flecks)*(0.45+facing*facing);
	vec3 warm = mix(vec3(1.0,0.39,0.11),vec3(0.80,0.83,1.0),tunnel);
	ALBEDO = base;
	ROUGHNESS = mix(0.82,0.34,wet);
	METALLIC = 0.01;
	SPECULAR = 0.33;
	EMISSION = 0.63*film*(warm*sodium*1.05 + vec3(1.0,0.025,0.009)*(tail_streak(rear_pose,patch-0.5)*brake_gain*0.49 + tail_streak(traffic_pose,patch-0.5)*0.37));
	if (storm_film>=0.0) {
		EMISSION += wangan_street_glow(ground_xz,INV_VIEW_MATRIX[3].xz,wet * (0.45 + 0.44 * storm_film),tunnel,patch)*.25;
	}
}

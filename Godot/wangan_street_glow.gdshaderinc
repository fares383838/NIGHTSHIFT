// Analytic off-screen light from two actual pooled Tokyo billboards.
// Narrow rain highlights plus a desaturated diffuse outer wash.
uniform vec4 wangan_street_glow_pose;
uniform vec3 wangan_street_glow_tint;
uniform vec4 wangan_street_glow_pose_secondary;
uniform vec3 wangan_street_glow_tint_secondary;

vec3 wangan_sign_lobe(vec4 pose, vec3 tint, vec2 pos, vec2 eye, float wet, float patch) {
	vec2 axis = pose.zw;
	vec2 relative = pos - pose.xy;
	float side = dot(relative, vec2(axis.y, -axis.x));
	float along = dot(relative, axis);
	float width = mix(5.2, 8.8, wet);
	float pool = (1.0 - smoothstep(2.0, width*2.0, abs(along))) * exp2(-abs(side)*0.056);
	vec2 eye_delta = eye - pose.xy;
	float eye_axis = dot(eye_delta, axis);
	float stretch = mix(10.0, 25.0, wet);
	float reflected = 1.0 - smoothstep(0.5, stretch, abs(along - clamp(eye_axis*0.22, -13.0, 13.0)));
	float eye_side = dot(eye_delta, vec2(axis.y, -axis.x));
	float lateral = abs(side-clamp(eye_side*0.64,-32.0,32.0));
	float film = mix(0.32, 1.0, smoothstep(0.31, 0.80, patch));
	float core = exp2(-lateral*lateral*mix(0.47,0.28,wet)) * reflected;
	float soft = exp2(-lateral*0.28) * reflected;
	vec3 ambient_tint = mix(tint, vec3(.50,.57,.72),.60);
	float source_range = 1.0 - smoothstep(58.0, 120.0, length(eye_delta));
	return (ambient_tint*0.11*pool + (tint*core*1.14 + ambient_tint*soft*.20)*wet*film)*source_range;
}

vec3 wangan_street_glow(vec2 pos, vec2 eye, float wet, float covered, float patch) {
	vec3 lobe = wangan_sign_lobe(wangan_street_glow_pose,wangan_street_glow_tint,pos,eye,wet,patch);
	lobe += wangan_sign_lobe(wangan_street_glow_pose_secondary,wangan_street_glow_tint_secondary,pos,eye,wet,patch);
	return min(lobe,vec3(.86)) * nightshift_night_lights * (1.0-covered);
}

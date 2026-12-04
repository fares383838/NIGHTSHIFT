// 0 disables the shortened-frustum treatment outside Miami Endless.
// Camera-space depth, rather than radial distance, matches the far plane
// even in a side-on waterfront shot.
global uniform float nightshift_miami_visual_range;

float ns_bay_dither(vec2 screen_pixel) {
	// Stable spatial coverage. Used only in the progressively blended
	// far band; near seawater never writes ALPHA or uses a screen copy.
	return fract(52.9829189*fract(dot(screen_pixel,vec2(.06711056,.00583715))));
}

vec3 ns_bay_horizon_air(vec3 ray, vec3 sun, vec3 moon, vec4 clock) {
	// The sea occupies negative sky elevations. At that horizon the
	// Miami sky's low air palette has h=0, with no cirrus or stars.
	float solar = max(0.0,dot(ray,sun));
	float bearing = max(0.0,dot(normalize(ray.xz+vec2(.0001)),normalize(sun.xz+vec2(.0001))));
	float orange = pow(bearing,3.8);
	vec3 evening = vec3(.49,.34,.488)+orange*mix(vec3(.88,.31,.043),
		vec3(.73,.34,.15),clock.w)*(.58+.42*clock.y);
	vec3 morning = vec3(.52,.46,.54)+orange*vec3(.85,.38,.16);
	vec3 day = vec3(.61,.935,1.07)+vec3(.28,.29,.238)*pow(solar,39.);
	vec3 night = vec3(.036,.080,.15)+vec3(.020,.039,.072)*pow(max(dot(ray,moon),0.0),23.)
		+vec3(.024,.016,.046)*(1.0-.65*bearing);
	float indigo = smoothstep(.20,.60,clock.z)*(1.0-smoothstep(.78,.97,clock.z));
	vec3 blue_hour = vec3(.14,.20,.34)+orange*vec3(.24,.073,.021);
	vec3 air = mix(mix(mix(evening,morning,clock.w*.78),day,clock.x),night,clock.z);
	air = mix(air,blue_hour,.67*indigo);
	float sun_visible = smoothstep(-.032,.04,sun.y)*(1.0-clock.z);
	air += mix(vec3(.38,.132,.029),vec3(.16,.18,.17),clock.x)*pow(solar,49.)*sun_visible;
	air += vec3(.16,.065,.018)*pow(solar,11.5)*sun_visible*(1.0-clock.x);
	return air*(.92+.13*clock.z);
}

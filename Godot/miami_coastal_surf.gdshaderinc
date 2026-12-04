// Canonical, world-space wave driver shared by the Atlantic surface and the
// exposed part of South Beach. Datum and vertex elevations remain untouched.
float atlantic_swell(vec2 p, float seconds) {
	float main = sin(dot(p,vec2(.214,.136))-seconds*.69);
	float cross_sea = sin(dot(p,vec2(.098,-.276))-seconds*.48);
	return .68*main + .32*cross_sea;
}

float atlantic_swash_level(vec2 p, float seconds) {
	float swell = atlantic_swell(p,seconds);
	float eddy = sin(dot(p,vec2(.39,.42))+seconds*.51);
	return .115 + .122*swell + .041*eddy;
}

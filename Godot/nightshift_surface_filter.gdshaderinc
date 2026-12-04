// Analytic minification for surface patterns with no texture mip chain.
// Treat each derivative footprint as a one-dimensional pixel box; integrals
// conserve the area of a painted stripe or glazing frame as it gets subpixel.
float ns_surface_interval(float coordinate, float footprint, float lo, float hi) {
	float area = max(abs(footprint),.0001);
	float sample_start = coordinate - area*.5;
	float sample_end = coordinate + area*.5;
	return clamp((min(hi,sample_end) - max(lo,sample_start)) / area,0.,1.);
}

float ns_surface_repeat_integral(float coordinate, float pitch, float lo, float hi) {
	float repeats = floor(coordinate / pitch);
	return (hi-lo)*repeats + clamp(coordinate - repeats*pitch - lo,0.,hi-lo);
}

float ns_surface_repeat(float coordinate, float footprint, float pitch, float lo, float hi) {
	float area = max(abs(footprint),.0001);
	float center = mod(coordinate,pitch);
	float start = ns_surface_repeat_integral(center-area*.5,pitch,lo,hi);
	float stop = ns_surface_repeat_integral(center+area*.5,pitch,lo,hi);
	return clamp((stop-start)/area,0.,1.);
}

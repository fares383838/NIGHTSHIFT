shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The instance stores the actual building footprint within the shared slab,
// and the slab's metric scale. Contact works on Mobile and Compatibility
// without a screen read, extra projectors, transparent sorting, or decals.
global uniform vec3 nightshift_wangan_weather;
varying vec3 slab_pos;
varying flat vec4 footprint;
varying flat float cap;
void vertex() {
	slab_pos=VERTEX;
	footprint=INSTANCE_CUSTOM;
	cap=step(.51,NORMAL.y);
}
float sharp_joint(float metres, float step_m) {
	float pix = max(fwidth(metres),.002);
	float d = abs(fract(metres/step_m+.5)-.5)*step_m;
	return (1.0-smoothstep(.011,.026+pix,d))*(1.0-smoothstep(.017,.13,pix));
}
void fragment() {
	vec2 metres = slab_pos.xz*max(footprint.zw*256.,vec2(1.));
	vec2 skin = (abs(slab_pos.xz)-footprint.xy*.50)*footprint.zw*256.;
	float edgeDist = length(max(skin,vec2(0.0)));
	float contact = (1.0-smoothstep(.04,1.48,edgeDist))*cap;
	float damp = nightshift_wangan_weather.y;
	vec3 tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) { tint = pow(max(tint,vec3(.001)),vec3(2.2)); }
	// Fine panel joints are lost cleanly with distance, not a shimmering grid.
	float panels = max(sharp_joint(metres.x,1.42),sharp_joint(metres.y+step(0.5,fract(metres.x/2.84))*.33,2.38));
	float apron_edge = smoothstep(.46,.484,max(abs(slab_pos.x),abs(slab_pos.z)));
	float side_bevel = smoothstep(.417,.50,slab_pos.y)*(1.-cap);
	float fine = sin(metres.x*21.31 + sin(metres.y*12.3))*sin(metres.y*16.8);
	fine *= 1.-smoothstep(.018,.19,max(fwidth(metres.x),fwidth(metres.y)));
	ALBEDO = tint * (1.0-.12*damp-.27*contact-.13*cap*panels + .24*apron_edge*cap + .19*side_bevel + .045*fine);
	ROUGHNESS = clamp(.80+.10*panels-.22*damp+.06*fine,.51,.95);
	SPECULAR=.24+.060*damp;
	AO=1.0-.48*contact;
	AO_LIGHT_AFFECT=.16*contact;
}

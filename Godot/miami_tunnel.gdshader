shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec2 grout=abs(fract(UV*vec2(1.0,1.8))-.5);
	float seam=smoothstep(.43,.49,max(grout.x,grout.y));
	float lamp=pow(.5+.5*cos((UV.y-5.)*.6283185),3.);
	vec3 tile=mix(vec3(.25,.29,.32),vec3(.12,.15,.17),seam*.80);
	ALBEDO=tile;
	EMISSION=tile*(.17+.33*lamp);
	ROUGHNESS=.62; SPECULAR=.22;
}

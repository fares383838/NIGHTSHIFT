shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
varying vec3 tint;
void vertex(){tint=COLOR.rgb;}
void fragment(){
	float shine=pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.4);
	ALBEDO=mix(tint,vec3(.44,.67,.72),shine*.70);
	METALLIC=.28;
	ROUGHNESS=.22;
	ALPHA=.30+shine*.38;
}

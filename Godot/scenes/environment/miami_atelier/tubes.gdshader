shader_type spatial;
render_mode cull_disabled;
uniform float gain=4.0;
void fragment(){
	ALBEDO=COLOR.rgb;
	EMISSION=COLOR.rgb*gain*(.74+.26*abs(dot(NORMAL,VIEW)));
	ROUGHNESS=.25;
}

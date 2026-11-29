shader_type spatial;
render_mode cull_disabled;
void vertex(){
	float phase=TIME*.83+MODEL_MATRIX[3].x*.13;
	VERTEX.y+=.084*sin(phase);
	VERTEX.x+=.023*sin(phase*.7);
}
void fragment(){

	ALBEDO=COLOR.rgb;
	ROUGHNESS=.49;
	SPECULAR=.27;
}

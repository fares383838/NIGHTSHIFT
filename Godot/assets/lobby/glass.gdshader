shader_type canvas_item;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	vec4 panel = COLOR;
	vec3 softened = textureLod(scene_color, SCREEN_UV, 2.7).rgb;
	COLOR = vec4(mix(softened, panel.rgb, panel.a), min(1.0, panel.a * 1.15));
}

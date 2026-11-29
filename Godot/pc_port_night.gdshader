shader_type sky;
uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
uniform sampler2D panorama : filter_linear_mipmap, repeat_enable;

// Compress the existing HDR cloud plate to a moonlit range. The shore-facing
// glow is stationary, so the sky and its roughness mips remain coherent.
void sky() {
	vec2 uv = vec2(fract(SKY_COORDS.x + 0.31), SKY_COORDS.y);
	vec3 plate = texture(panorama, uv).rgb;
	float luma = dot(plate, vec3(0.2126, 0.7152, 0.0722));
	float clouds = luma / (luma+0.76);
	float veil = texture(wisps, vec2(uv.x*2.0, uv.y*1.6)).r;
	clouds *= 0.22+0.78*smoothstep(0.14,0.77,veil);
	float h = max(EYEDIR.y, 0.0);
	float horizon = exp(-h * 6.5);
	float port = max(dot(EYEDIR.xz, vec2(-0.56, -0.83)), 0.0);
	vec3 blue = mix(vec3(0.006,0.012,0.028), vec3(0.046,0.059,0.087), clouds);
	COLOR = blue + horizon * (vec3(0.018,0.020,0.026) + vec3(0.085,0.040,0.016)*port*port*(0.33+clouds));
}

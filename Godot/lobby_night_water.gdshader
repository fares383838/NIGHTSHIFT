shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D city_lights : filter_linear, repeat_disable;
uniform vec4 deep_water : source_color = vec4(0.098, 0.074, 0.157, 1.0);
uniform vec4 sky_water : source_color = vec4(0.28, 0.14, 0.33, 1.0);
uniform vec4 bloom_tint : source_color = vec4(0.62, 0.23, 0.44, 1.0);

const vec2 COAST_FORWARD = vec2(-0.735, -0.678);
const vec2 COAST_RIGHT = vec2(0.678, -0.735);
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_point.xz;
	vec2 ray = p - CAMERA_POSITION_WORLD.xz;
	float distance_to_camera = max(length(ray), 1.0);
	float coast_depth = dot(p, COAST_FORWARD);
	float coast_angle = dot(ray, COAST_RIGHT) / max(dot(ray, COAST_FORWARD), 1.0);
	float phase = coast_depth * 1.4 + coast_angle * 61.0 - TIME * 0.8;
	float sine_filter = 1.0 - smoothstep(0.85, 2.8, fwidth(phase));
	float ripples = sin(phase) * sine_filter;
	float swell = sin(coast_depth * 0.23 + coast_angle * 18.0 + TIME * 0.4);
	float index = coast_angle * 0.36 + 0.5 + (ripples * 0.0012 + swell * 0.0015);
	vec3 city = texture(city_lights, vec2(index, 0.5)).rgb;
	float coastline = smoothstep(26.0, 282.0, coast_depth);
	float sky_bounce = exp(-pow((coast_angle - 0.11) * 2.4, 2.0));
	float grazing = smoothstep(14.0, 135.0, distance_to_camera);
	vec3 ambient = mix(deep_water.rgb, sky_water.rgb, grazing * (0.16 + sky_bounce * 0.36));
	vec3 reflection = city * coastline * coastline * (0.065 + ripples * 0.017 + swell * 0.025);
	ALBEDO = ambient * (0.98 + ripples * 0.055 + swell * 0.06) + reflection + bloom_tint.rgb * sky_bounce * coastline * 0.023;
}

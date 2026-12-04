shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 building_origin;

float random_cell(vec2 coordinate) {
	vec3 p = fract(vec3(coordinate.xyx) * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	building_origin = MODEL_MATRIX[3].xyz;
}

// Enter a room through its front plane and intersect its other five faces.
// The normalized ray uses a separate width, storey height and depth per lease.
vec3 trace_room(vec2 aperture, vec3 direction, out vec3 exit_times) {
	vec3 origin = vec3(clamp(aperture, vec2(0.0001), vec2(0.9999)), 0.0);
	vec3 far_face = step(vec3(0.0), direction);
	vec3 distances = abs(far_face - origin);
	exit_times = distances / max(abs(direction), vec3(0.00001));
	return clamp(origin + direction * min(exit_times.x, min(exit_times.y, exit_times.z)), vec3(0.0), vec3(1.0));
}

void fragment() {
	vec3 n = normalize(world_normal);
	float facade = 1.0 - abs(n.y);
	vec3 across = normalize(vec3(n.z + 0.00001, 0.0, -n.x));
	vec3 viewer = normalize(INV_VIEW_MATRIX[3].xyz - world_pos);
	float building = random_cell(floor(building_origin.xz * 0.071));
	float story_height = mix(3.1, 4.4, building);
	float room_width = mix(2.7, 4.9, building);
	vec2 grid = vec2(dot(world_pos - building_origin, across) / room_width, world_pos.y / story_height);
	float panel_style = smoothstep(0.22, 0.75, building);
	vec2 room = floor(grid);
	vec2 framed = abs(fract(grid) - 0.5);
	vec2 footprint = fwidth(grid);
	vec2 aa = min(footprint, vec2(0.32));
	float cell_span = max(footprint.x, footprint.y);
	float room_detail = 1.0 - smoothstep(0.37, 1.05, cell_span);
	float window = (1.0 - smoothstep(0.38 - aa.x, 0.40 + aa.x, framed.x));
	window *= 1.0 - smoothstep(mix(0.26, 0.36, panel_style) - aa.y, mix(0.29, 0.40, panel_style) + aa.y, framed.y);
	window *= facade;
	float reveals = (1.0 - smoothstep(0.36 - aa.x, 0.45 + aa.x, framed.x)) *
		(1.0 - smoothstep(0.31 - aa.y, 0.38 + aa.y, framed.y)) * facade;
	float mullion = (1.0 - smoothstep(0.016, 0.042 + aa.x * 0.65, framed.x)) * window;
	float slab = (1.0 - smoothstep(0.018, 0.040 + aa.y * 0.55, abs(framed.y - 0.41))) * facade;
	vec2 side_id = floor(n.xz * 3.0 + 0.5) * vec2(4.0, 9.0);
	float section = random_cell(room + floor(building_origin.xz * 0.071) * 11.7 + side_id);
	float lease = random_cell(vec2(floor(room.x * 0.27), floor(room.y * 0.6)) + building * 14.0);
	float occupancy = step(mix(0.54, 0.98, lease), section);
	float service_deck = 1.0 - step(0.5, abs(mod(room.y + floor(building * 7.0), 16.0) - 7.0));
	float lobby_deck = 1.0 - step(0.5, abs(room.y - 1.0));
	occupancy = max(occupancy * (1.0 - service_deck), lobby_deck * step(0.23, section) * 0.72);
	vec3 warm = vec3(1.00, 0.57, 0.26);
	vec3 neutral = vec3(0.62, 0.78, 1.0);
	vec3 rose = vec3(0.88, 0.26, 0.48);
	vec3 room_color = mix(warm, neutral, smoothstep(0.36, 0.77, lease));
	room_color = mix(room_color, rose, step(0.97, section) * 0.57);
	float inside = 0.69;
	if (room_detail > 0.0 && window > 0.001) {
		float depth = mix(2.6, 5.4, lease);
		vec3 ray = vec3(-dot(viewer, across) / room_width, -viewer.y / story_height,
				max(dot(n, viewer), 0.001) / depth);
		vec3 times;
		vec3 hit = trace_room(fract(grid), ray, times);
		bool hit_back = times.z <= min(times.x, times.y);
		bool hit_side = times.x < min(times.z, times.y);
		float floor_line = smoothstep(0.04, 0.25, hit.y);
		if (hit_back || hit_side) {
			float along_wall = hit_back ? hit.x : hit.z;
			float accent_panel = step(0.6, section) * smoothstep(0.14, 0.19, along_wall)
				* (1.0 - smoothstep(0.70, 0.76, along_wall));
			float cabinets = smoothstep(0.03, 0.05, along_wall) * (1.0 - smoothstep(0.62, 0.66, along_wall))
				* (1.0 - smoothstep(0.26, 0.29 + aa.y, hit.y));
			inside = (hit_back ? 0.96 : 0.67) * mix(0.46, 1.05, floor_line)
				* (1.0 - cabinets * 0.62 - accent_panel * 0.16);
		} else {
			float light_panel = (1.0 - smoothstep(0.08, 0.14 + aa.x, abs(hit.x - 0.47)))
				* (1.0 - smoothstep(0.22, 0.31 + aa.y, abs(hit.z - 0.48)));
			inside = ray.y > 0.0 ? 0.72 + light_panel * 1.82 : 0.24 + hit.z * 0.17;
		}
		float slats = 1.0 - smoothstep(0.12, 0.24 + min(0.19, footprint.y * 7.0), abs(fract(grid.y * 9.0) - 0.5));
		float blinds = step(0.72, section) * smoothstep(0.61, 0.65, fract(grid.y)) * slats;
		inside *= 1.0 - blinds * 0.70 * (1.0 - smoothstep(0.045, 0.12, footprint.y));
	}
	float glazing = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
	float lit = occupancy * window * (1.0 - mullion * 0.76);
	// A subpixel window no longer samples a single random lease. Resolve to the
	// building's average window area and occupancy so lit floors stay steady.
	float average_window = 0.76 * mix(0.55, 0.75, panel_style) * facade;
	float glazing_coverage = mix(average_window, max(0.0, window - mullion), room_detail);
	vec3 envelope = COLOR.rgb * (0.59 + slab * 0.21 - reveals * 0.27 - service_deck * 0.14);
	envelope = mix(COLOR.rgb * (0.52 + facade * 0.07), envelope, room_detail);
	vec3 glass = COLOR.rgb * 0.20 + vec3(0.027, 0.047, 0.079) * glazing;
	ALBEDO = mix(envelope, glass, glazing_coverage);
	ALBEDO *= 0.90 + 0.28 * abs(n.y);
	vec3 average_emission = mix(warm, neutral, 0.36 + building * 0.25) * average_window * (0.32 + building * 0.10);
	vec3 resolved_emission = room_color * (lit * (0.52 + section * 2.3) * mix(0.59, inside, room_detail));
	EMISSION = mix(average_emission, resolved_emission, room_detail) * decorative_lighting();
	ROUGHNESS = mix(0.76, 0.40, glazing_coverage);
	SPECULAR = mix(0.25, 0.35, glazing_coverage);
	METALLIC = 0.08 * glazing_coverage;
}

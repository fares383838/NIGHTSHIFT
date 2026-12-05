shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://wangan_street_glow.gdshaderinc"

uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool mobile = false;
uniform bool lane_markings = false;
uniform float wetness : hint_range(0.0, 1.0) = 0.64;
uniform float rain_ripples : hint_range(0.0, 1.0) = 0.65;
uniform float aggregate_depth : hint_range(0.0, 0.012, 0.0001) = 0.0036;
uniform float repair_tint : hint_range(0.0, 1.0) = 1.0;
uniform vec4 cool_binder : source_color = vec4(0.173, 0.196, 0.235, 1.0);
uniform vec4 warm_binder : source_color = vec4(0.215, 0.188, 0.161, 1.0);
uniform vec4 white_marking : source_color = vec4(0.93, 0.90, 0.82, 1.0);
uniform vec4 yellow_marking : source_color = vec4(0.91, 0.67, 0.25, 1.0);
uniform vec4 galleries;
uniform vec2 lamp_layout;
uniform float storm_film : hint_range(-1.0,1.0) = -1.0;
instance uniform float baked_safe_pools = 0.0;
uniform vec4 rear_pose;
uniform vec4 traffic_pose;
uniform float brake_gain = 1.0;
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

float wet_tail(vec4 pose) {
	vec2 rel = world_xz - pose.xy;
	float behind = -dot(rel,pose.zw) - 1.9;
	float across = dot(rel,vec2(-pose.w,pose.z));
	float spread = .23 + .064 * clamp(behind,0.,10.);
	float stripe = 1.0 - smoothstep(.06,spread,abs(abs(across)-.68));
	return step(.5,dot(pose.zw,pose.zw))*stripe*smoothstep(-.2,.3,behind)*(1.0-smoothstep(0.,10.,behind));
}

float wangan_lamp_lane(vec2 road, float pitch, float shift, float center) {
	float z=mod(road.y+pitch*.5-shift,pitch)-pitch*.5;
	vec2 d=vec2((road.x-center)/6.7,z/18.0);
	float pool=max(0.0,1.0-dot(d,d));
	return pool*pool;
}

float dash_integral(float s) {
	const float period = 13.0;
	const float dash_length = 5.2;
	return floor(s / period) * dash_length + min(mod(s, period), dash_length);
}

float interval_coverage(float center, float footprint, float start, float end) {
	float l = max(center - footprint * 0.5, start);
	float r = min(center + footprint * 0.5, end);
	return max(0.0, r - l) / footprint;
}

float gallery_paint(float station, float footprint, vec2 gallery) {
	if (gallery.y <= gallery.x) {
		return 0.0;
	}
	// Align the yellow portion with the existing start of each 13 m cycle.
	float first = 1.0 + 13.0 * floor((gallery.x - 29.0) / 13.0);
	float last = 1.0 + 13.0 * ceil((gallery.y + 13.0) / 13.0);
	return interval_coverage(station, footprint, first, last);
}

vec2 marking_coverage(vec2 meters, vec2 footprint, float open_side, float wear) {
	vec2 area = max(footprint, vec2(0.0001));
	float lateral = meters.x - open_side * 13.4;
	float station = meters.y;
	// Integrate the real stripe and dash lengths over the pixel's projected extent.
	// Subpixel paint fades to its true coverage instead of alternating white and black.
	float cycle = mod(station - 1.0, 13.0);
	float dashes = (dash_integral(cycle + area.y * 0.5) - dash_integral(cycle - area.y * 0.5)) / area.y;
	float yellow = max(gallery_paint(station, area.y, galleries.xy),
		gallery_paint(station, area.y, galleries.zw)) * (1.0 - open_side);
	float damage = (wear - 0.5) * 0.010;
	float half_width = 0.075 + damage;
	float left_dash = interval_coverage(lateral, area.x, -1.75 - half_width, -1.75 + half_width);
	float right_dash = interval_coverage(lateral, area.x, 1.75 - half_width, 1.75 + half_width);
	float edge_left = interval_coverage(lateral, area.x, -5.25 - half_width, -5.25 + half_width);
	float edge_right = interval_coverage(lateral, area.x, 5.25 - half_width, 5.25 + half_width);
	float white = edge_left + edge_right + clamp(dashes, 0.0, 1.0) * (right_dash + left_dash * (1.0 - yellow));
	return clamp(vec2(white, left_dash * yellow), 0.0, 1.0);
}

float covered_section(float station, vec2 limits) {
	return smoothstep(limits.x - 1.0, limits.x + 7.0, station)
		* (1.0 - smoothstep(limits.y - 7.0, limits.y + 1.0, station));
}

vec2 pool_random(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

float crack_edges(vec2 road) {
	// Cell borders approximate connected shrinkage fractures. Stretch the cells
	// along the traveled lanes and disturb the borders to avoid straight seams.
	vec2 cell = floor(road);
	float nearest = 12.0;
	float next = 12.0;
	vec2 nearest_seed = vec2(0.0);
	vec2 next_seed = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 id = cell + vec2(float(x), float(y));
			vec2 seed = id + mix(vec2(0.14), vec2(0.86), pool_random(id + 24.0));
			vec2 to_seed = seed - road;
			float distance_squared = dot(to_seed, to_seed);
			if (distance_squared < nearest) {
				next = nearest;
				next_seed = nearest_seed;
				nearest = distance_squared;
				nearest_seed = seed;
			} else if (distance_squared < next) {
				next = distance_squared;
				next_seed = seed;
			}
		}
	}
	return (next - nearest) * 0.5 / max(length(next_seed - nearest_seed), 0.01);
}

float puddle_basin(vec2 meters, vec2 distortion) {
	// Evaluate basins in road space, so the water follows the crowned deck around bends.
	vec2 parcel_size = vec2(3.85, 14.5);
	vec2 warped = meters + distortion * vec2(0.64, 2.0);
	vec2 parcel = floor(warped / parcel_size);
	float distance_to_basin = 10.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 id = parcel + vec2(float(x), float(y));
			vec2 location = pool_random(id);
			vec2 size = pool_random(id + vec2(97.0, -41.0));
			vec2 center = (id + 0.13 + 0.74 * location) * parcel_size;
			vec2 delta = warped - center;
			delta.x += delta.y * (location.x - 0.50) * 0.23;
			vec2 radius = mix(vec2(0.29, 0.82), vec2(1.40, 6.25), size * size);
			float basin = length(delta / radius) + step(0.79, location.y) * 2.0;
			distance_to_basin = min(distance_to_basin, basin);
		}
	}
	return distance_to_basin;
}

vec2 trace_aggregate(vec2 uv, vec2 ray, vec2 derivative_x, vec2 derivative_y) {
	const float step_depth = 1.0 / 12.0;
	vec2 advance = ray * step_depth;
	vec2 current = uv;
	float depth = 0.0;
	float prior_delta = 1.0 - textureGrad(relief_map, current, derivative_x, derivative_y).r;
	for (int index = 0; index < 12; index++) {
		current -= advance;
		depth += step_depth;
		float delta = 1.0 - textureGrad(relief_map, current, derivative_x, derivative_y).r - depth;
		if (delta <= 0.0) {
			float fraction = prior_delta / max(prior_delta - delta, 0.0001);
			return mix(current + advance, current, clamp(fraction, 0.0, 1.0));
		}
		prior_delta = delta;
	}
	return current;
}

vec2 drop_slope(vec2 meters, float time) {
	// A drop stays in its own world-space cell throughout its lifetime. The cell
	// is resampled only after its rings have dissolved, so impacts never jump.
	const float spacing = 0.37;
	vec2 cell = floor(meters / spacing);
	vec2 slope = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 id = cell + vec2(float(x), float(y));
			vec2 noise = pool_random(id + vec2(41.0, 97.0));
			float life = mix(1.3, 2.1, noise.x);
			float cycle = time / life + noise.y;
			float age = fract(cycle) * life;
			vec2 drop = pool_random(id + floor(cycle) * vec2(53.55, 17.34));
			vec2 delta = meters - (id + mix(vec2(0.12), vec2(0.88), drop)) * spacing;
			float radius = length(delta);
			float distance_to_ring = radius - (age * 0.29);
			float envelope = smoothstep(0.02, 0.11, age) * (1.0 - smoothstep(0.38, 0.91, age));
			float band = exp(-distance_to_ring * distance_to_ring * 1730.0);
			float wave_slope = sin(distance_to_ring * 172.0) * band * envelope;
			slope += delta / max(radius, 0.004) * wave_slope;
		}
	}
	return slope;
}

void fragment() {
	// Road UVs carry lateral offset and station, so wear follows curves and grades.
	vec2 meters = UV / 0.32;
	vec2 detail_uv = meters * 0.72;
	vec3 stones = texture(aggregate, detail_uv).rgb;
	vec2 wear = texture(wear_map, meters * vec2(0.075, 0.018)).rg;
	float weather = wear.r;
	float patch = wear.g;
	if (!mobile) {
		patch = mix(patch, texture(wear_map, meters * vec2(0.038, 0.012) + vec2(0.17, 0.63)).g, 0.50);
	}
	float open_side = step(6.7, meters.x);
	float road_x = meters.x - open_side * 13.4;
	float lane_x = abs(mod(road_x + 1.75, 3.5) - 1.75);
	float signed_lane_x = mod(road_x + 1.75, 3.5) - 1.75;
	float traffic_side = mix(-road_x, road_x, open_side);
	float wheel_offset = mix(0.74, 0.88, open_side) + (weather - 0.5) * 0.14;
	float wheel_path = abs(abs(signed_lane_x + (patch - 0.5) * 0.10) - wheel_offset);
	float track_width = mix(0.27, 0.46, smoothstep(-3.5, 3.5, traffic_side));
	float track = 1.0 - smoothstep(0.070, track_width, wheel_path);
	float rubber = track * mix(0.025, 0.23, smoothstep(0.31, 0.71, weather)) * mix(0.86, 1.14, step(0.0, signed_lane_x));
	float edge = smoothstep(4.7, 5.85, abs(road_x));
	vec2 footprint = fwidth(meters);
	float pixel_span = max(footprint.x, footprint.y);
	vec2 meter_x = dFdx(meters);
	vec2 meter_y = dFdy(meters);
	vec3 view_dx = dFdx(VERTEX);
	vec3 view_dy = dFdy(VERTEX);
	// Derive the basis from the authored road UVs. Patch meshes can use the same
	// relief even when they omit a tangent array.
	float orientation = sign(meter_x.x * meter_y.y - meter_x.y * meter_y.x);
	vec3 across_road = (view_dx * meter_y.y - view_dy * meter_x.y) * orientation;
	vec3 down_road = (view_dy * meter_x.x - view_dx * meter_y.x) * orientation;
	float valid_basis = min(dot(across_road, across_road), dot(down_road, down_road));
	across_road *= inversesqrt(max(dot(across_road, across_road), 1e-22));
	down_road *= inversesqrt(max(dot(down_road, down_road), 1e-22));
	float seam_distance = abs(lane_x - 1.69 + (weather - 0.5) * 0.12);
	float seam = 1.0 - smoothstep(0.009, 0.025 + 0.45 * footprint.x, seam_distance);
	seam *= 1.0 - smoothstep(0.05, 0.25, footprint.x);
	float repairs = smoothstep(0.42, 0.68, patch) * smoothstep(0.12, 0.62, lane_x);
	float damp = smoothstep(0.28, 0.74, mix(weather, patch, 0.58));
	float covered = max(covered_section(meters.y, galleries.xy), covered_section(meters.y, galleries.zw))
		* (1.0 - open_side);
	covered = max(covered,step(1.5,baked_safe_pools));
	float surface_wetness = storm_film < 0.0 ? wetness : mix(.31,.98,storm_film*(1.0-.85*covered));
	float wet = damp * surface_wetness;
	float water = 0.0;
	float shoreline = 0.0;
	float submersion = 0.0;
	float fracture = 0.0;
	float crack_edge = 0.0;
	float repair_inlay = 0.0;
	float cut_seal = 0.0;
	if (!mobile) {
		// Rectangular resurfacing cuts with narrow pourable bitumen seals, in lane space.
		vec2 block = vec2(floor((road_x + 1.75) / 3.5) + open_side * 13.0, floor(meters.y / 48.0));
		vec2 seed = pool_random(block + 71.4);
		vec2 centre = vec2((seed.y - 0.5) * 0.8, 16.0 + 13.0 * seed.x);
		vec2 q = abs(vec2(signed_lane_x, mod(meters.y, 48.0)) - centre)
			- vec2(0.65 + 0.44 * seed.x, 2.1 + 7.0 * seed.y);
		float sdf = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.09;
		float cut_aa = clamp(0.6 * fwidth(sdf), 0.007, 0.8);
		repair_inlay = (1.0 - smoothstep(-cut_aa, cut_aa, sdf)) * step(0.78, seed.x);
		cut_seal = (1.0 - smoothstep(0.021, 0.043 + cut_aa, abs(sdf))) * step(0.78, seed.x)
			* (1.0 - smoothstep(0.04, 0.24, pixel_span));
		if (storm_film >= 0.0) {
			float broken = texture(wear_map, meters*vec2(1.48,.67) + vec2(.37,.19)).r;
			repair_inlay *= .62 + .25*broken;
			cut_seal *= .33*smoothstep(.29,.64,broken);
		}
		// The broader dark fringe is porous wet asphalt. Only the flooded interior is mirror-smooth.
		vec2 distortion = texture(wear_map, meters * vec2(0.47, 0.21) + vec2(0.37, 0.83)).rg * 2.0 - 1.0;
		float road_relief = texture(wear_map, meters * vec2(0.83, 0.39)).g - 0.5;
		float edge_grit = texture(wear_map, meters * vec2(2.75, 1.88) + vec2(0.36, 0.12)).r - 0.5;
		float basin = puddle_basin(meters, distortion) + road_relief * 0.26 + edge_grit * 0.10;
		// Wheel ruts and the outside gutter collect runoff on different parts
		// of each carriageway, rather than mirroring the same pool distribution.
		float rut_long = smoothstep(0.25, 0.72, texture(wear_map, vec2(meters.y * 0.021, meters.x * 0.13)).r);
		float gutter = smoothstep(3.9, 5.65, traffic_side);
		float waterline = mix(0.53, 1.15, surface_wetness) + rut_long * track * 0.15 + gutter * 0.13 - repairs * 0.09;
		float blur = clamp(fwidth(basin) * 0.54, 0.019, 0.62);
		float available_water = smoothstep(0.19, 0.58, surface_wetness) * (1.0 - 0.90 * covered);
		water = (1.0 - smoothstep(waterline - blur, waterline + blur, basin)) * available_water;
		shoreline = (1.0 - smoothstep(waterline, waterline + 0.38 + blur, basin)) * available_water;
		submersion = smoothstep(0.0, 0.67, waterline - basin);
		wet = max(wet, shoreline * 0.85);
		float scale_guard = 1.0 - smoothstep(0.045, 0.25, pixel_span);
		if (scale_guard > 0.001) {
			vec2 kink = texture(wear_map, meters * vec2(1.8, 0.83)).rg - 0.5;
			float edge_distance = crack_edges(meters * vec2(0.59, 0.28) + distortion * 0.16 + kink * 0.067);
			float placement = smoothstep(0.48, 0.74, patch * 0.54 + weather * 0.38 + edge * 0.16 + track * 0.12);
			float antialias = clamp(0.43 * max(footprint.x * 0.59, footprint.y * 0.28), 0.002, 0.045);
			float width = mix(0.0024, 0.0095, smoothstep(0.20, 0.68, road_relief + 0.42));
			fracture = (1.0 - smoothstep(width, width + antialias, edge_distance)) * placement * scale_guard;
			crack_edge = (1.0 - smoothstep(width + antialias, width + antialias + 0.012, edge_distance))
				* placement * scale_guard - fracture;
		}
	}

	vec3 binder = mix(cool_binder.rgb, warm_binder.rgb, patch);
	vec3 grit = mix(stones, binder, 0.38);
	vec2 derived_slopes = vec2(0.0);
	if (!mobile) {
		vec3 fine_stones = texture(aggregate, meters * vec2(3.74, 4.25) + vec2(0.73, 0.14)).rgb;
		float fine_contrast = 1.0 - smoothstep(0.034, 0.22, pixel_span);
		grit = mix(grit, 0.51 * binder + fine_stones * 0.75, fine_contrast * 0.34);
		float relief_visibility = (1.0 - smoothstep(0.014, 0.095, pixel_span)) * (1.0 - water * 0.91);
		if (relief_visibility > 0.001 && valid_basis > 1e-22) {
			const float relief_tiling = 0.96;
			vec2 uv_relief = meters * relief_tiling;
			vec2 derivative_x = meter_x * relief_tiling;
			vec2 derivative_y = meter_y * relief_tiling;
			float grazing = max(dot(NORMAL, VIEW), 0.11);
			vec2 local_view = vec2(dot(VIEW, across_road), dot(VIEW, down_road)) / grazing;
			float depth = aggregate_depth * relief_visibility * (1.0 - track * 0.28);
			uv_relief = trace_aggregate(uv_relief, local_view * depth * relief_tiling, derivative_x, derivative_y);
			vec3 mineral = textureGrad(relief_map, uv_relief, derivative_x, derivative_y).rgb;
			vec2 texel = 1.0 / vec2(textureSize(relief_map, 0));
			vec2 sample_size = max(texel * 1.50, abs(derivative_x) * 0.37 + abs(derivative_y) * 0.37);
			vec2 x_delta = vec2(sample_size.x, 0.0);
			vec2 y_delta = vec2(0.0, sample_size.y);
			float height_x = textureGrad(relief_map, uv_relief + x_delta, derivative_x, derivative_y).r -
				textureGrad(relief_map, uv_relief - x_delta, derivative_x, derivative_y).r;
			float height_y = textureGrad(relief_map, uv_relief + y_delta, derivative_x, derivative_y).r -
				textureGrad(relief_map, uv_relief - y_delta, derivative_x, derivative_y).r;
			derived_slopes = vec2(height_x, height_y) * (-0.5 * depth * relief_tiling) / sample_size;
			float exposed = mineral.g * relief_visibility * (1.0 - track * 0.43);
			vec3 silicate = mix(vec3(0.053, 0.062, 0.071), vec3(0.14, 0.15, 0.16), mineral.b);
			grit = mix(grit * mix(1.0, 0.89 + mineral.r * 0.23, relief_visibility), silicate, exposed * 0.43);
		}
	}
	float albedo_wear = 0.88 + weather * 0.42 + edge * 0.08 - repairs * 0.11;
	ALBEDO = grit * albedo_wear * (1.0 - rubber - seam * 0.20 - wet * (mobile ? 0.16 : 0.20)) * repair_tint;
	ALBEDO *= 1.0 - fracture * 0.57 + crack_edge * 0.24;
	ALBEDO *= 1.0 - repair_inlay * 0.20 - cut_seal * 0.30;
	// The substrate remains visible in shallow water; deeper patches attenuate it.
	vec3 attenuation = exp(-submersion * vec3(0.83, 0.59, 0.46) - vec3(0.20));
	ALBEDO = mix(ALBEDO, ALBEDO * attenuation, water);
	AO = 1.0 - edge * 0.18 - seam * 0.10 - covered * 0.17 - fracture * 0.21 * (1.0 - water);

	// Fade normal contrast at grazing angles as the road footprint grows.
	float close_surface = 1.0 - smoothstep(0.065, 0.40, pixel_span);
	vec2 slopes = (texture(grain, detail_uv).rg * 2.0 - 1.0) * (mobile ? 0.17 : 0.25) * close_surface;
	float aggregate_finish = 0.0;
	if (!mobile) {
		vec2 rolling_grain = texture(grain, meters * vec2(0.22, 0.31) + vec2(0.42, 0.77)).rg * 2.0 - 1.0;
		vec2 micro_aggregate = texture(grain, meters * 3.4 + vec2(0.23, 0.64)).rg * 2.0 - 1.0;
		float close_grain = 1.0 - smoothstep(0.022, 0.16, pixel_span);
		slopes += rolling_grain * 0.115 * (1.0 - smoothstep(0.24, 1.25, pixel_span));
		slopes += micro_aggregate * 0.24 * close_grain;
		aggregate_finish = dot(abs(micro_aggregate), vec2(0.075, 0.050)) * close_grain;
	}
	vec2 normal_xy = (slopes + derived_slopes) * (1.0 - wet * 0.44);
	normal_xy *= 1.0 - repair_inlay * 0.17 - cut_seal * 0.58;
	if (water > 0.001) {
		// Long waves move reflections subtly at distance; individual drop normals
		// are resolved up close and filtered when their wavelength is subpixel.
		float cross_ripple = sin(dot(meters, vec2(5.2, 2.7)) - TIME * 1.55);
		float run_ripple = sin(dot(meters, vec2(-3.6, 4.1)) + TIME * 1.88);
		vec2 ripple = vec2(cross_ripple + run_ripple * 0.37, cross_ripple * 0.30 - run_ripple * 0.45)
			* 0.013 * (1.0 - smoothstep(0.10, 0.58, pixel_span));
		float rings_resolved = 1.0 - smoothstep(0.007, 0.027, pixel_span);
		if (rain_ripples * rings_resolved > 0.001) {
			ripple += drop_slope(meters, TIME) * rain_ripples * rings_resolved * 0.082 * (1.0 - covered);
		}
		normal_xy = mix(normal_xy, ripple, water * mix(0.82, 1.0, submersion));
	}
	float asphalt_roughness = clamp(0.79 - wet * 0.34 - track * 0.024 + repairs * 0.07
		+ (1.0 - repair_tint) * 0.20 + aggregate_finish + crack_edge * 0.10 - fracture * 0.05,
		mobile ? 0.33 : 0.24, 0.86);
	asphalt_roughness = mix(asphalt_roughness, 0.22 + 0.14 * (1.0 - wet), cut_seal);
	float water_roughness = mix(0.21, 0.14, submersion) - step(0.0,storm_film)*0.023*storm_film*(1.0-covered) + rain_ripples * 0.016 * (1.0 - covered);
	// A single reflected ray cannot encode unresolved ripple variance at the horizon.
	// Widen the lobe gradually while keeping the standing water reflective at range.
	float unresolved_water = smoothstep(0.13, 1.10, pixel_span);
	water_roughness = sqrt(water_roughness * water_roughness + unresolved_water * 0.017);
	// Residual film also polishes the wheel tracks between standing puddles.
	float track_film = mobile ? 0.0 : wet * (0.28 + 0.55 * track);
	float sealed_roughness = mix(asphalt_roughness, 0.32 + 0.12 * patch, track_film);
	ROUGHNESS = mix(sealed_roughness, water_roughness, water);
	// Pure water is dielectric (IOR ~1.33). The environment supplies the Fresnel
	// response and off-screen radiance; the opaque pass also receives native SSR.
	SPECULAR = mix(mix(0.29, 0.37, wet), 0.35, water);
	CLEARCOAT = mix(wet * (mobile ? 0.15 : 0.26), 0.43, water);
	CLEARCOAT_ROUGHNESS = mix(mix(0.42, 0.32, wet), water_roughness, water);

	if (lane_markings) {
		vec2 markings = marking_coverage(meters, footprint, open_side, weather);
		float painted = clamp(markings.x + markings.y, 0.0, 1.0);
		if (painted > 0.0001) {
			float grain_wear = texture(wear_map, meters * vec2(4.7, 3.3)).g;
			float visible_grain = 1.0 - smoothstep(0.019, 0.14, pixel_span);
			float chips = (1.0 - smoothstep(0.32, 0.49, grain_wear)) * (0.26 + 0.52 * weather) * visible_grain;
			float film = clamp(wet * 0.14 + weather * 0.17 + rubber * 0.22, 0.0, 0.43);
			float reflecting_pigment = painted * (1.0 - chips * 0.67);
			vec3 pigment = mix(white_marking.rgb, yellow_marking.rgb, markings.y / painted);
			pigment *= 1.0 - film;
			ALBEDO = mix(ALBEDO, pigment, reflecting_pigment);
			ROUGHNESS = mix(ROUGHNESS, 0.53 - wet * 0.13, reflecting_pigment * (1.0 - water * 0.58));
			SPECULAR = mix(SPECULAR, 0.36, reflecting_pigment);
			AO = mix(AO, 0.96, reflecting_pigment * 0.74);
			normal_xy *= 1.0 - reflecting_pigment * (1.0 - water) * 0.70;
		}
	}
	if (valid_basis > 1e-22) {
		NORMAL = normalize(NORMAL + across_road * normal_xy.x + down_road * normal_xy.y);
	}

	if (covered > 0.001) {
		// Keep repeated ceiling luminaires visible between the pooled real lights.
		float origin = mix(galleries.x, galleries.z, step(galleries.z - 4.0, meters.y));
		float pitch = max(lamp_layout.x, 1.0);
		float lamp = abs(mod(meters.y - origin - lamp_layout.y + 0.5 * pitch, pitch) - 0.5 * pitch);
		float bank = abs(abs(road_x) - 3.12);
		float lit = (1.0 - smoothstep(0.34, 6.5, lamp)) * (1.0 - smoothstep(0.10, 5.2, bank));
		ALBEDO *= mix(1.0, 0.52, covered);
		EMISSION = vec3(0.69, 0.78, 0.91) * (0.010 + lit * (0.031 + wet * 0.11)) * covered;
	}
	if (storm_film >= 0.0) {
		// Local sky fill keeps night markings readable. Older Compatibility
		// hardware and Mobile never need the missing high-end light pools.
		float sodium = wangan_lamp_lane(meters,52.,14.,-3.1);
		float LED = wangan_lamp_lane(meters,52.,40.,15.4);
		float tunnel_lamps = wangan_lamp_lane(meters,10.,3.4,-2.8)+wangan_lamp_lane(meters,10.,3.4,16.3);
		float night = decorative_lighting();
		float binder_read = mix(0.58,1.34,weather) * (1.0-rubber*.36);
		EMISSION += vec3(.24,.33,.52) * ((.028+.013*wet)*night*(1.0-covered)+.032*covered) * binder_read;
		EMISSION += (vec3(.98,.57,.30)*sodium + vec3(.40,.66,.94)*LED) * night*(1.0-covered)*mix(.070,.136,wet);
		vec3 tunnel_tint = mix(vec3(.47,.74,1.0),vec3(1.0,.64,.34),step(0.5,fract(meters.y/60.0)));
		EMISSION += tunnel_tint*tunnel_lamps*covered*mix(.079,.14,wet);
		EMISSION += wangan_street_glow(world_xz,INV_VIEW_MATRIX[3].xz,clamp(wet*0.42+storm_film*0.64,0.0,1.0),covered,weather)*.24;
	}
	if (storm_film >= 0.0) {
		float strewn = wet_tail(rear_pose)*brake_gain + wet_tail(traffic_pose)*.53;
		EMISSION += vec3(.72,.023,.013)*strewn*(.23+storm_film*.77)*mix(wet,.86,water);
	}

}

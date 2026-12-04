extends SceneTree
## Independent audits on published pool nodes and streamed deck triangles; no generated
## layout is used as the expected answer for repetition, terrain or footprint checks.
const World = preload("res://world.gd")
const Voyage = preload("res://miami_voyage.gd")
const Deck = preload("res://miami_voyage_deck.gd")
const B = Voyage.B
const DEFAULT_SEED := 246810
const CELLS := 201 # 0 through km 52.00, in natural road order
const WAVE_ONE := ["coral_current_hotel", "lavender_tide_hotel", "gilt_sail", "helix_key", "rose_portal", "undertow_club", "signal_yard", "bayline_terraces"]
const WAVE_TWO := ["biscayne_lantern", "blue_note_venue", "golden_hour_rooftop", "hibiscus_sky", "maree_beach_apartments", "oleander_court", "prismatica_nightclub", "sunspin_hotel"]
const WAVE_TWO_SECTORS := {
	"biscayne_lantern": [B.COAST,B.CITY,B.PORT],
	"blue_note_venue": [B.CITY,B.PORT],
	"golden_hour_rooftop": [B.COAST,B.CITY],
	"hibiscus_sky": [B.COAST,B.CITY],
	"maree_beach_apartments": [B.COAST],
	"oleander_court": [B.COAST,B.CITY],
	"prismatica_nightclub": [B.CITY,B.PORT],
	"sunspin_hotel": [B.COAST],
}
const MIN_MODELS := 28
const LOTS := 6
var failure := ""
var histories := [[], [], []]
var seen := {}
var sectors := {}
var counts := [0, 0, 0]
var placements := {}
var active_max := 0
var reset_count := 0
var pool_owners := {}
var chunk_cost_usec := PackedFloat64Array()
var sea_level := 0.0
var previous_rects: Array = []
var samples := []
var mesh_cache := {}
var scale_ranges := {}

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok and failure.is_empty():
		failure = message

func make_world(seed_value: int, low: bool) -> World:
	var world := World.new()
	root.add_child(world)
	# A streamed-only fixture skips World.build(), which normally parents this owned node.
	world.add_child(world._fixed_halos)
	world._night_profile = 0 if low else -1
	world.select_route(true, seed_value, Callable(), null, true)
	var pool: Voyage = world.segment_pool
	pool.set_mobile_material(low)
	for child in pool.get_children():
		if child is MeshInstance3D and child.layers & pool.SEA_LAYER:
			sea_level = child.global_position.y
			break
	return world

func history(model: String, lane: int, index: int) -> void:
	var previous: Array = histories[lane]
	check(model not in previous, "repeat in last three: %s history=%s, row=%d chunk=%d" % [model, previous, lane, index])
	previous.append(model)
	if previous.size() > 3:
		previous.pop_front()

## Project the building's base centre onto the real, curved route polyline rather
## than trusting a stored lot-index field or the order of its scene children.
func station_x(pool: Voyage, index: int, point: Vector3) -> float:
	var best := INF
	var along := 0.0
	var start := float(index * 260)
	var a := pool.itinerary.frame(start).origin
	for row in 26:
		var b := pool.itinerary.frame(start + (row + 1) * 10).origin
		var line := b - a
		var t := clampf((point - a).dot(line) / line.length_squared(), 0.0, 1.0)
		var d := a.lerp(b, t).distance_squared_to(point)
		if d < best:
			best = d
			along = start + (row + t) * 10.0
		a = b
	return along

func floor_y(deck: Deck, p: Vector3) -> float:
	# Vertical segment vs the indexed triangles actually uploaded by deck.fit().
	var width := deck.widths.size()
	var v := deck.vertices
	var high := p + Vector3.UP * 30.0
	var low := p - Vector3.UP * 30.0
	for row in Deck.STRIPS:
		for col in width - 1:
			if col == 4: # land and quay omit the carriageway gap
				continue
			var i := row * width + col
			var j := i + width
			var hit = Geometry3D.segment_intersects_triangle(high, low, v[i], v[j], v[i+1])
			if hit != null:
				return hit.y
			hit = Geometry3D.segment_intersects_triangle(high, low, v[i+1], v[j], v[j+1])
			if hit != null:
				return hit.y
	return -INF

func interval(poly: PackedVector2Array, axis: Vector2) -> Vector2:
	var out := Vector2(INF, -INF)
	for p in poly:
		out.x = minf(out.x, p.dot(axis))
		out.y = maxf(out.y, p.dot(axis))
	return out

func overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for poly: PackedVector2Array in [a, b]:
		for i in 4:
			var axis := (poly[(i + 1) % 4] - poly[i]).orthogonal().normalized()
			var ap := interval(a, axis)
			var bp := interval(b, axis)
			if ap.y < bp.x - .01 or bp.y < ap.x - .01:
				return false
	return true

func inspect_chunk(pool: Voyage, index: int, full: bool) -> Array:
	var slot := posmod(index, pool.tiles.size())
	var tile := pool.tiles[slot]
	var biome := pool.itinerary.chapter(index).x
	var urban := biome in [B.CITY, B.COAST, B.PORT]
	var ground: MultiMesh = pool.foundation_slots[slot]
	var land: Deck = pool.decks[slot][Deck.Surface.QUAY if biome == B.CITY else Deck.Surface.LAND]
	var members := []
	var rectangles := []
	var state := []
	check(tile.transform.is_equal_approx(pool.itinerary.anchor(index)), "chunk frame drift %d" % index)
	check(tile.get_meta("index") == index and tile.visible, "unpublished or wrong active slot %d" % index)
	if full:
		sectors[biome] = true
		if not urban and pool_owners.get(slot,false):
			reset_count += 1
		pool_owners[slot] = urban
	if not urban:
		check(ground.visible_instance_count == 0, "stale foundations chunk %d" % index)
	if biome != B.COAST:
		for palms: MultiMeshInstance3D in pool.palm_slots[slot]:
			check(not palms.visible and palms.multimesh.visible_instance_count == 0, "stale Palm instances chunk %d" % index)
	var board: Label3D = pool.boards[slot]
	if not board.visible:
		check(board.text.is_empty() and board.transform.is_equal_approx(Transform3D.IDENTITY), "stale sign after recycle %d" % index)
	for lane in 2:
		var positions := []
		for lot in LOTS:
			var node: MeshInstance3D = pool.hotel_slots[slot][lot] if lane == 0 else pool.tower_slots[slot][lot]
			check(node.visible == urban and node.get_parent() == tile, "stale building visibility/owner chunk=%d row=%d lot=%d" % [index,lane,lot])
			if not urban:
				check(node.mesh == null and node.transform.is_equal_approx(Transform3D.IDENTITY), "stale hidden mesh/transform chunk %d" % index)
				continue
			if node.mesh == null:
				check(false, "published urban slot has no model chunk=%d row=%d lot=%d" % [index,lane,lot])
				continue
			var path := node.mesh.resource_path
			var model := path.get_file().get_basename()
			var bounds := node.mesh.get_aabb()
			var centre := bounds.get_center()
			centre.y = bounds.position.y
			var base: Vector3 = tile.transform * (node.transform * centre)
			var along := station_x(pool, index, base)
			positions.append([along, model])
			members.append([along, model])
			var pad_id := lot + (LOTS if lane == 0 else 0)
			var pad := read_footing(pool, slot, pad_id)
			state.append([path, node.transform, pad])
			if not full:
				continue
			seen[model] = true
			var districts: Dictionary = placements.get(model,{})
			districts[biome] = int(districts.get(biome,0)) + 1
			placements[model] = districts
			if model in WAVE_TWO:
				check(biome in WAVE_TWO_SECTORS[model], "Wave II model in wrong district: %s chunk %d" % [model,index])
				check(path.begins_with("res://assets/buildings/miami_wave2/") and node.mesh.get_surface_count() == 4, "not the approved Wave II mesh: " + path)
				for surface in 4:
					check(node.mesh.surface_get_material(surface) != null, "missing Wave II surface material: " + path)
			check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "building unexpectedly casts dynamic shadows: " + path)
			check(node.visibility_range_end > 0.0 and (not pool.low or node.visibility_range_end <= 900.0), "unbounded mobile building visibility: " + path)
			var h := node.transform.basis.y.length()
			var r: Vector2 = scale_ranges.get(model, Vector2(INF, -INF))
			scale_ranges[model] = Vector2(minf(h,r.x), maxf(h,r.y))
			check(mesh_cache.get(path,node.mesh) == node.mesh, "mesh not shared: " + model)
			mesh_cache[path] = node.mesh
			var road := pool.itinerary.frame(along)
			var road_local := road.affine_inverse() * base
			# Wave II was authored facing local -Z; Wave I and the original city face +Z.
			var front: Vector3 = (tile.transform.basis * node.transform.basis.z * (-1.0 if model in WAVE_TWO else 1.0)).normalized()
			check(front.dot((road.origin-base).normalized())>.80, "facade faces away from road: %s chunk %d" % [model,index])
			if ground.visible_instance_count <= pad_id or absf(pad.basis.determinant()) <= .001:
				check(false, "missing footing %s chunk %d" % [model,index])
				continue
			var inverse := pad.affine_inverse()
			var rect := PackedVector2Array()
			for c in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)]:
				var corner := Vector3(lerpf(bounds.position.x,bounds.end.x,c.x),bounds.position.y,lerpf(bounds.position.z,bounds.end.z,c.y))
				var foot := node.transform * corner
				var local := inverse * foot
				var slab_top := pad * Vector3(local.x,.5,local.z)
				var y := floor_y(land,foot)
				var bottom := pad * Vector3(local.x,-.5,local.z)
				var absolute := tile.transform * foot
				rect.append(Vector2(absolute.x,absolute.z))
				var corner_at := station_x(pool,index,absolute)
				var corner_frame := pool.itinerary.frame(corner_at)
				var offset: float = (corner_frame.affine_inverse() * absolute).x
				check((offset > Deck.EDGE if road_local.x > 0 else offset < -6.15 - pool.itinerary.extension(corner_at)), "building clips carriageway %s chunk %d" % [model,index])
				if biome == B.CITY and road_local.x > 0:
					var chapter := pool.itinerary.chapter(index)
					var ramp := Deck.ramp_section(corner_at - chapter.y * 260.0, chapter.z * 260.0)
					check(offset > ramp.x + ramp.z, "building clips port ramp %s chunk %d" % [model,index])
				check(foot.distance_to(slab_top) < .003 and absf(local.x)<.501 and absf(local.z)<.501, "unsupported building corner: %s chunk %d pad %d gap=%.4f" % [model,index,pad_id,foot.distance_to(slab_top)])
				check(is_finite(y) and bottom.y-.035 <= y and y <= foot.y+.035, "pad does not intersect dry ground: %s chunk %d floor=%.3f pad=[%.3f,%.3f]" % [model,index,y,bottom.y,foot.y])
				if is_finite(y):
					check((tile.transform * Vector3(foot.x, y, foot.z)).y > sea_level, "under water %s chunk=%d" % [model,index])
			var label := "%s@%d/%d/%d" % [model,index,lane,lot]
			for other: Array in previous_rects + rectangles:
				check(not overlap(rect,other[0]), "footprints overlap: %s and %s" % [label,other[1]])
			rectangles.append([rect,label])
			counts[0] += 1
			counts[1] += 4
		if full:
			positions.sort_custom(func(a,b): return a[0]<b[0])
			for p: Array in positions:
				history(p[1],lane,index)
	if full:
		members.sort_custom(func(a,b): return a[0]<b[0])
		for p: Array in members:
			history(p[1],2,index)
		previous_rects = rectangles
	return state

func read_footing(pool: Voyage, slot: int, instance: int) -> Transform3D:
	# Headless Godot has no GPU readback; use the very same row-major buffer
	# submitted to the MultiMesh, not the placement algorithm's expected output.
	var data: PackedFloat32Array = pool.foundation_buffers[slot]
	var k := instance * 12
	return Transform3D(Basis(Vector3(data[k], data[k+4], data[k+8]), Vector3(data[k+1], data[k+5], data[k+9]), Vector3(data[k+2], data[k+6], data[k+10])), Vector3(data[k+3], data[k+7], data[k+11]))

func compare(peer: Voyage, index: int) -> void:
	var first: Array = samples[index]
	var second := inspect_chunk(peer,index,false)
	check(first.size() == second.size(), "late-join missing buildings at %d" % index)
	for j in mini(first.size(),second.size()):
		var pose: Transform3D = first[j][1]
		var pad: Transform3D = first[j][2]
		check(first[j][0] == second[j][0] and pose.is_equal_approx(second[j][1]) and pad.is_equal_approx(second[j][2]), "same-seed peers disagree chunk=%d lot=%d" % [index,j])
		counts[2] += 1

func _run() -> void:
	var seed_value := DEFAULT_SEED
	var mobile := "--mobile" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = arg.trim_prefix("--seed=").to_int()
	var a := make_world(seed_value,mobile)
	var pool: Voyage = a.segment_pool
	var original := pool.find_children("*", "", true, false)
	var original_meshes := []
	for row in pool.decks:
		original_meshes.append(row[Deck.Surface.ROAD].mesh)
	for i in CELLS:
		# 1.3 m per update = 280.8 km/h at 60 Hz. Exercises both warm-up and recycle.
		var microseconds := Time.get_ticks_usec()
		for sub in 200:
			a.stream_at(i * 260.0 + sub * 1.3)
		# Includes all 200 main-thread stream_at updates, not rendering or the assertions.
		chunk_cost_usec.append(float(Time.get_ticks_usec()-microseconds))
		active_max = maxi(active_max,pool.active_segments)
		samples.append(inspect_chunk(pool,i,true))
		if not failure.is_empty():
			break
	for i in pool.decks.size():
		check(original_meshes[i] == pool.decks[i][Deck.Surface.ROAD].mesh,"deck mesh reallocated")
	check(pool.find_children("*", "", true, false) == original, "pool grew or swapped nodes")
	check(sectors.size()==5 and seen.size()==MIN_MODELS, "missing districts or models: " + str(seen.keys()))
	check(active_max <= (7 if mobile else 12), "visible tile budget exceeded: %d" % active_max)
	check(reset_count >= 20, "not enough urban-to-empty retakes to prove reset: %d" % reset_count)
	for name: String in WAVE_ONE + WAVE_TWO:
		check(seen.has(name), "approved model not encountered: " + name)
		if scale_ranges.has(name):
			var span: Vector2 = scale_ranges[name]
			check(span.y - span.x > .02, "no height variety: " + name)
	for name: String in WAVE_TWO:
		var actual: Dictionary = placements.get(name,{})
		check(actual.size() == WAVE_TWO_SECTORS[name].size(), "Wave II model not seen in each approved district: " + name)
	if failure.is_empty():
		# Descend backwards through the exact same slots after reaching km 52.
		for index in range(CELLS-1,-1,-1):
			a.stream_at(index * 260.0)
			compare(pool,index)
	a.free()
	if failure.is_empty():
		# A separate peer uses the opposite budget and a permuted seek sequence.
		var b := make_world(seed_value,not mobile)
		var peer: Voyage = b.segment_pool
		for n in CELLS:
			var index := posmod(n * 79 + 19, CELLS)
			b.stream_at(index * 260.0)
			compare(peer,index)
		b.select_route(true,seed_value+1,Callable(),null,true)
		var variant := inspect_chunk(peer,0,false)
		check(variant != samples[0], "different seeds failed to change lineup")
		b.free()
	if failure.is_empty():
		var wave2_placements := 0
		for model: String in WAVE_TWO:
			var exact: Dictionary = placements[model]
			var sum := 0
			for n: int in exact.values():
				sum += n
			wave2_placements += sum
			print("WAVE_TWO_COVERAGE model=%s placements=%d by_sector=%s" % [model,sum,exact])
		chunk_cost_usec.sort()
		print("BUILDING_PACK_PASS seed=%d profile=%s km=52.0 chunks=%d sectors=%d models=%d verified_sites=%d wave2_sites=%d footing_corners=%d reverse_seek_model_and_pad_poses=%d resets=%d active_tiles_max=%d headless_stream_200_updates_p95_ms=%.2f" % [seed_value,"mobile-low" if mobile else "pc",CELLS,sectors.size(),seen.size(),counts[0],wave2_placements,counts[1],counts[2],reset_count,active_max,chunk_cost_usec[floori(.95*(chunk_cost_usec.size()-1))]*.001])
		quit(0)
	else:
		push_error(failure)
		quit(1)

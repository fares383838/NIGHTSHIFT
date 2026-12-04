extends SceneTree
## Independent audits on published pool nodes and streamed deck triangles; no generated
## layout is used as the expected answer for repetition, terrain or footprint checks.
const World = preload("res://world.gd")
const Voyage = preload("res://miami_voyage.gd")
const Deck = preload("res://miami_voyage_deck.gd")
const B = Voyage.B
const DEFAULT_SEED := 246810
const CELLS := 201 # 0 through km 52.00, in natural road order
const PACK := ["coral_current_hotel", "lavender_tide_hotel", "gilt_sail", "helix_key", "rose_portal", "undertow_club", "signal_yard", "bayline_terraces"]
var failure := ""
var histories := [[], [], []]
var seen := {}
var sectors := {}
var counts := [0, 0, 0]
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
	check(tile.get_meta("index") == index and tile.visible, "unpublished or wrong active slot %d" % index)
	if full:
		sectors[biome] = true
	for lane in 2:
		var positions := []
		for lot in 6:
			var node: MeshInstance3D = pool.hotel_slots[slot][lot] if lane == 0 else pool.tower_slots[slot][lot]
			check(node.visible == urban and node.get_parent() == tile, "stale building visibility/owner chunk=%d row=%d lot=%d" % [index,lane,lot])
			if not urban:
				check(node.mesh == null and node.transform.is_equal_approx(Transform3D.IDENTITY), "stale hidden mesh/transform chunk %d" % index)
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
			state.append([path, node.transform])
			if not full:
				continue
			seen[model] = true
			var h := node.transform.basis.y.length()
			var r: Vector2 = scale_ranges.get(model, Vector2(INF, -INF))
			scale_ranges[model] = Vector2(minf(h,r.x), maxf(h,r.y))
			check(mesh_cache.get(path,node.mesh) == node.mesh, "mesh not shared: " + model)
			mesh_cache[path] = node.mesh
			var road := pool.itinerary.frame(along)
			var road_local := road.affine_inverse() * base
			var front: Vector3 = (tile.transform.basis * node.transform.basis.z).normalized()
			check(front.dot((road.origin-base).normalized())>.80, "facade faces away from road: %s chunk %d" % [model,index])
			var pad_id := lot + (6 if lane == 0 else 0)
			var pad := read_footing(pool, slot, pad_id)
			check(ground.visible_instance_count > pad_id and absf(pad.basis.determinant())>.001, "missing footing %s chunk %d" % [model,index])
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
				var offset: float = (road.affine_inverse() * absolute).x
				check((offset > 19.55 if road_local.x > 0 else offset < -6.15), "building clips carriageway %s chunk %d" % [model,index])
				check(foot.distance_to(slab_top) < .003 and absf(local.x)<.501 and absf(local.z)<.501, "unsupported building corner: %s chunk %d pad %d gap=%.4f" % [model,index,pad_id,foot.distance_to(slab_top)])
				check(is_finite(y) and bottom.y-.035 <= y and y <= foot.y+.035, "pad does not intersect dry ground: %s chunk %d floor=%.3f pad=[%.3f,%.3f]" % [model,index,y,bottom.y,foot.y])
				if is_finite(y):
					check((tile.transform * Vector3(foot.x, y, foot.z)).y > -3.8, "under water %s chunk=%d" % [model,index])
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
		if not urban:
			check(ground.visible_instance_count == 0, "stale foundations chunk %d" % index)
	return state

func read_footing(pool: Voyage, slot: int, instance: int) -> Transform3D:
	# Headless Godot has no GPU readback; use the very same row-major buffer
	# submitted to the MultiMesh, not the placement algorithm's expected output.
	var data: PackedFloat32Array = pool.foundation_buffers[slot]
	var k := instance * 12
	return Transform3D(Basis(Vector3(data[k], data[k+4], data[k+8]), Vector3(data[k+1], data[k+5], data[k+9]), Vector3(data[k+2], data[k+6], data[k+10])), Vector3(data[k+3], data[k+7], data[k+11]))

func _run() -> void:
	var seed_value := DEFAULT_SEED
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = arg.trim_prefix("--seed=").to_int()
	var a := make_world(seed_value,false)
	var pool: Voyage = a.segment_pool
	var original := pool.find_children("*", "", true, false)
	var original_meshes := []
	for row in pool.decks:
		original_meshes.append(row[Deck.Surface.ROAD].mesh)
	for i in CELLS:
		# 1.3 m per update = 280.8 km/h at 60 Hz. Exercises both warm-up and recycle.
		for sub in 200:
			a.stream_at(i * 260.0 + sub * 1.3)
		samples.append(inspect_chunk(pool,i,true))
		if not failure.is_empty():
			break
	for i in pool.decks.size():
		check(original_meshes[i] == pool.decks[i][Deck.Surface.ROAD].mesh,"deck mesh reallocated")
	check(pool.find_children("*", "", true, false) == original, "pool grew or swapped nodes")
	check(sectors.size()==5 and seen.size()>=20, "missing districts or models: " + str(seen.keys()))
	for name: String in PACK:
		check(seen.has(name), "approved model not encountered: " + name)
		if scale_ranges.has(name):
			var span: Vector2 = scale_ranges[name]
			check(span.y - span.x > .02, "no height variety: " + name)
	a.free()
	if failure.is_empty():
		# A smaller streaming window simulates a low-budget peer. Visit checkpoints
		# in a permutation rather than replaying the first client's stream history.
		var b := make_world(seed_value,true)
		var peer: Voyage = b.segment_pool
		for n in 39:
			var index := posmod(n * 79 + 19, CELLS)
			b.stream_at(index * 260.)
			var first: Array = samples[index]
			var second := inspect_chunk(peer,index,false)
			check(first.size() == second.size(), "late-join missing buildings at %d" % index)
			for j in mini(first.size(),second.size()):
				var pose: Transform3D = first[j][1]
				check(first[j][0] == second[j][0] and pose.is_equal_approx(second[j][1]), "same-seed peers disagree chunk=%d lot=%d" % [index,j])
				counts[2] += 1
		b.select_route(true,seed_value+1,Callable(),null,true)
		var variant := inspect_chunk(peer,0,false)
		check(variant != samples[0], "different seeds failed to change lineup")
		b.free()
	if failure.is_empty():
		print("BUILDING_PACK_PASS seed=%d km=52.0 chunks=%d sectors=%d models=%d verified_sites=%d footing_corners=%d peer_model_poses=%d" % [seed_value,CELLS,sectors.size(),seen.size(),counts[0],counts[1],counts[2]])
		quit(0)
	else:
		push_error(failure)
		quit(1)

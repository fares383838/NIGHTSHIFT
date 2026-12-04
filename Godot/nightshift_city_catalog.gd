extends RefCounted
## Model IDs are global across both rows. A slot never owns a private mesh or
## material: the packed scenes are read once when the Miami pool is prepared.
const LOTS := 6
const SCENES := [
	preload("res://scenes/environment/miami_buildings/ocean_drive_palms.tscn"),
	preload("res://scenes/environment/miami_buildings/surfside_resort.tscn"),
	preload("res://scenes/environment/miami_buildings/south_beach_hotel.tscn"),
	preload("res://scenes/environment/miami_buildings/the_tropics.tscn"),
	preload("res://scenes/environment/miami_buildings/marina_bay.tscn"),
	preload("res://scenes/environment/miami_buildings/flamingo_suites.tscn"),
	preload("res://scenes/environment/miami_buildings/nightshift_pack/coral_current_hotel.tscn"),
	preload("res://scenes/environment/miami_buildings/nightshift_pack/lavender_tide_hotel.tscn"),
	preload("res://scenes/environment/miami_buildings/nightshift_pack/undertow_club.tscn"),
	preload("res://scenes/environment/miami_buildings/nightshift_pack/bayline_terraces.tscn"),
	preload("res://scenes/environment/miami_buildings/nightshift_pack/signal_yard.tscn"),
	preload("res://scenes/environment/financial_district/tidal_exchange.tscn"),
	preload("res://scenes/environment/financial_district/meridian.tscn"),
	preload("res://scenes/environment/financial_district/biscayne_house.tscn"),
	preload("res://scenes/environment/financial_district/prism.tscn"),
	preload("res://scenes/environment/financial_district/azul_court.tscn"),
	preload("res://scenes/environment/financial_district/solstice.tscn"),
	preload("res://scenes/environment/miami_buildings/nightshift_pack/gilt_sail.tscn"),
	preload("res://scenes/environment/miami_buildings/nightshift_pack/rose_portal.tscn"),
	preload("res://scenes/environment/miami_buildings/nightshift_pack/helix_key.tscn"),
	# Append, rather than renumbering the original network-seeded catalog.
	preload("res://assets/buildings/miami_wave2/biscayne_lantern.tscn"),
	preload("res://assets/buildings/miami_wave2/blue_note_venue.tscn"),
	preload("res://assets/buildings/miami_wave2/golden_hour_rooftop.tscn"),
	preload("res://assets/buildings/miami_wave2/hibiscus_sky.tscn"),
	preload("res://assets/buildings/miami_wave2/maree_beach_apartments.tscn"),
	preload("res://assets/buildings/miami_wave2/oleander_court.tscn"),
	preload("res://assets/buildings/miami_wave2/prismatica_nightclub.tscn"),
	preload("res://assets/buildings/miami_wave2/sunspin_hotel.tscn"),
]
enum { BISCAYNE_LANTERN = 20, BLUE_NOTE, GOLDEN_HOUR, HIBISCUS_SKY,
	MAREE_BEACH, OLEANDER_COURT, PRISMATICA, SUNSPIN }
const B = preload("res://miami_voyage_route.gd").Biome
# Draw from distinct palettes, not a repeating six-building playlist. Keep
# at least seven choices per row: three reserved tail pieces + three recent
# spawns can forbid at most six options at any step of the boundary repair.
const FRONT := {
	# Beach apartments, the pastel hotel and terraces on the waterfront;
	# clubs, jazz and rooftop terraces on the neon/financial avenues.
	B.COAST: [0,1,2,3,4,5,6,7,8,9,GOLDEN_HOUR,MAREE_BEACH,OLEANDER_COURT,SUNSPIN],
	B.CITY: [0,1,2,5,7,8,9,10,BLUE_NOTE,GOLDEN_HOUR,OLEANDER_COURT,PRISMATICA],
	B.PORT: [1,3,4,6,8,9,10,BLUE_NOTE,PRISMATICA],
}
const SKY := {
	B.COAST: [11,12,13,15,16,18,19,BISCAYNE_LANTERN,HIBISCUS_SKY],
	B.CITY: [11,12,13,14,15,16,17,18,19,BISCAYNE_LANTERN,HIBISCUS_SKY],
	B.PORT: [11,12,13,14,16,17,18,BISCAYNE_LANTERN],
}
# Brickell has a mixed palette on both curbs, whereas the approved
# South Beach and Port retain the original independent front/skyline decks.
const HIGH_RISE := [11,12,13,14,15,16,17,18,19,BISCAYNE_LANTERN,HIBISCUS_SKY]
const NEON := [2,6,7,8,9,10,BLUE_NOTE,GOLDEN_HOUR,OLEANDER_COURT,PRISMATICA]
const CITY_PODIUMS := [0,1,2,3,4,5,6,7,8,9,10,BLUE_NOTE,GOLDEN_HOUR,OLEANDER_COURT,PRISMATICA]
const CITY_DECK := CITY_PODIUMS + HIGH_RISE
const PORT_TRANSITION_FRONT := [0,1,2,3,4,5,6,7,8,9,10,BLUE_NOTE,PRISMATICA]

var meshes: Array[Mesh] = []
var bounds: Array[AABB] = []
# Wave II is authored along local -Z; legacy kits use +Z. This is placement
# metadata only, so the approved mesh, normals, texture coordinates and
# resources are reused verbatim throughout the world.
var fronts := PackedInt32Array()

func prepare() -> void:
	for id in SCENES.size():
		var model := SCENES[id].instantiate() as MeshInstance3D
		meshes.append(model.mesh)
		bounds.append(model.mesh.get_aabb())
		fronts.append(-1 if id >= BISCAYNE_LANTERN else 1)
		model.free()

static func _shuffle(seed_value: int, index: int, sector: int, frontage: bool) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_value,index,0x484f if frontage else 0x4349))
	var deck := PackedInt32Array((FRONT if frontage else SKY)[sector])
	for i in range(deck.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var saved := deck[i]
		deck[i] = deck[j]
		deck[j] = saved
	return deck

static func order(seed_value: int, index: int, sector: int, prev_index: int,
		prev_sector: int, frontage: bool) -> PackedInt32Array:
	# Keep the raw deck's final three immutable. Thus even a random-access
	# late join can recover the *actual* previous three without replaying
	# the drive (or relying on which chunk the renderer happened to warm).
	var deck := _shuffle(seed_value,index,sector,frontage)
	var prior := _shuffle(seed_value,prev_index,prev_sector,frontage)
	var history := prior.slice(prior.size()-3)
	var result := PackedInt32Array()
	for n in 3:
		for i in deck.size()-3:
			var id := deck[i]
			if not history.has(id):
				result.append(id)
				history.remove_at(0)
				history.append(id)
				break
	result.append_array(deck.slice(deck.size()-3))
	return result

static func _legacy_from_tail(deck: PackedInt32Array, previous: Dictionary,
		sector: int, frontage: bool) -> PackedInt32Array:
	var result := PackedInt32Array()
	for n in deck.size()-3:
		var id := deck[n]
		if not previous.has(id):
			result.append(id)
			if result.size() == 3:
				break
	if result.size() < 3 and sector == B.PORT and frontage:
		# At the first dock beyond the city, both Brickell curbs could have
		# used the same role as this one front row. Extend only the prefix.
		for id: int in PORT_TRANSITION_FRONT:
			if not deck.has(id) and not previous.has(id):
				result.append(id)
				if result.size() == 3:
					break
	assert(result.size() == 3, "Legacy city palette exhausted at the transition")
	result.append_array(deck.slice(deck.size()-3))
	return result


static func _take(rng: RandomNumberGenerator, preferred: Array, reserve: Array, taken: Dictionary) -> int:
	for palette: Array in [preferred,reserve]:
		var begin := rng.randi_range(0,palette.size()-1)
		for n in palette.size():
			var id: int = palette[(begin+n)%palette.size()]
			if not taken.has(id):
				taken[id] = true
				return id
	assert(false, "Brickell palette exhausted")
	return -1


static func _city_selection(seed_value: int,index: int,plan: Dictionary,
		prior_anchors: Dictionary,prior_tail: Dictionary,stop_phase: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_value,index,0x4353))
	var result := [PackedInt32Array(),PackedInt32Array()]
	var rows: Array = plan.rows
	var chapter: Vector3i = plan.chapter
	for row in 2:
		var ids := PackedInt32Array()
		ids.resize(rows[row].size())
		ids.fill(-1)
		result[row]=ids
	var taken := {}
	# Exactly five sites/curb: the last three include its middle site, which
	# must reject the prior curb's last anchor. Anchors are standalone, all
	# remaining tail IDs need just the prior anchors, and the prefix uses all
	# six prior tail IDs. This protects both physical curbs and combined stream.
	for phase in range(stop_phase+1):
		if phase==1:
			taken.merge(prior_anchors)
		elif phase==2:
			taken.merge(prior_tail)
		for row in 2:
			var ids: PackedInt32Array = result[row]
			for n in rows[row].size():
				var remaining: int = ids.size()-1-n
				var kind := 0 if remaining==0 else (1 if remaining<=2 else 2)
				if kind!=phase:
					continue
				var site: Vector3 = rows[row][n]
				var distance := (index-chapter.y)*260.0+site.x
				var edge := minf(distance,chapter.z*260.0-distance)
				var downtown := smoothstep(85.0,480.0,edge)
				# Last visible tail is low on approach to the next district.
				# The next coastal/port skyline keeps its own untouched palette.
				var final_podiums := phase<=1 and index+1==chapter.y+chapter.z
				var high := rng.randf()<downtown*.89 and not final_podiums
				ids[n]=_take(rng,HIGH_RISE if high else NEON,
					CITY_PODIUMS if final_podiums else CITY_DECK,taken)
			result[row]=ids
	return result


static func _as_set(ids: Array) -> Dictionary:
	var selected := {}
	for row: PackedInt32Array in ids:
		for id in row:
			if id>=0:
				selected[id]=true
	return selected


static func anchors(seed_value: int,index: int,plan: Dictionary) -> Dictionary:
	if plan.sector==B.CITY:
		return _as_set(_city_selection(seed_value,index,plan,{},{},0))
	var selected := {}
	for frontage: bool in [false,true]:
		selected[_shuffle(seed_value,index,plan.sector,frontage)[-1]]=true
	return selected


static func tail(seed_value: int,index: int,plan: Dictionary,prior_anchors: Dictionary) -> Dictionary:
	if plan.sector==B.CITY:
		return _as_set(_city_selection(seed_value,index,plan,prior_anchors,{},1))
	var selected := {}
	for frontage: bool in [false,true]:
		var raw := _shuffle(seed_value,index,plan.sector,frontage)
		for id in raw.slice(raw.size()-3):
			selected[id]=true
	return selected


static func assign_buildings(seed_value: int,index: int,plan: Dictionary,
		prior_anchors: Dictionary,prior_tail: Dictionary) -> Array:
	if plan.sector==B.CITY:
		return _city_selection(seed_value,index,plan,prior_anchors,prior_tail,2)
	var skyline := _legacy_from_tail(_shuffle(seed_value,index,plan.sector,false),prior_tail,plan.sector,false)
	var front := _legacy_from_tail(_shuffle(seed_value,index,plan.sector,true),prior_tail,plan.sector,true)
	return [skyline,front]

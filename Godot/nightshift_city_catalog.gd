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
]
const B = preload("res://miami_voyage_route.gd").Biome
# Draw from distinct palettes, not a repeating six-building playlist. Keep
# at least seven choices per row: three reserved tail pieces + three recent
# spawns can forbid at most six options at any step of the boundary repair.
const FRONT := {
	B.COAST: [0,1,2,3,4,5,6,7,8,9],
	B.CITY: [0,1,2,5,7,8,9,10],
	B.PORT: [1,3,4,6,8,9,10],
}
const SKY := {
	B.COAST: [11,12,13,15,16,18,19],
	B.CITY: [11,12,13,14,15,16,17,18,19],
	B.PORT: [11,12,13,14,16,17,18],
}
var meshes: Array[Mesh] = []
var bounds: Array[AABB] = []

func prepare() -> void:
	for scene: PackedScene in SCENES:
		var model := scene.instantiate() as MeshInstance3D
		meshes.append(model.mesh)
		bounds.append(model.mesh.get_aabb())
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

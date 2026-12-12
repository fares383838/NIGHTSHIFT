extends RefCounted
## Six pooled parcels per 260 m frontage. Only the chosen meshes are drawn.
const LOTS := 6
const DIRECTORY := "res://scenes/environment/miami_atelier/"
const HOTELS := ["ocean_drive_palms", "surfside_resort", "south_beach_hotel",
	"the_tropics", "marina_bay", "flamingo_suites", "calypso", "mirage", "lumina", "alba", "marea"]
const TOWERS := ["tidal_exchange", "meridian", "biscayne_house", "prism", "azul_court",
	"solstice", "aurora", "vela", "cascada", "axis"]
const LEGACY := 6
var hotels: Array[Mesh] = []
var towers: Array[Mesh] = []
var plantings := {}
var gardens := []
var glass := load(DIRECTORY+"glass.tres") as ShaderMaterial
var tubes := load(DIRECTORY+"light.tres") as ShaderMaterial

func _init() -> void:
	_load_models(HOTELS, "miami_buildings", hotels)
	_load_models(TOWERS, "financial_district", towers)

func _load_models(names: Array, original: String, meshes: Array[Mesh]) -> void:
	for i in names.size():
		var directory := "res://scenes/environment/"+original+"/" if i<LEGACY else DIRECTORY
		var scene := load(directory+names[i]+".tscn") as PackedScene
		var model := scene.instantiate() as MeshInstance3D
		meshes.append(model.mesh)
		# The road handles collisions. Keep off-road physics bodies out of the active scene.
		var points: Array[Transform3D] = []
		for child in model.get_children():
			if child is MeshInstance3D:
				points.append(child.transform)
		plantings[model.mesh] = points
		model.free()

func make_row(tile: Node3D) -> Array[MeshInstance3D]:
	var row: Array[MeshInstance3D] = []
	for i in LOTS:
		var model := MeshInstance3D.new()
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(model)
		row.append(model)
	return row

func add_garden(tile: Node3D, prototypes: Array[MultiMesh]) -> void:
	var batches: Array[MultiMeshInstance3D] = []
	for prototype in prototypes:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = prototype.mesh
		# At most ten palms per building, distributed over the three species.
		batch.instance_count = 2*LOTS*4
		batch.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(node)
		batches.append(node)
	gardens.append(batches)

func plant(slot: int, frontage: Array, skyline: Array) -> void:
	var batches: Array = gardens[slot]
	var counts := Vector3i.ZERO
	for row in [frontage,skyline]:
		for model: MeshInstance3D in row:
			if not model.visible:
				continue
			var points: Array = plantings[model.mesh]
			for i in points.size():
				var species := i%3
				var batch: MultiMesh = batches[species].multimesh
				batch.set_instance_transform(counts[species],model.transform*points[i])
				counts[species]+=1
	for i in 3:
		batches[i].multimesh.visible_instance_count = counts[i]

func lighting(dusk: float) -> void:
	glass.set_shader_parameter("night",lerpf(.18,1.,dusk))
	tubes.set_shader_parameter("gain",lerpf(2.5,4.6,dusk))

func set_ranges(mobile: bool, low: bool) -> void:
	for row in gardens:
		for node: MultiMeshInstance3D in row:
			node.visibility_range_end = (160. if low else 280.) if mobile else 520.

static func _shuffle(deck: PackedInt32Array, rng: RandomNumberGenerator) -> void:
	for i in range(deck.size()-1,0,-1):
		var other := rng.randi_range(0,i)
		var tmp := deck[i]
		deck[i] = deck[other]
		deck[other] = tmp

static func _draw(seed_value: int, index: int, skyline: bool) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_value,index,0x4349 if skyline else 0x484f))
	var classic := PackedInt32Array(range(LEGACY))
	var new_models := PackedInt32Array(range(LEGACY,TOWERS.size() if skyline else HOTELS.size()))
	_shuffle(classic,rng)
	_shuffle(new_models,rng)
	var count := rng.randi_range(3,4)
	var deck := new_models.slice(0,count)
	deck.append_array(classic.slice(0,LOTS-count))
	_shuffle(deck,rng)
	return deck

static func order(seed_value: int, index: int, previous: int, skyline: bool) -> PackedInt32Array:
	var deck := _draw(seed_value,index,skyline)
	var before := _draw(seed_value,previous,skyline)
	# Preserve the last two entries for deterministic reverse travel and late joins.
	# City lots alternate sides, so also protect neighbours two parcels apart.
	for i in 2:
		if deck[i]==before[-1] or deck[i]==before[-2]:
			for j in range(2,LOTS-2):
				if deck[j]!=before[-1] and deck[j]!=before[-2]:
					var tmp := deck[i]
					deck[i] = deck[j]
					deck[j] = tmp
					break
	return deck

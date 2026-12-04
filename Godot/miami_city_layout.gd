extends RefCounted
## Pure road-space plans. Buildings, streets and open space share these
## reservations; nothing may be packed into the vehicle carriageway.
const Route = preload("res://miami_voyage_route.gd")
const Deck = preload("res://miami_voyage_deck.gd")
const B = Route.Biome
const FORMS := [
	Vector3i(3,3,4), Vector3i(2,4,4), Vector3i(4,2,4),
	Vector3i(3,4,3), Vector3i(4,3,3),
]

static func height_envelope(chapter: Vector3i, index: int, station: float) -> float:
	var along := (index - chapter.y) * Route.LENGTH + station
	var edge := minf(along, chapter.z * Route.LENGTH - along)
	return smoothstep(25.0, 480.0, edge)

static func geometry(seed_value: int, index: int, chapter: Vector3i) -> Dictionary:
	var streets: Array[Vector3] = []
	var plazas: Array[Vector3] = []
	var blocks: Array[Vector2] = []
	var rows := [[], []]
	var plan := {"sector":chapter.x, "chapter":chapter, "streets":streets,
		"plazas":plazas, "blocks":blocks, "rows":rows}
	if chapter.x not in [B.COAST,B.CITY,B.PORT]:
		return plan
	if chapter.x != B.CITY:
		# Keep the six existing positions outside Brickell. The generator
		# samples size, depth, height, station jitter and setback in order.
		for row in 2:
			var legacy := RandomNumberGenerator.new()
			legacy.seed=hash(Vector3i(seed_value,index,0x4c54 if row==1 else 0x5044))
			for n in 6:
				for component in 3:
					legacy.randf()
				var at := (n+.5)*Route.LENGTH/6.0+legacy.randf_range(-2.2,2.2)
				rows[row].append(Vector3(at,32.0 if row==1 else 29.0,-1.0))
				legacy.randf()
		return plan
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_value,index,0x5351))

	var span := float(chapter.z) * Route.LENGTH
	var section := float(index - chapter.y) * Route.LENGTH
	var cuts: Array[Vector3] = []
	for nominal: float in [84.0, 174.0]:
		var station := nominal + rng.randf_range(-5.0,5.0)
		var width := rng.randf_range(10.0,12.0)
		var clearance := minf(Deck.ramp_section(section+station-width*.5,span).y,
			Deck.ramp_section(section+station+width*.5,span).y) - .64 - Deck.CITY_GRADE
		cuts.append(Vector3(station,width,1.0 if clearance >= 4.8 else 0.0))
	streets.assign(cuts)
	# Nothing packed against the sidewalk line of an east/west connection.
	var a := cuts[0]
	var b := cuts[1]
	var margin := 3.75
	blocks.assign([Vector2(7.5,a.x-a.y*.5-margin),
		Vector2(a.x+a.y*.5+margin,b.x-b.y*.5-margin),
		Vector2(b.x+b.y*.5+margin,Route.LENGTH-7.5)])
	var form: Vector3i = FORMS[rng.randi_range(0,FORMS.size()-1)]
	var first_left := rng.randf() < .5
	var reserved_plaza := false
	for group in 3:
		var bounds := blocks[group]
		var count := form[group]
		var left := floori(count*.5)
		if count == 3 and first_left:
			left += 1
		if count == 3:
			first_left = not first_left
		for row in 2:
			var slots := left if row == 0 else count-left
			var width := (bounds.y-bounds.x) / 2.0
			var square := slots == 1 and not reserved_plaza
			if square:
				reserved_plaza = true
				var square_first := rng.randf() < .5
				rows[row].append(Vector3(bounds.x + width * (1.5 if square_first else .5),
					minf(width-4.0,31.0),group))
				plazas.append(Vector3(bounds.x + width * (.5 if square_first else 1.5),
					minf(width-5.0,25.0),-1.0 if row == 0 else 1.0))
			elif slots == 1:
				rows[row].append(Vector3((bounds.x+bounds.y)*.5+rng.randf_range(-2.2,2.2),32.0,group))
			else:
				for bay in 2:
					rows[row].append(Vector3(bounds.x + (bay+.5)*width+rng.randf_range(-1.0,1.0),
						minf(width-5.0,32.0),group))
	return plan

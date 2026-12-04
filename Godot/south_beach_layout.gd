extends RefCounted
## Pure South Beach itinerary. Stations are metres within a 260m chunk;
## coast plans never read streamed neighbors or share a mutable random state.
const Route = preload("res://miami_voyage_route.gd")
const WALL_X := -18.12
const WALL_OPENING := 4.60
const BOARDWALK_X := -19.20
const BOARDWALK_LENGTH := 7.60


static func _add(plan:Array[Dictionary],kind:String,variant:int,at:float,x:float,
		yaw := 0.0, size := 1.0, length := 8.0) -> void:
	plan.append({"kind":kind,"variant":variant,"at":at,"x":x,
		"yaw":yaw,"size":size,"length":length})


static func _continuous_wall(plan:Array[Dictionary], from:float, to:float, variant:int) -> void:
	# Short, equal spans track bends, with a negligible joint overlap. The
	# separation at a boardwalk is reserved by the same plan, not screened.
	var pieces := ceili((to-from)/11.0)
	if pieces <= 0:
		return
	var piece := (to-from)/pieces
	for n in pieces:
		_add(plan,"wall",variant,from+(n+.5)*piece,WALL_X,0.0,1.0,piece+.085)


static func _dry_shelf(station: float, number: int, length: int, clearance: float) -> float:
	# Leave each broad footprint on the flat shelf, not spanning two
	# slopes in the 60m shoreline transitions. Small props can still sample
	# the tapered grade individually.
	return clampf(station,60.0+clearance if number==0 else 0.0,
		Route.LENGTH-60.0-clearance if number+1==length else Route.LENGTH)


static func build(seed_value:int,index:int,chapter:Vector3i) -> Array[Dictionary]:
	var plan:Array[Dictionary] = []
	if chapter.x != Route.Biome.COAST:
		return plan
	var number := index-chapter.y
	var group := floori(float(chapter.y)/Route.GROUP)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_value,index,0x5342))
	var color_phase := posmod(hash(Vector2i(seed_value,0x4245)),4)
	var club_lane := posmod(hash(Vector2i(seed_value,0x434c)),3)
	var club_this_tile := posmod(number,3)==club_lane
	var beach_game := posmod(number+1,3)==club_lane
	# Coast begins each 40-chunk itinerary and is 7, 8 or 9 chunks long.
	# Adding one to the color per itinerary excludes all possible previous
	# end colors (length-1 is 6, 7 or 8), in either travel direction.
	var hut_variant := posmod(color_phase+group+number,4)

	# Alternate the spent/open sides of three broad pockets instead of
	# lining the beach with continuous props. The quiet sector stays clear.
	var stops := [46.0+rng.randf_range(-4.2,4.2),126.0+rng.randf_range(-4.8,4.8),
		225.0+rng.randf_range(-4.0,4.0)]
	var rotation := posmod(number+group+color_phase,3)
	var guard_at:float = stops[rotation]
	var activity_at:float = stops[(rotation+1)%3]
	var open_at:float = stops[(rotation+2)%3]
	_add(plan,"lifeguard",hut_variant,_dry_shelf(guard_at,number,chapter.z,6.0),rng.randf_range(-26.8,-25.1),
		rng.randf_range(-.10,.10),rng.randf_range(.96,1.04))
	if club_this_tile:
		# There are exactly two or three clubs per coast chapter. Stride
		# three per itinerary differs from its final possible ranks 1 and 2.
		var rank := floori(float(number-club_lane)/3.0)
		var club_variant := posmod(color_phase+3*group+rank,4)
		_add(plan,"lounge",club_variant,_dry_shelf(activity_at,number,chapter.z,10.0),rng.randf_range(-28.2,-26.8),
			rng.randf_range(-.035,.035),rng.randf_range(.97,1.015))
	elif beach_game:
		_add(plan,"volleyball",posmod(color_phase+number,3),_dry_shelf(activity_at,number,chapter.z,10.0),rng.randf_range(-27.5,-26.6),
			rng.randf_range(-.075,.075),rng.randf_range(.91,.97))
	else:
		_add(plan,"loungers",posmod(color_phase+number+1,4),activity_at,rng.randf_range(-26.1,-24.4),
			rng.randf_range(-.22,.22),rng.randf_range(.89,.99))

	# Follow the existing painted cycle crossings. Both timber accesses
	# extend seaward from the pedestrian side, never across Ocean Drive.
	var entrances := [25.0,145.0] if posmod(number+color_phase,2)==0 else [85.0,205.0]
	var forward_palms := _dry_shelf(open_at+12.0,number,chapter.z,8.0)
	var back_palms := _dry_shelf(open_at-12.0,number,chapter.z,8.0)
	var passed := minf(absf(forward_palms-entrances[0]),absf(forward_palms-entrances[1]))
	var behind := minf(absf(back_palms-entrances[0]),absf(back_palms-entrances[1]))
	var toward := 1.0 if passed>behind else -1.0
	_add(plan,"palms",posmod(color_phase+number+group,3),forward_palms if toward>0.0 else back_palms,
		rng.randf_range(-24.7,-23.4),rng.randf_range(-.22,.22),rng.randf_range(.68,.81))
	if rng.randf()<.70:
		_add(plan,"loungers",posmod(color_phase+number+2,4),open_at-toward*10.0,
			rng.randf_range(-28.8,-27.4),rng.randf_range(-.26,.26),rng.randf_range(.88,.97))

	var before := .65 if number==0 else 0.0
	var wall_style := posmod(color_phase,3)
	for n in entrances.size():
		var at:float = entrances[n]
		_continuous_wall(plan,before,at-WALL_OPENING*.5,wall_style)
		_add(plan,"boardwalk",posmod(color_phase+n,3),at,BOARDWALK_X,0.0,1.0,BOARDWALK_LENGTH)
		before=at+WALL_OPENING*.5
		for side:float in [-1,1]:
			_add(plan,"lamp",posmod(color_phase+n,3),at+side*3.85,-16.38,0.0,0.92)
			_add(plan,"bench",posmod(color_phase+n+(1 if side>0.0 else 0),3),at+side*7.40,
				-16.65,PI,0.93)
			_add(plan,"shrubs",posmod(color_phase+n+group,3),at+side*5.2,-20.3,
				rng.randf_range(-.38,.38),rng.randf_range(.76,.92))
	var wall_end := Route.LENGTH-.65 if number+1==chapter.z else Route.LENGTH
	_continuous_wall(plan,before,wall_end,wall_style)
	_add(plan,"shrubs",posmod(color_phase+group+number,3),open_at,-21.0,
		rng.randf_range(-.5,.5),rng.randf_range(.76,.92))
	_add(plan,"lamp",posmod(color_phase+number,3),open_at,-16.18,0.0,.90)

	# A handful of distant silhouettes, not a row of boats by the bathing
	# area. All extents stay seaward of 125m even after the small heading yaw.
	if posmod(number+color_phase,2)==0:
		_add(plan,"yacht",posmod(color_phase+group+floori(number*.5),3),
			rng.randf_range(89.0,195.0),rng.randf_range(-158.0,-138.0),
			rng.randf_range(-.43,.43),rng.randf_range(.92,1.05))
		if posmod(number+color_phase,4)==0:
			_add(plan,"yacht",posmod(color_phase+group+floori(number*.5)+1,3),
				rng.randf_range(43.0,79.0),rng.randf_range(-226.0,-199.0),
				rng.randf_range(-.74,-.45),rng.randf_range(.90,1.04))
	return plan

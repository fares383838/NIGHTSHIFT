extends "res://route_generator.gd"
## Absolute station drives the itinerary. World coordinates stay within the LAN
## snapshot envelope; each subsequent traverse gets new scenery and curvature.
enum Biome { COAST, BRIDGE, TUNNEL, CITY, PORT }
const NAMES := ["OCEAN DRIVE", "CAUSEWAY BRIDGE", "HARBOR TUNNEL", "FINANCIAL DISTRICT", "PORT OF MIAMI"]
const LANES := [3, 4, 3, 5, 4]
const GROUP := 40
const STEP := 10
const ROWS := 26
var chapters := {}
var samples := {}

func reset(seed_value: int, director := Callable()) -> void:
	super.reset(seed_value, director)
	chapters.clear()
	samples.clear()

func chapter(index: int) -> Vector3i:
	# One itinerary always spans 40 chunks. This permits direct late joins
	# and backwards travel without replaying every earlier RNG decision.
	var group := floori(float(index) / GROUP)
	if not chapters.has(group):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(_seed, group))
		var order := [0,1,2,3,4]
		var lengths := [7,8,7,9,9]
		for i in range(4,0,-1):
			var j := rng.randi_range(0,i)
			var tmp: int = lengths[i]
			lengths[i] = lengths[j]
			lengths[j] = tmp
		if group != 0:
			# A coastal landfall separates successive itineraries.
			for i in range(4,1,-1):
				var j := rng.randi_range(1,i)
				var tmp: int = order[i]
				order[i] = order[j]
				order[j] = tmp
		var cells: Array[Vector3i] = []
		for sector in range(5):
			var start := group * GROUP + cells.size()
			for j in lengths[sector]:
				cells.append(Vector3i(order[sector], start, lengths[sector]))
		if chapters.size() >= 6:
			chapters.erase(chapters.keys()[0])
		chapters[group] = cells
	return chapters[group][posmod(index,GROUP)]

func variant(index: int) -> int:
	return posmod(index,2)*2 + (hash(Vector2i(_seed,index)) & 1)

func kind(index: int) -> int:
	return [6,4,3,5,7][chapter(index).x]

func extension(at: float) -> float:
	var ch := chapter(floori(at/LENGTH))
	var previous := chapter(ch.y-1)
	var blend := smoothstep(0, LENGTH, at-ch.y*LENGTH)
	return 3.5 * (lerpf(LANES[previous.x], LANES[ch.x], blend)-3.0)

func _point(at: float) -> Vector3:
	var index := floori(at/LENGTH)
	var local := at-index*LENGTH
	var ch := chapter(index)
	var dist := at-ch.y*LENGTH
	var taper := smoothstep(0,600,dist)*smoothstep(0,600,ch.z*LENGTH-dist)
	var y := 0.0
	if ch.x == Biome.BRIDGE:
		y = 21*taper
	elif ch.x == Biome.TUNNEL:
		y = -2.45*taper
	# An independent lateral spline changes even when the bounded map crosses
	# its coordinate origin after 33 km. The port straightens between its ramps.
	var span := 780.0
	var knot := floori(at/span)
	var a := float(hash(Vector2i(_seed,knot)) % 9401)*.01 - 47.0
	var b := float(hash(Vector2i(_seed,knot+1)) % 9401)*.01 - 47.0
	var offset := lerpf(a,b,smoothstep(0,1,(at-knot*span)/span))
	if ch.x == Biome.PORT:
		offset *= 1.0-taper
	y += .7*sin(at*.0021 + (_seed & 31))
	var reference := super.anchor(index) * local_frame(0,section_at(index),local)
	return reference * Vector3(offset,y,0)

func frame(at: float) -> Transform3D:
	var index := floori(at/LENGTH)
	if not samples.has(index):
		var poses: Array[Transform3D] = []
		for j in ROWS+1:
			var s := (index*ROWS+j)*float(STEP)
			var direction := (_point(s+0.5)-_point(s-0.5)).normalized()
			var right := direction.cross(Vector3.UP).normalized()
			poses.append(Transform3D(Basis(right,right.cross(direction),-direction),_point(s)))
		if samples.size() >= 48:
			samples.erase(samples.keys()[0])
		samples[index] = poses
	var u := (at-index*LENGTH)/STEP
	var j := clampi(floori(u),0,ROWS-1)
	var poses: Array = samples[index]
	var one: Transform3D = poses[j]
	var two: Transform3D = poses[j+1]
	var t := u-j
	return Transform3D(Basis(one.basis.x.lerp(two.basis.x,t),one.basis.y.lerp(two.basis.y,t),one.basis.z.lerp(two.basis.z,t)),one.origin.lerp(two.origin,t))

func anchor(index: int) -> Transform3D:
	return frame(index*LENGTH)

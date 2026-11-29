extends RefCounted
## Stations are longitudinal metres on the highway axis. Geometry stays in a
## bounded frame even when the session odometer has accumulated many circuits.
const LENGTH := 260.0 # 20 complete cycles of the Wangan road markings.
enum Section { STRAIGHT, ENTRY, ARC, EXIT }
const STRAIGHTS := 16
const CURVES := 16
const QUARTER := STRAIGHTS + CURVES
const SEGMENTS := QUARTER * 4
const RADIUS := LENGTH * (CURVES - 1) / (PI * 0.5)
const CYCLE := LENGTH * SEGMENTS
const MAX_BANK := 0.014
const QUADRATURE_NODES := [0.1127016654, 0.5, 0.8872983346]
const QUADRATURE_WEIGHTS := [0.2777777778, 0.4444444444, 0.2777777778]
const TITLES := ["LIGNE DROITE", "COURBE OUEST", "COURBE EST", "TUNNEL",
	"PONT À HAUBANS", "ÉCHANGEUR", "FRONT DE MER", "VIADUC URBAIN"]
const SWAY := [0.0, -0.62, 0.62, 0.0, 0.0, -0.25, 0.25, 0.15]
const RISE := [0.0, 0.50, 0.56, -1.1, 1.8, 0.85, 0.45, 1.2]
const SPEED_BIAS := [1.0, -0.8, -0.8, -2.0, 0.5, -2.0, 1.5, -1.0]
var _seed := 0
var _director := Callable()
var _order := PackedInt32Array()
var _decks: Dictionary = {}
var _frames: Array[Transform3D] = []
var _compatible := PackedByteArray()

func _init() -> void:
	var quarter: Array[Transform3D] = []
	var frame := Transform3D.IDENTITY
	for index in QUARTER:
		quarter.append(frame)
		var section := section_at(index)
		var end := local_frame(0, section, LENGTH)
		# The bank changes surface heights. It is not part of the rigid
		# transform used to connect one centreline to the next.
		var yaw := -heading_at(section, LENGTH)
		frame *= Transform3D(Basis(Vector3.UP, yaw), end.origin)
	var corner := frame.origin
	var anchor_offset := Vector3.ZERO
	for quadrant in 4:
		var rotation := Basis(Vector3.UP, -quadrant * PI * 0.5)
		var quadrant_frame := Transform3D(rotation, anchor_offset)
		for piece in quarter:
			_frames.append(quadrant_frame * piece)
		anchor_offset += rotation * corner
	for k in TITLES.size():
		var fits := true
		for section in Section.values():
			for s: float in [0.0, LENGTH]:
				fits = fits and local_frame(k, section, s).is_equal_approx(local_frame(0, section, s))
		_compatible.append(int(fits))
		if not fits:
			push_error("Incompatible road segment: " + str(TITLES[k]))
	reset(0)


func reset(session_seed: int, director: Callable = Callable()) -> void:
	_director = director
	_seed = session_seed
	_decks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	# Each half contains an open stretch and destinations with distinct
	# silhouettes. The same kind stays in its half, including on reversals.
	var bend := 1 + rng.randi_range(0, 1)
	_order = PackedInt32Array([0, bend, 5, 3, 3 - bend, 7, 4, 6])

func kind(index: int) -> int:
	if index >= 0 and _director.is_valid():
		var directed: int = _director.call(index, _order)
		return directed if _compatible[directed] else 0
	var deck := index >> 3
	if not _decks.has(deck):
		# Two disjoint half-decks give every motif at least four other
		# pieces before it can repeat, including across deck boundaries.
		var order := _order.duplicate()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(_seed, deck & 0x7fffffff, deck >> 31))
		for start in [0, 4]:
			for i in range(start + 3, start, -1):
				var j := rng.randi_range(start, i)
				var tmp := order[i]
				order[i] = order[j]
				order[j] = tmp
		if _decks.size() >= 10:
			_decks.erase(_decks.keys()[0])
		_decks[deck] = order
	var candidate: int = _decks[deck][index & 7]
	return candidate if _compatible[candidate] else 0

func sign_variant(index: int) -> int:
	return hash(Vector3i(_seed, index & 0x7fffffff, index >> 31)) % 4

static func section_at(index: int) -> int:
	var n := posmod(index, QUARTER)
	if n < STRAIGHTS:
		return Section.STRAIGHT
	if n == STRAIGHTS:
		return Section.ENTRY
	if n == QUARTER - 1:
		return Section.EXIT
	return Section.ARC


static func heading_at(section: int, s: float) -> float:
	match section:
		Section.ENTRY:
			return s * s / (2.0 * LENGTH * RADIUS)
		Section.ARC:
			return s / RADIUS
		Section.EXIT:
			return s * (1.0 - s / (2.0 * LENGTH)) / RADIUS
	return 0.0


static func curvature_at(section: int, s: float) -> float:
	match section:
		Section.ENTRY:
			return s / (LENGTH * RADIUS)
		Section.ARC:
			return 1.0 / RADIUS
		Section.EXIT:
			return (1.0 - s / LENGTH) / RADIUS
	return 0.0


static func local_frame(k: int, section: int, s: float) -> Transform3D:
	var angle := heading_at(section, s)
	var sn := sin(angle)
	var cs := cos(angle)
	var dir := Vector3(sn, 0, -cs)
	var axis := Vector3(cs, 0, sn)
	var curvature := curvature_at(section, s)
	var center := Vector3(0, 0, -s)
	if section == Section.ARC:
		center = Vector3(RADIUS * (1.0 - cs), 0, -RADIUS * sn)
	elif section != Section.STRAIGHT:
		var x := 0.0
		var z := 0.0
		for node in 3:
			var sample := heading_at(section, s * QUADRATURE_NODES[node])
			x += sin(sample) * QUADRATURE_WEIGHTS[node]
			z -= cos(sample) * QUADRATURE_WEIGHTS[node]
		center = Vector3(x * s, 0, z * s)
	var wave := sin(PI * s / LENGTH)
	var shape := wave ** 4
	var slope := 4.0 * PI / LENGTH * wave ** 3 * cos(PI * s / LENGTH)
	var sway := float(SWAY[k]) * (1.0 if section == Section.STRAIGHT else 0.5)
	var shift := sway * shape
	center += axis * shift + Vector3.UP * float(RISE[k]) * shape
	dir = (dir * (1.0 - shift * curvature) + axis * sway * slope
		+ Vector3.UP * float(RISE[k]) * slope).normalized()
	axis = dir.cross(Vector3.UP).normalized()
	# Keep the lateral axis exactly one metre in plan. Only height is
	# added at the edge, so all lane widths and lateral collisions agree.
	var bank := MAX_BANK * curvature * RADIUS
	return Transform3D(Basis(axis + Vector3.UP * bank, axis.cross(dir), -dir), center)


func anchor(index: int) -> Transform3D:
	return _frames[posmod(index, SEGMENTS)]


func frame(at: float) -> Transform3D:
	var index := floori(at / LENGTH)
	return anchor(index) * local_frame(kind(index), section_at(index), at - index * LENGTH)


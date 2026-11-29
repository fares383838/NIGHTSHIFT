extends RefCounted

enum Ambiance { OPEN, DARK, WATERFRONT, URBAN }
const GROUPS := [Ambiance.OPEN, Ambiance.OPEN, Ambiance.OPEN, Ambiance.DARK,
	Ambiance.WATERFRONT, Ambiance.URBAN, Ambiance.WATERFRONT, Ambiance.URBAN]
const COLORS := [Color("#ffcc9c"), Color("#a5b9ef"), Color("#99d6ff"), Color("#edd0ff")]
const POWER := [3.25, 2.75, 3.1, 3.7]
const FOG_RANGE := [1.0, 0.77, 1.15, 0.89]
const TRANSITION_WEIGHTS := [
	[0.58, 0.73, 1.80, 2.2],
	[2.50, 0.02, 1.76, 0.62],
	[2.36, 0.75, 0.60, 1.1],
	[1.32, 1.50, 2.0, 0.55]
]
const AMBIENT_SCALE := [1.06, 0.76, 0.95, 1.12]
const FOG_COLORS := [Color("#595373"), Color("#323b58"), Color("#384e75"), Color("#664961")]

static func transition(route, at: float, length: float) -> Vector2i:
	var current := floori(at / length)
	var neighbor := current - 1 if fposmod(at, length) < length * 0.5 else current + 1
	return Vector2i(group(route.kind(current)), group(route.kind(maxi(0, neighbor))))

static func group(kind: int) -> int:
	return GROUPS[kind]

static func weight(kind: int, previous: int, memory, opening: bool) -> float:
	var zone := group(kind)
	var weight := 1.0
	if previous >= 0:
		weight *= TRANSITION_WEIGHTS[group(previous)][zone]
	var matches := 0
	if opening and memory != null:
		for entry: Vector2i in memory.sectors:
			matches += int(group(entry.y) == zone)
		weight /= 1.0 + 0.16 * matches
		if memory.alert >= 2 or memory.best_combo >= 7:
			if zone == Ambiance.OPEN or zone == Ambiance.WATERFRONT:
				weight *= 1.8
			elif zone == Ambiance.DARK:
				weight *= 0.55
	return weight

static func light_color(kind: int, variant: int) -> Color:
	return COLORS[group(kind)].lerp(Color("#ffd8b4") if variant % 2 == 0 else Color("#b9a6fe"), 0.17)

static func light_energy(kind: int, variant: int) -> float:
	return POWER[group(kind)] * (0.88 + 0.08 * variant)


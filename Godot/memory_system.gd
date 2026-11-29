extends RefCounted
## Only the recent context is kept here. Route decisions are retained separately
## so revisiting an old sector cannot move the road under a car.
const SECTOR_HISTORY := 8
const TRAFFIC_HISTORY := 12
const EVENT_HISTORY := 32
enum Event { SECTOR, PURSUIT, COMBO, CRASH, DUEL }
var sectors: Array[Vector2i] = []
var traffic: Array[Vector4i] = []
var events: Array[Vector2i] = []
var frontier := 0.0
var alert := 0
var best_combo := 0
var _last_sector := -1
var _last_profile_sample := -1
var _last_combo := 0

func observe(at: float, sector: int, kind: int, wanted: int, combo: int, crashed: bool) -> void:
	frontier = maxf(frontier, at)
	if sector != _last_sector:
		_append(sectors, Vector2i(sector, kind), SECTOR_HISTORY)
		_remember(Event.SECTOR, kind)
		_last_sector = sector
	if wanted != alert:
		_remember(Event.PURSUIT, wanted)
		alert = wanted
	if combo != _last_combo and (combo >= 3 or _last_combo >= 3):
		_remember(Event.COMBO, combo)
	best_combo = maxi(best_combo, combo)
	_last_combo = combo
	if crashed:
		_remember(Event.CRASH, sector)

func remember_duel(won: bool) -> void:
	_remember(Event.DUEL, int(won))


func needs_traffic_sample(station: float) -> bool:
	return floori(station / 400.0) != _last_profile_sample

func observe_traffic(station: float, profiles: Vector4i) -> void:
	var sample := floori(station / 400.0)
	if sample != _last_profile_sample:
		_append(traffic, profiles, TRAFFIC_HISTORY)
		_last_profile_sample = sample

func _remember(event: int, value: int) -> void:
	_append(events, Vector2i(event, value), EVENT_HISTORY)

func _append(history: Array, value: Variant, limit: int) -> void:
	if history.size() == limit:
		history.pop_front()
	history.append(value)


extends RefCounted
## Persistent solo results. Main supplies the writer when a run ends.

const SECTION := "driver_progress"
const METRES_PER_CREDIT := 20.0
const POINTS_PER_CREDIT := 100.0
const COUNT_KEYS := ["credits", "best_score", "best_overtakes", "best_slaloms", "highest_wanted", "runs", "xp"]
const METRES_PER_XP := 10.0
const XP_PER_LEVEL := 250
const POINTS_PER_MASTERY_LEVEL := 150
const MISSIONS := [
	{"id": "distance_1500", "label": "1,50 km en une session", "metric": "distance", "target": 1500, "xp": 100, "credits": 35},
	{"id": "wangan_finish", "label": "Terminer le parcours Wangan", "metric": "finish", "target": 1, "xp": 150, "credits": 60},
	{"id": "passes_10", "label": "10 dépassements en une session", "metric": "overtakes", "target": 10, "xp": 100, "credits": 40},
	{"id": "slaloms_5", "label": "5 slaloms en une session", "metric": "slaloms", "target": 5, "xp": 125, "credits": 45},
]

var _record: ConfigFile
var _statistics := {
	"credits": 0,
	"best_distance_m": 0.0,
	"best_score": 0,
	"best_overtakes": 0,
	"best_slaloms": 0,
	"highest_wanted": 0,
	"runs": 0,
	"xp": 0,
	"mastery": {},
	"completed_missions": PackedStringArray(),
}
var _active := false
var _distance := 0.0
var _score := 0.0
var _overtakes := 0
var _slaloms := 0
var _wanted := 0
var _car_code := ""
var _frontier := -INF
var _new_distance := 0.0
var _finished := false
var _bonus_xp := 0
var _bonus_credits := 0
var last_xp := 0
var last_missions := PackedStringArray()
var last_error: Error = OK


func _init(record: ConfigFile) -> void:
	_record = record
	for key: String in COUNT_KEYS:
		_statistics[key] = floori(_nonnegative_number(record.get_value(SECTION, key, 0)))
	_statistics["highest_wanted"] = mini(int(_statistics["highest_wanted"]), 4)
	_statistics["best_distance_m"] = _nonnegative_number(record.get_value(SECTION, "best_distance_m", 0.0))
	var mastery: Variant = record.get_value(SECTION, "mastery", {})
	if mastery is Dictionary:
		for code in mastery:
			if code is String and not code.is_empty():
				_statistics.mastery[code] = floori(_nonnegative_number(mastery[code]))
	var completed: Variant = record.get_value(SECTION, "completed_missions", PackedStringArray())
	if completed is Array or completed is PackedStringArray:
		for mission in MISSIONS:
			if mission.id in completed:
				_statistics.completed_missions.append(mission.id)
	# Older saves hold scores per car and mode. Their currency and distance were never recorded.
	if record.has_section("scores"):
		for key: String in record.get_section_keys("scores"):
			_statistics["best_score"] = maxi(int(_statistics["best_score"]),
				floori(_nonnegative_number(record.get_value("scores", key, 0))))


func begin_run(car_code: String = "") -> void:
	if _active:
		return
	_active = true
	_distance = 0.0
	_score = 0.0
	_overtakes = 0
	_slaloms = 0
	_wanted = 0
	_car_code = car_code
	_frontier = -INF
	_new_distance = 0.0
	_finished = false
	_bonus_xp = 0
	_bonus_credits = 0
	last_error = OK
	last_xp = 0
	last_missions.clear()


func observe_route(previous_station: float, station: float) -> void:
	if not _active or not is_finite(previous_station) or not is_finite(station):
		return
	# The first sample starts after the rolling intro. Revisiting old road earns zero XP.
	_new_distance += maxf(0.0, station - maxf(_frontier, previous_station))
	_frontier = maxf(_frontier, maxf(previous_station, station))


func mark_finished() -> void:
	if _active:
		_finished = true


func observe(distance_m: float, score: float, overtakes: int, slaloms: int, wanted: int) -> void:
	if not _active:
		return
	_distance = maxf(_distance, _nonnegative_number(distance_m))
	_score = maxf(_score, _nonnegative_number(score))
	_overtakes = maxi(_overtakes, maxi(0, overtakes))
	_slaloms = maxi(_slaloms, maxi(0, slaloms))
	_wanted = maxi(_wanted, clampi(wanted, 0, 4))


func settle(write_save: Callable = Callable()) -> int:
	if not _active:
		return 0
	if _distance < 1.0 and _score < 1.0 and _overtakes == 0 and _slaloms == 0 and not _finished and _bonus_xp == 0 and _bonus_credits == 0:
		_active = false
		return 0
	var reward := preview_reward()
	var next := _statistics.duplicate(true)
	var driving_xp := floori(_new_distance / METRES_PER_XP)
	var earned_xp := driving_xp + _bonus_xp
	var unlocked := PackedStringArray()
	var metrics := {"distance": _new_distance, "finish": int(_finished), "overtakes": _overtakes, "slaloms": _slaloms}
	for mission in MISSIONS:
		if mission.id in next.completed_missions or metrics[mission.metric] < mission.target:
			continue
		next.completed_missions.append(mission.id)
		unlocked.append(mission.id)
		earned_xp += int(mission.xp)
		reward += int(mission.credits)
	next.xp += earned_xp
	if not _car_code.is_empty() and driving_xp > 0:
		next.mastery[_car_code] = int(next.mastery.get(_car_code, 0)) + driving_xp
	next.credits += reward
	next.runs += 1
	next.best_distance_m = maxf(float(next.best_distance_m), _distance)
	next.best_score = maxi(int(next.best_score), floori(_score))
	next.best_overtakes = maxi(int(next.best_overtakes), _overtakes)
	next.best_slaloms = maxi(int(next.best_slaloms), _slaloms)
	next.highest_wanted = maxi(int(next.highest_wanted), _wanted)

	if write_save.is_valid():
		var candidate := _snapshot()
		for key: String in next:
			candidate.set_value(SECTION, key, next[key])
		last_error = write_save.call(candidate)
		if last_error != OK:
			return 0

	_statistics = next
	for key: String in next:
		_record.set_value(SECTION, key, next[key])
	_active = false
	last_xp = earned_xp
	last_missions = unlocked
	return reward


func grant_bonus(xp: int, credits: int) -> void:
	if _active:
		_bonus_xp += maxi(0, xp)
		_bonus_credits += maxi(0, credits)


func purchase(section: String, key: String, value: Variant, cost: int, save: Callable) -> Error:
	if _active or cost < 0 or int(_statistics.credits) < cost:
		return ERR_UNAVAILABLE
	var credits := int(_statistics.credits) - cost
	var candidate := _snapshot()
	candidate.set_value(section, key, value)
	candidate.set_value(SECTION, "credits", credits)
	var written: Error = save.call(candidate)
	if written != OK:
		return written
	_record.set_value(section, key, value)
	_record.set_value(SECTION, "credits", credits)
	_statistics.credits = credits
	return OK


func _snapshot() -> ConfigFile:
	var candidate := ConfigFile.new()
	for section in _record.get_sections():
		for key in _record.get_section_keys(section):
			candidate.set_value(section, key, _record.get_value(section, key))
	return candidate


func preview_reward() -> int:
	return floori(_distance / METRES_PER_CREDIT) + floori(_score / POINTS_PER_CREDIT) + _bonus_credits


func summary() -> Dictionary:
	return _statistics.duplicate(true)


func pilot_level() -> int:
	return 1 + floori(float(_statistics.xp) / XP_PER_LEVEL)


func mastery_points(car_code: String) -> int:
	return int(_statistics.mastery.get(car_code, 0))


func is_active() -> bool:
	return _active


static func _nonnegative_number(value: Variant) -> float:
	if value is not int and value is not float:
		return 0.0
	var number := float(value)
	return maxf(0.0, number) if is_finite(number) else 0.0

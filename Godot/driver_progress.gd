extends RefCounted
## Persistent driver progression. Main supplies one atomic writer on settlement.

const SECTION := "driver_progress"
const SCHEMA := 2
const STARTER_CARS := ["GOLF_R","BNR34","S14","930","A45S"]
const CAR_PRICES := {"R32": 0, "RS3": 1800, "C63": 3250, "M5F90": 5000, "GT3RS": 8000}
const PREVIOUS_CAR := {"RS3": "R32", "C63": "RS3", "M5F90": "C63", "GT3RS": "M5F90"}
const LEVEL_BONUS := 125
# Rank is a view of existing XP. Career adds rewards without migrating XP
# again, charging for already owned cars, or changing the showroom prices.
const RANKS := [
	{"level": 1, "name": "Rookie", "color": Color("#d5e0ec"), "mark": "I"},
	{"level": 5, "name": "Street Runner", "color": Color("#66e4ee"), "mark": "II"},
	{"level": 10, "name": "Night Drifter", "color": Color("#eaa2f0"), "mark": "III"},
	{"level": 20, "name": "Apex Hunter", "color": Color("#ffb772"), "mark": "IV"},
	{"level": 30, "name": "Miami Legend", "color": Color("#ffe290"), "mark": "V"},
]
const CAREER := [
	{"level": 1, "title": "Golf R de départ", "detail": "Garage de départ disponible", "kind": "car", "value": "GOLF_R"},
	{"level": 3, "title": "Audi RS 3 Performance", "detail": "Disponible à l’achat · 1 800 CR", "kind": "car", "value": "RS3"},
	{"level": 5, "title": "Glacier métallisé", "detail": "Peinture métallisée offerte", "kind": "paint", "value": 4},
	{"level": 8, "title": "Mercedes-AMG C 63 Coupé", "detail": "Disponible à l’achat · 3 250 CR", "kind": "car", "value": "C63"},
	{"level": 10, "title": "Néon violet", "detail": "Premier éclairage sous caisse offert", "kind": "neon", "value": 1},
	{"level": 15, "title": "BMW M5 F90", "detail": "Disponible à l’achat · 5 000 CR", "kind": "car", "value": "M5F90"},
	{"level": 20, "title": "Bronze et Boréal nacré", "detail": "Jantes bronze et peinture nacrée offertes", "kind": "rim", "value": 1,
		"extras": [{"kind": "paint", "value": 5, "title": "Boréal nacré"}]},
	{"level": 25, "title": "Porsche 911 GT3 RS", "detail": "Disponible à l’achat · 8 000 CR", "kind": "car", "value": "GT3RS"},
	{"level": 30, "title": "Prime Miami Legend", "detail": "+2 500 XP · +1 750 CR", "kind": "bonus", "value": {"xp": 2500, "cash": 1750}},
]

const COUNT_KEYS := ["credits", "best_score", "best_overtakes", "best_slaloms", "highest_wanted", "runs", "xp", "total_near_misses", "best_combo", "chrono_wins", "lan_wins"]
const METRES_PER_XP := 10.0
const LEGACY_LEVEL_COST := 250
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
	"career_awarded": PackedInt32Array(),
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
var last_receipt := {}
var _seconds := 0.0
var _kmh_seconds := 0.0
var _peak := 0.0
var _near := 0
var _combo := 0
var _ended := false
var _chrono := false
var _record_beaten := false
var _lan_place := 0
var last_xp := 0
var last_missions := PackedStringArray()
var last_error: Error = OK
var _writing := false
var _wall_start_ms := -1
var _wall_finish_ms := -1
var _finished_at := 0.0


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
	var paid_career: Variant = record.get_value(SECTION,"career_awarded",PackedInt32Array())
	if paid_career is PackedInt32Array or paid_career is Array:
		for step: Dictionary in CAREER:
			if step.kind == "bonus" and step.level in paid_career:
				_statistics.career_awarded.append(step.level)
	# Older saves hold scores per car and mode. Their currency and distance were never recorded.
	if record.has_section("scores"):
		for key: String in record.get_section_keys("scores"):
			_statistics["best_score"] = maxi(int(_statistics["best_score"]),
				floori(_nonnegative_number(record.get_value("scores", key, 0))))

	for key in ["total_distance_m", "best_speed_kmh"]:
		_statistics[key] = _nonnegative_number(record.get_value(SECTION, key, 0.0))
	var xp := int(_statistics.xp)
	var legacy := not record.has_section_key(SECTION, "economy_version")
	if legacy:
		var level := 1 + floori(float(xp) / LEGACY_LEVEL_COST)
		xp = level_start(level) + floori(float(xp % LEGACY_LEVEL_COST) * xp_for_next_level(level) / LEGACY_LEVEL_COST)
	_statistics.xp = xp
	_statistics.level = level_at(xp)
	_statistics.economy_version = SCHEMA
	# All cars were freely selectable before the showroom economy shipped.
	if legacy and not record.get_sections().is_empty():
		for code in CAR_PRICES:
			record.set_value("collection", code, true)
	# Include migration in the next atomic save, even when it is a preferences write.
	record.set_value(SECTION, "economy_version", SCHEMA)
	record.set_value(SECTION, "level", _statistics.level)
	record.set_value(SECTION, "xp", xp)

static func xp_for_next_level(level: int) -> int:
	return 1000 + 200 * clampi(level - 1, 0, 24)

static func level_start(level: int) -> int:
	var n := clampi(level - 1, 0, 24)
	return n * (900 + 100 * n) + maxi(level - 25, 0) * 5800

static func level_at(total_xp: int) -> int:
	if total_xp >= level_start(25):
		return 25 + floori(float(total_xp - level_start(25)) / 5800.0)
	var level := 1
	while total_xp >= level_start(level + 1):
		level += 1
	return level

static func rank_at(level: int) -> Dictionary:
	for i in range(RANKS.size()-1,-1,-1):
		if level >= RANKS[i].level:
			return RANKS[i].duplicate(true)
	return RANKS[0].duplicate(true)


static func career_steps() -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	for step: Dictionary in CAREER:
		steps.append(step.duplicate(true))
	return steps


static func next_career_reward(level: int) -> Dictionary:
	for step: Dictionary in CAREER:
		if step.level > level:
			return step.duplicate(true)
	return {}


static func _reward_level(kind: String, value: Variant) -> int:
	for step: Dictionary in CAREER:
		if step.kind == kind and typeof(step.value) == typeof(value) and step.value == value:
			return step.level
		for extra: Dictionary in step.get("extras",[]):
			if extra.kind == kind and typeof(extra.value) == typeof(value) and extra.value == value:
				return step.level
	return -1


func car_level(code: String) -> int:
	return maxi(1,_reward_level("car",code))


func owns_car(code: String) -> bool:
	return int(CAR_PRICES.get(code, 0)) == 0 or _record.get_value("collection", code, false) == true


func unlocked(kind: Variant, value: Variant, car_code: String = "") -> bool:
	if kind is not String and kind is not StringName:
		return false
	var key := String(kind)
	if key == "rims":
		key = "rim"
	if key == "car":
		if (value is not String and value is not StringName) or String(value).is_empty():
			return false
		var code := String(value)
		if code not in STARTER_CARS and not CAR_PRICES.has(code) and _record.get_value("collection",code,false)!=true:
			return false
		# Ownership wins over the new threshold, including legacy imports.
		return owns_car(code) or pilot_level() >= car_level(code)
	if key in ["paint","neon","rim"]:
		if value is not int or int(value)<0:
			return false
		if (key=="paint" and value<=3) or value==0:
			return true
		if key in ["neon","rim"] and value<=2:
			if not car_code.is_empty():
				var setup: Variant = _record.get_value("tuning",car_code,{})
				var field := "rims" if key=="rim" else "neon"
				var owned: Variant = setup.get(field+"_owned",0) if setup is Dictionary else 0
				if owned is int and owned >= value:
					return true
			# The second existing style becomes eligible alongside the first
			# but retains its separate credit and previous-style purchase.
			var level := _reward_level(key,1)
			return level >= 0 and pilot_level() >= level
	var target := _reward_level(key,value)
	return target >= 0 and pilot_level() >= target


func can_buy_car(code: String) -> bool:
	# Level reveals eligibility; the shop still requires ownership of the
	# preceding car. R32 is the zero-cost entry and is never level-gated.
	if _active or _writing or not PREVIOUS_CAR.has(code) or owns_car(code):
		return false
	return unlocked("car",code) and owns_car(PREVIOUS_CAR[code]) and int(_statistics.credits) >= int(CAR_PRICES[code])


func buy_car(code: String, writer: Callable) -> Error:
	if not can_buy_car(code):
		return ERR_UNAVAILABLE
	return purchase("collection", code, true, CAR_PRICES[code], writer)

func sample(dt: float, speed_ms: float, close_calls: int, combo: int) -> void:
	if not _active or dt <= 0 or not is_finite(speed_ms):
		return
	_start_wall_timer()
	var kmh := absf(speed_ms) * 3.6
	_seconds += dt
	_kmh_seconds += dt * kmh
	_peak = maxf(_peak, kmh)
	_near = maxi(_near, close_calls)
	_combo = maxi(_combo, combo)

func mark_chrono(wangan: bool, new_record: bool) -> void:
	_chrono = true
	_finished = wangan
	_record_beaten = new_record

func mark_lan(place: int) -> void:
	_lan_place = clampi(place, 1, 2)


func begin_run(car_code: String = "") -> void:
	if _active or _writing:
		return
	_active = true
	last_receipt = {}
	_wall_start_ms = -1
	_wall_finish_ms = -1
	_finished_at = 0.0
	_seconds = 0
	_kmh_seconds = 0
	_peak = 0
	_near = 0
	_combo = 0
	_ended = false
	_chrono = false
	_record_beaten = false
	_lan_place = 0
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
	_start_wall_timer()
	# The first sample starts after the rolling intro. Revisiting old road earns zero XP.
	_new_distance += maxf(0.0, station - maxf(_frontier, previous_station))
	_frontier = maxf(_frontier, maxf(previous_station, station))


func _start_wall_timer() -> void:
	# Real wall time starts with gameplay, not the showroom or rolling intro.
	if _wall_start_ms < 0:
		_wall_start_ms = Time.get_ticks_msec()


func _stamp_finish() -> void:
	if _wall_finish_ms < 0:
		_wall_finish_ms = Time.get_ticks_msec()
		_finished_at = Time.get_unix_time_from_system()


func mark_ended() -> void:
	_ended = true
	if _active:
		_stamp_finish()


func observe(distance_m: float, score: float, overtakes: int, slaloms: int, wanted: int) -> void:
	if not _active:
		return
	_distance = maxf(_distance, _nonnegative_number(distance_m))
	_score = maxf(_score, _nonnegative_number(score))
	_overtakes = maxi(_overtakes, maxi(0, overtakes))
	_slaloms = maxi(_slaloms, maxi(0, slaloms))
	_wanted = maxi(_wanted, clampi(wanted, 0, 4))


func settle(write_save: Callable = Callable()) -> int:
	if not _active or _writing:
		return 0
	if not _ended and _distance < 1 and _score < 1 and _overtakes == 0 and _slaloms == 0 and not _chrono and not _finished and _lan_place == 0 and _bonus_xp == 0 and _bonus_credits == 0:
		_active = false
		return 0
	_stamp_finish()
	var next := _statistics.duplicate(true)
	var receipt := _receipt()
	var earned_xp: int = receipt.xp
	var reward: int = receipt.cash
	var unlocked: PackedStringArray = receipt.missions
	for mission_id in unlocked:
		next.completed_missions.append(mission_id)
	var paid_career: PackedInt32Array = _statistics.career_awarded.duplicate()
	paid_career.append_array(receipt.career_bonus_levels)
	next.career_awarded = paid_career
	next.xp = receipt.end_xp
	next.level = level_at(next.xp)
	var driving_xp := floori(_new_distance / METRES_PER_XP)
	if not _car_code.is_empty() and driving_xp > 0:
		next.mastery[_car_code] = int(next.mastery.get(_car_code, 0)) + driving_xp
	next.credits += reward
	next.runs += 1
	next.total_distance_m = roundf((float(next.total_distance_m) + _distance) * 1000.0) / 1000.0
	next.total_near_misses += _near
	next.best_speed_kmh = maxf(next.best_speed_kmh, roundf(_peak * 100.0) / 100.0)
	next.best_combo = maxi(next.best_combo, _combo)
	next.chrono_wins += int(_chrono)
	next.lan_wins += int(_lan_place == 1)
	next.best_distance_m = maxf(float(next.best_distance_m), _distance)
	next.best_score = maxi(int(next.best_score), floori(_score))
	next.best_overtakes = maxi(int(next.best_overtakes), _overtakes)
	next.best_slaloms = maxi(int(next.best_slaloms), _slaloms)
	next.highest_wanted = maxi(int(next.highest_wanted), _wanted)

	if write_save.is_valid():
		var candidate := _snapshot()
		for key: String in next:
			candidate.set_value(SECTION, key, next[key])
		_writing = true
		last_error = write_save.call(candidate)
		_writing = false
		if last_error != OK:
			return 0
	last_error = OK

	_statistics = next
	for key: String in next:
		_record.set_value(SECTION, key, next[key])
	_active = false
	last_receipt = receipt
	last_xp = earned_xp
	last_missions = unlocked
	return reward


func grant_bonus(xp: int, credits: int) -> void:
	if _active:
		_bonus_xp += maxi(0, xp)
		_bonus_credits += maxi(0, credits)


func purchase(section: String, key: String, value: Variant, cost: int, save: Callable) -> Error:
	if _active or _writing or cost < 0 or int(_statistics.credits) < cost:
		return ERR_UNAVAILABLE
	if not save.is_valid():
		return ERR_INVALID_PARAMETER
	if section == "collection" and (value != true or cost != int(CAR_PRICES.get(key,-1)) or not can_buy_car(key)):
		return ERR_UNAVAILABLE
	var credits := int(_statistics.credits) - cost
	var candidate := _snapshot()
	candidate.set_value(section, key, value)
	candidate.set_value(SECTION, "credits", credits)
	_writing = true
	var written: Error = save.call(candidate)
	_writing = false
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


func _receipt() -> Dictionary:
	var km := _new_distance / 1000.0
	var avg := _kmh_seconds / _seconds if _seconds > 0 else 0.0
	var rows: Array = []
	_add_row(rows, "Distance inédite · %.2f km" % km, floori(km * 65), floori(km * 120))
	var pace := clampf((avg - 100.0) / 150.0, 0, 1)
	_add_row(rows, "Vitesse moyenne", floori(km * pace * 18), floori(km * pace * 36))
	var peak_factor := clampf((_peak - 160.0) / 140.0, 0, 1) * minf(km, 1)
	_add_row(rows, "Pointe de vitesse", floori(35 * peak_factor), floori(75 * peak_factor))
	_add_row(rows, "Frôlements × %d" % _near, _near * 9, _near * 18)
	var chain := clampi(_combo - 1, 0, 15)
	_add_row(rows, "Meilleur combo × %d" % _combo, chain * 7, chain * 14)
	if _chrono:
		_add_row(rows, "Arrivée chrono", 85, 150)
	if _record_beaten:
		_add_row(rows, "Record personnel battu", 75, 125)
	if _lan_place == 1 or (_lan_place == 2 and km >= 0.5):
		_add_row(rows, "Victoire 1 contre 1" if _lan_place == 1 else "Podium · 2e", 175 if _lan_place == 1 else 75, 280 if _lan_place == 1 else 120)
	if _bonus_credits or _bonus_xp:
		_add_row(rows, "Duels rivaux", _bonus_credits, _bonus_xp)
	var missions := PackedStringArray()
	var metrics := {"distance": _new_distance, "finish": int(_finished), "overtakes": _overtakes, "slaloms": _slaloms}
	for mission in MISSIONS:
		if mission.id not in _statistics.completed_missions and metrics[mission.metric] >= mission.target:
			missions.append(mission.id)
			_add_row(rows, mission.label, mission.credits, mission.xp)
	var cash := 0
	var xp := 0
	for row in rows:
		cash += int(row.cash)
		xp += int(row.xp)
	var old_xp := int(_statistics.xp)
	var old_level := pilot_level()
	var claimed_now := PackedInt32Array()
	for step: Dictionary in CAREER:
		if step.kind != "bonus" or step.level in _statistics.career_awarded or old_xp + xp < level_start(step.level):
			continue
		# A player already beyond the threshold can claim the new bonus once
		# on their next valid result. Only the atomic writer records it paid.
		var reward_xp := int(step.value.xp)
		var reward_cash := int(step.value.cash)
		_add_row(rows,step.title,reward_cash,reward_xp)
		xp += reward_xp
		cash += reward_cash
		claimed_now.append(step.level)
	var end_xp := old_xp + xp
	var new_level := level_at(end_xp)
	var levels := new_level - old_level
	if levels > 0:
		_add_row(rows, "Passage de niveau × %d" % levels, LEVEL_BONUS * levels, 0)
		cash += LEVEL_BONUS * levels
	var rewards: Array[Dictionary] = []
	for step: Dictionary in CAREER:
		if (step.level > old_level and step.level <= new_level) or step.level in claimed_now:
			rewards.append(step.duplicate(true))
	var wall_seconds := 0.0
	if _wall_start_ms>=0:
		var finish_ticks := _wall_finish_ms if _wall_finish_ms>=0 else Time.get_ticks_msec()
		wall_seconds = maxf(0.0,float(finish_ticks-_wall_start_ms)*.001)
	return {"rows": rows, "contributors": rows.duplicate(true), "cash": cash, "xp": xp,
		"start_xp": old_xp, "end_xp": end_xp, "old_xp": old_xp, "new_xp": end_xp,
		"start_level": old_level, "end_level": new_level, "old_level": old_level, "new_level": new_level,
		"old_rank": rank_at(old_level), "new_rank": rank_at(new_level), "rewards": rewards,
		"next_reward": next_career_reward(new_level), "career_bonus_levels": claimed_now,
		"distance": _distance, "average": avg, "peak": _peak, "near": _near, "combo": _combo,
		"seconds": _seconds, "wallclock_seconds": wall_seconds, "finished_at": _finished_at,
		"missions": missions, "record": _record_beaten, "place": _lan_place}

static func _add_row(rows: Array, label: String, cash: int, xp: int) -> void:
	rows.append({"label": label, "cash": cash, "xp": xp})

func preview_reward() -> int:
	return _receipt().cash


func summary() -> Dictionary:
	return _statistics.duplicate(true)


func pilot_level() -> int:
	return level_at(int(_statistics.xp))


func mastery_points(car_code: String) -> int:
	return int(_statistics.mastery.get(car_code, 0))


func abandon_unranked() -> void:
	if _lan_place == 0:
		_active = false

func is_active() -> bool:
	return _active


static func _nonnegative_number(value: Variant) -> float:
	if value is not int and value is not float:
		return 0.0
	var number := float(value)
	return maxf(0.0, number) if is_finite(number) else 0.0

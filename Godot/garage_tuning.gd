extends RefCounted

const SECTION := "tuning"
const PARTS := {
	"engine": ["Moteur / Turbo", ["Stock", "Stage 1", "Stage 2", "Stage 3"], [0, 450, 950, 1700], 0],
	"gearbox": ["Boîte", ["Stock", "Sport", "Course"], [0, 350, 800], 0],
	"brakes": ["Freins", ["Stock", "Sport", "Course"], [0, 300, 680], 0],
	"tires": ["Pneus", ["Stock", "Sport", "Semi-slick"], [0, 325, 750], 0],
	"rims": ["Jantes", ["Origine", "Bronze", "Titane"], [0, 260, 420], 90],
	"wing": ["Becquet", ["Origine", "Carbone"], [0, 340], 140],
	"tint": ["Vitres", ["Origine", "Fumées"], [0, 180], 60],
	"neon": ["Néons", ["Éteints", "Violet", "Cyan"], [0, 290, 380], 110],
}
var record: ConfigFile

func _init(source: ConfigFile) -> void:
	record = source

func loadout(code: String) -> Dictionary:
	var raw: Variant = record.get_value(SECTION, code, {})
	var saved: Dictionary = raw if raw is Dictionary else {}
	var result := {}
	for part in PARTS:
		var limit: int = PARTS[part][1].size() - 1
		var owned := _level(saved.get(part + "_owned"), limit)
		result[part + "_owned"] = owned
		result[part] = _level(saved.get(part), owned)
	var plate: Variant = saved.get("plate", "")
	result.plate = clean_plate(plate if plate is String else "")
	return result

static func _level(value: Variant, limit: int) -> int:
	return clampi(value, 0, limit) if value is int else 0

static func clean_plate(value: String) -> String:
	var clean := ""
	for character in value.to_upper():
		if character in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789- ":
			clean += character
		if clean.length() == 8:
			break
	return clean.strip_edges()

func price(part: String, level: int, mastery: int) -> int:
	if PARTS[part][3] > 0 and mastery >= PARTS[part][3] * level:
		return 0
	return PARTS[part][2][level]

func is_available(part: String, level: int, code: String, progress) -> bool:
	if not PARTS.has(part) or level<0 or level>=PARTS[part][1].size():
		return false
	var owned:=int(loadout(code).get(part+"_owned",0))
	if level<=owned:
		return true
	if level>owned+1:
		return false
	return part not in ["rims","neon"] or progress.unlocked(part,level,code)

func eligible_price(part: String, level: int, code: String, progress) -> int:
	if level==1 and part in ["rims","neon"] and progress.unlocked(part,level,code):
		return 0
	return price(part,level,progress.mastery_points(code))

func equip(code: String, part: String, level: int, progress, save: Callable) -> Error:
	if not PARTS.has(part) or level < 0 or level >= PARTS[part][1].size():
		return ERR_INVALID_PARAMETER
	var setup := loadout(code)
	var owned: int = setup[part + "_owned"]
	if level > owned + 1:
		return ERR_UNAVAILABLE
	if not is_available(part,level,code,progress):
		return ERR_UNAVAILABLE
	var cost := eligible_price(part,level,code,progress) if level>owned else 0
	setup[part] = level
	setup[part + "_owned"] = maxi(level, owned)
	return progress.purchase(SECTION, code, setup, cost, save)

func set_plate(code: String, value: String, progress, save: Callable) -> Error:
	var setup := loadout(code)
	setup.plate = clean_plate(value)
	return progress.purchase(SECTION, code, setup, 0, save)

func apply_performance(code: String, profile: Dictionary) -> void:
	var setup := loadout(code)
	var engine: int = setup.engine
	if engine > 0:
		var torque: Array = profile["torque"].duplicate()
		for index in torque.size():
			torque[index] = Vector2(torque[index].x, torque[index].y * (1.0 + 0.08 * engine))
		profile["torque"] = torque
		profile["turbo_lag"] *= 1.0 - 0.09 * engine
		profile["power_gain"] = 1.0 + 0.066 * engine
		profile["speed_gain"] = 1.0 + 0.026 * engine
	if setup.gearbox > 0:
		profile["shift_time"] = float(profile.get("shift_time", 0.19)) * (1.0 - 0.18 * setup.gearbox)
	if setup.brakes > 0:
		profile["brake_gain"] = 1.0 + 0.10 * setup.brakes
	if setup.tires > 0:
		profile["mu"] *= 1.0 + 0.055 * setup.tires


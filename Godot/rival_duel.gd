extends RefCounted
## One civilian slot can temporarily play the rival. It keeps the common
## lane planner, dynamics and collision checks through every duel phase.
enum Phase { WAITING, APPROACH, INVITATION, DUEL, RESULT }
const WIN_XP := 400
const WIN_CREDITS := 700
const LEAD_DISTANCE := 250.0
const LEAD_TIME := 25.0
var phase := Phase.WAITING
var car: Dictionary = {}
var next_at := INF
var next_attempt := 0.0
var timer := 0.0
var nearby := 0.0
var leading_time := 0.0
var leader := 0
var gap := 0.0
var won := false
var rng := RandomNumberGenerator.new()

func reset(seed_value: int) -> void:
	rng.seed = seed_value
	car = {}
	phase = Phase.WAITING
	next_attempt = 0.0
	next_at = rng.randf_range(5000.0, 8000.0)
	timer = 0.0
	gap = 0.0

func ready(frontier: float) -> bool:
	return phase == Phase.WAITING and frontier >= next_at

func launch(slot: Dictionary) -> void:
	car = slot
	phase = Phase.APPROACH
	timer = 0.0
	nearby = 0.0

func update(dt: float, frontier: float, station: float) -> bool:
	if phase == Phase.WAITING:
		return false
	timer += dt
	if phase == Phase.RESULT:
		if timer >= 5.0:
			phase = Phase.WAITING
		return false
	gap = float(car.at) - station
	match phase:
		Phase.APPROACH:
			if gap >= 8.0:
				phase = Phase.INVITATION
				timer = 0.0
			elif timer >= 36.0 or gap < -175.0:
				_release(frontier)
		Phase.INVITATION:
			nearby = nearby + dt if absf(gap) <= 75.0 else 0.0
			if gap <= 0.0 or nearby >= 3.0:
				phase = Phase.DUEL
				timer = 0.0
				leading_time = 0.0
				leader = 0
			elif timer > 12.0 or gap >= 220.0:
				_release(frontier)
		Phase.DUEL:
			var ahead := 0 if absf(gap) <= 2.0 else (1 if gap > 0.0 else -1)
			leading_time = (leading_time + dt) if ahead != 0 and leader == ahead else 0.0
			leader = ahead
			if absf(gap) >= LEAD_DISTANCE or leading_time >= LEAD_TIME:
				won = leader < 0
				_release(frontier, true)
				return won
	return false

func _release(frontier: float, result: bool = false) -> void:
	car = {}
	next_at = frontier + rng.randf_range(5000.0, 8000.0)
	timer = 0.0
	phase = Phase.RESULT if result else Phase.WAITING

func cancel(frontier: float) -> void:
	_release(frontier)


func pace() -> float:
	return 80.0 if phase == Phase.APPROACH else 68.0

func flash_active() -> bool:
	return phase == Phase.APPROACH and absf(gap) < 50.0 and fposmod(timer, 0.78) < 0.21


extends SceneTree

const Pursuit = preload("res://pursuit.gd")
const STEP := 1.0 / 60.0
const LANE := 3.5


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	_test_heat(game.pursuit)
	_test_visibility(game)
	_test_tactical_roles(game.pursuit)
	_test_predictive_driving(game.pursuit)
	_test_weave_detection(game)
	_test_integrated_race(game)
	game.free()
	print("PURSUIT_ELITE_QA_OK")
	quit()


func _test_heat(system: Pursuit) -> void:
	var traffic: Array[Dictionary] = []
	system.reset()
	var player := Vector4(300.0, 0.0, 45.0, 0.0)
	for tick in range(90):
		player.x += player.z * STEP
		system.advance(STEP, player, 6000.0, traffic, LANE)
	assert(system.level == 0 and system.heat == 0.0, "Une allure ordinaire ne doit pas déclencher une poursuite.")

	system.register_near_miss(1.8, 62.0)
	assert(system.heat == 0.0)
	system.register_near_miss(0.24, 62.0)
	assert(system.heat > 0.0, "Un dépassement dangereux doit être pris en compte.")
	var pass_heat := system.heat
	system.register_contact()
	assert(system.heat > pass_heat and system.level >= 1, "Un contact augmente l’alerte.")

	system.reset()
	var tiers: Dictionary = {}
	player.z = 86.0
	for tick in range(1900):
		player.x += player.z * STEP
		system.advance(STEP, player, 6000.0, traffic, LANE)
		tiers[system.level] = true
	assert(tiers.has_all([1, 2, 3, 4]), "Les quatre paliers doivent se succéder à très haute vitesse.")
	assert(system.heat <= 100.0 and system.level == 4)
	system.reset()


func _test_integrated_race(game) -> void:
	game.traffic_option.button_pressed = false
	game.pursuit_enabled = true
	game._start()
	game.station = 260.0
	game.lateral = 0.0
	game._reset_dynamics(82.0)
	game._update_player_pose(0.0)
	game.keyboard["go"] = true
	for hit in range(12):
		game.pursuit.register_contact()
	var active_count := 0
	var node_count := get_node_count()
	for tick in range(420):
		game._physics_process(STEP)
		var active := 0
		for unit: Dictionary in game.pursuit.units:
			if not unit.active:
				continue
			active += 1
			assert(unit.physics_spawned and unit.mesh.visible, "Une patrouille active doit rouler dans la scène.")
			assert(unit.mesh.global_transform.is_finite())
		active_count = maxi(active_count, active)
	assert(active_count >= 2, "La poursuite doit mobiliser plusieurs unités.")
	assert(get_node_count() == node_count, "Le pool de patrouilles doit suffire pendant la poursuite.")
	game._start()
	assert(game.pursuit.level == 0 and game.pursuit.heat == 0.0)
	for unit: Dictionary in game.pursuit.units:
		assert(not unit.active and not unit.mesh.visible)


func _test_weave_detection(game) -> void:
	game.traffic_option.button_pressed = true
	game._start()
	for car: Dictionary in game.traffic:
		car.mesh.hide()
	game.station = 320.0
	game.road_speed = 62.0
	game._weave_lane = 0
	for offset: float in [-LANE, 0.0, LANE, 0.0]:
		game.lateral = offset
		game.elapsed += 0.7
		game._report_dangerous_weave()
	assert(game.pursuit.heat == 0.0, "Un zigzag sur une chaussée vide ne doit pas produire d’alerte.")

	var nearby: Dictionary = game.traffic[0]
	nearby.at = game.station + 6.0
	nearby.x = 0.0
	nearby.mesh.show()
	game.lateral = -LANE
	game.elapsed += 0.7
	game._report_dangerous_weave()
	game.lateral = 0.0
	game.elapsed += 0.7
	game._report_dangerous_weave()
	assert(game.pursuit.heat > 0.0, "Les changements rapprochés de trajectoire dans le trafic doivent augmenter l’alerte.")


func _test_visibility(game) -> void:
	var system: Pursuit = game.pursuit
	system.reset()
	var patrol: Dictionary = system.units[0]
	system._activate(patrol, 400.0, 0.0, 28.0)
	var player := Vector4(437.0, 0.0, 28.0, 0.0)
	var civilian := Node3D.new()
	root.add_child(civilian)
	var traffic: Array[Dictionary] = [{
		"mesh": civilian, "at": 417.0, "x": 0.0, "width": 2.0, "length": 5.0, "speed": 28.0,
	}]
	assert(not system.can_see(patrol, player, traffic))
	civilian.hide()
	assert(system.can_see(patrol, player, traffic))
	civilian.free()
	traffic.clear()

	for hit in range(7):
		system.register_contact()
	var sight := [true]
	var detect := func(_unit: Dictionary, _player: Vector4) -> bool: return sight[0]
	var park := func(_unit: Dictionary, _dt: float, _speed: float) -> void: pass
	system.advance(STEP, player, 3500.0, traffic, LANE, park, null, detect)
	assert(system.phase == Pursuit.Phase.CHASE and system.last_known == player)
	game.ui.refresh_risk()
	assert(game.ui.alert_label.visible and game.ui.alert_label.text.begins_with("ALERTE"))
	sight[0] = false
	var seen_at := player.x
	for tick in range(12):
		system.advance(STEP, player, 3500.0, traffic, LANE, park, null, detect)
	player.x += 89.0
	for tick in range(260):
		system.advance(STEP, player, 3500.0, traffic, LANE, park, null, detect)
	assert(system.phase == Pursuit.Phase.SEARCH and system.last_known.x == seen_at)
	assert(system.search_zone.x < system.search_zone.y and system.search_zone.y < player.x + 250.0)
	assert(system.phase_remaining() > 0.0)
	game.ui.refresh_risk()
	assert(game.ui.alert_label.visible and game.ui.alert_label.text.begins_with("FOUILLE"))

	sight[0] = true
	for tick in range(12):
		system.advance(STEP, player, 3500.0, traffic, LANE, park, null, detect)
	assert(system.phase == Pursuit.Phase.CHASE and system.last_known == player)
	sight[0] = false
	var saw_search := false
	var saw_cooldown := false
	for tick in range(1800):
		system.advance(STEP, player, 3500.0, traffic, LANE, park, null, detect)
		saw_search = saw_search or system.phase == Pursuit.Phase.SEARCH
		if system.phase == Pursuit.Phase.COOLDOWN and not saw_cooldown:
			game.ui.refresh_risk()
			assert(game.ui.alert_label.visible and game.ui.alert_label.text.begins_with("ZONE QUITTÉE"))
		saw_cooldown = saw_cooldown or system.phase == Pursuit.Phase.COOLDOWN
	assert(saw_search and saw_cooldown and system.phase == Pursuit.Phase.IDLE)
	assert(system.level == 0 and is_zero_approx(system.heat))
	game.ui.refresh_risk()
	assert(not game.ui.alert_label.visible)
	system.reset()


func _test_tactical_roles(system: Pursuit) -> void:
	system.reset()
	for hit in range(12):
		system.register_contact()
	var player := Vector4(540.0, 0.0, 70.0, 0.1)
	var traffic: Array[Dictionary] = []
	var freeze := func(_unit: Dictionary, _dt: float, _speed: float) -> void: pass
	var clear_sight := func(_unit: Dictionary, _player: Vector4) -> bool: return true
	for i in range(system.units.size()):
		system._activate(system.units[i], player.x + [-38.0, -21.0, -9.0, 24.0][i], float((i % 3) - 1) * LANE, 60.0)
	for tick in range(80):
		system.advance(STEP, player, 3500.0, traffic, LANE, freeze, null, clear_sight)
	var roles: Dictionary = {}
	for unit: Dictionary in system.units:
		roles[unit.role] = true
		assert(is_finite(float(unit.target_speed)))
	assert(roles.size() >= 2 and system.pit_slot == -1)
	var initial_lead := system._lead_slot
	for tick in range(400):
		system.advance(STEP, player, 3500.0, traffic, LANE, freeze, null, clear_sight)
		if system._lead_slot != initial_lead:
			break
	assert(system._lead_slot >= 0 and system._lead_slot != initial_lead, "L’équipe doit relayer l’unité de tête.")

	var candidate: Dictionary = system.units[0]
	candidate.at = player.x - 2.4
	candidate.x = -LANE
	candidate.speed = 31.0
	player.z = 31.0
	for tick in range(150):
		system.advance(STEP, player, 3500.0, traffic, LANE, freeze, null, clear_sight)
		if system.pit_slot >= 0:
			break
	assert(system.pit_slot >= 0 and system.units[system.pit_slot].role == Pursuit.Role.PIT)
	player.z = 72.0
	for tick in range(60):
		system.advance(STEP, player, 3500.0, traffic, LANE, freeze, null, clear_sight)
	assert(system.pit_slot == -1)
	system.reset()


func _test_predictive_driving(system: Pursuit) -> void:
	system.reset()
	var unit: Dictionary = system.units[0]
	system._activate(unit, 485.0, 0.0, 44.0)
	unit.role = Pursuit.Role.PRESSURE
	unit.next_plan = 0.0
	var player := Vector4(525.0, 1.6, 52.0, 2.1)
	var traffic: Array[Dictionary] = []
	var freeze := func(_unit: Dictionary, _dt: float, _speed: float) -> void: pass
	system._advance_unit(unit, STEP, player, traffic, LANE, freeze)
	assert(float(unit.pending_lane) == LANE and float(unit.target) == 0.0)
	assert(system.indicator_direction(unit) > 0.0, "La patrouille doit annoncer la correction de trajectoire.")
	var catchup := float(unit.target_speed)
	unit.at = player.x - 10.0
	system._advance_unit(unit, STEP, player, traffic, LANE, freeze)
	assert(catchup > float(unit.target_speed) and catchup > player.z)
	system.reset()

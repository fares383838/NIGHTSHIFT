extends SceneTree

const Game = preload("res://main.gd")

var failures := 0
var cases := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, detail: String) -> void:
	cases += 1
	if not condition:
		failures += 1
		push_error(detail)

func _run() -> void:
	var game = Game.new()
	var half := Vector2(2.25, 0.95)
	var overlap: Vector4 = game._sweep_rectangles(Vector2(1, 0.25), Vector2(1, 0.25), half, half, 0, 0)
	_check(overlap.z == 0.0 and absf(overlap.w - 1.65) < 0.0001 and Vector2(overlap.x, overlap.y).distance_to(Vector2(0, -1)) < 0.0001,
		"Orthogonal overlap did not return minimum separating depth and outward normal.")

	var rotated_half := Vector2(2.3, 0.9)
	var empty_corner: Vector4 = game._sweep_rectangles(Vector2(3, -3), Vector2(3, -3), rotated_half, rotated_half, PI / 4, 0)
	_check(empty_corner.z < 0.0, "Rotated AABB empty corner still produced a ghost collision.")

	var front: Vector4 = game._sweep_rectangles(Vector2(10, 0), Vector2(-10, 0), half, half, 0, 0)
	_check(absf(front.z - 0.275) < 0.0001 and front.w == 0.0 and Vector2(front.x, front.y).distance_to(Vector2(-1, 0)) < 0.0001,
		"Fast frontal sweep missed or returned the wrong time/normal.")

	var side: Vector4 = game._sweep_rectangles(Vector2(0, 6), Vector2(0, -6), half, half, 0, 0)
	_check(absf(side.z - (6.0 - 1.9) / 12.0) < 0.0001 and side.w == 0.0 and Vector2(side.x, side.y).distance_to(Vector2(0, -1)) < 0.0001,
		"Fast side sweep missed or returned the wrong time/normal.")

	var clearance: Vector4 = game._sweep_rectangles(Vector2(10, 2.0), Vector2(-10, 2.0), half, half, 0, 0)
	_check(clearance.z < 0.0, "Parallel pass with positive lateral clearance hit another car.")

	var reversed: Vector4 = game._sweep_rectangles(Vector2(-10, 0), Vector2(10, 0), half, half, 0, 0)
	_check(absf(reversed.z - front.z) < 0.0001 and Vector2(reversed.x, reversed.y).distance_to(-Vector2(front.x, front.y)) < 0.0001,
		"Swapping the direction changed time of impact or failed to invert its normal.")

	var angled: Vector4 = game._sweep_rectangles(Vector2(8, 5), Vector2(-8, -5), half, Vector2(2.5, 1.1), PI / 6, -PI / 9)
	var swapped: Vector4 = game._sweep_rectangles(Vector2(-8, -5), Vector2(8, 5), Vector2(2.5, 1.1), half, -PI / 9, PI / 6)
	_check(angled.z >= 0.0 and angled.z <= 1.0 and absf(swapped.z - angled.z) < 0.0001 and Vector2(swapped.x, swapped.y).distance_to(-Vector2(angled.x, angled.y)) < 0.0001,
		"Rotated sweep lost symmetry when swapping the two boxes.")

	game.player.free()
	game.chassis.free()
	game.camera.free()
	game.free()
	if failures > 0:
		quit(1)
	else:
		print("PHYSICS_SAT_QA_OK cases=%d" % cases)
		quit()

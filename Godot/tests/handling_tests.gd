extends SceneTree
const Physics = preload("res://vehicle_physics.gd")
const DT := 1.0 / 60.0
var failures := 0
func expect(ok: bool, message: String) -> void:
 if not ok:
  failures += 1
  push_error(message)
func advance(car, seconds: float, steering: float) -> void:
 for i in range(roundi(seconds / DT)):
  car.step(DT, steering, 0.3, 0.0)
func _initialize() -> void:
 for code in ["GOLF_R", "BNR34", "S14", "930"]:
  for kph in [100.0, 160.0, 220.0]:
   var right = Physics.new(Physics.profile_for(code))
   var left = Physics.new(Physics.profile_for(code))
   right.reset(kph / 3.6)
   left.reset(kph / 3.6)
   advance(right, 0.5, 1.0)
   advance(left, 0.5, -1.0)
   var release_y: float = right.position.y
   expect(right.yaw > 0.025 and right.position.y > 0.15, code + " did not respond to steering.")
   expect(abs(right.position.y + left.position.y) < 0.08, code + " steering is not symmetric.")
   advance(right, 2.0, 0.0)
   var drift: float = right.position.y - release_y
   expect(abs(right.yaw) < 0.015 and abs(right.velocity.y) < 0.25, code + " did not straighten after releasing steering.")
   expect(drift < 3.2 and drift > 0.0, code + " excessive lateral overshoot after release.")
   expect(right.position.y > 0.5, code + " was pulled back toward the initial lane.")
   var reversing = Physics.new(Physics.profile_for(code))
   reversing.reset(kph / 3.6)
   advance(reversing, 0.6, 1.0)
   advance(reversing, 0.4, -1.0)
   expect(reversing.yaw_rate < -0.025, code + " countersteering is too slow.")
   print("HANDLING_PASS car=%s speed=%d overshoot=%.2fm yaw_after_release=%.4f reversal_rate=%.3f" % [code, kph, drift, right.yaw, reversing.yaw_rate])
  # The same control at a different lateral origin must behave identically.
  var a = Physics.new(Physics.profile_for(code))
  var b = Physics.new(Physics.profile_for(code))
  a.reset(35, Vector2(0, -4.0), 0.0)
  b.reset(35, Vector2(0, 4.0), 0.0)
  advance(a, 1, 0.6)
  advance(b, 1, 0.6)
  advance(a, 1, 0)
  advance(b, 1, 0)
  expect(abs((b.position.y - a.position.y) - 8.0) < 0.001, code + " steering depends on a lane center.")
 if failures: quit(1)
 else:
  print("HANDLING_TESTS_OK")
  quit()


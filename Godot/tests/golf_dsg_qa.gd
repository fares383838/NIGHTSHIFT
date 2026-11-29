extends SceneTree
const Audio = preload("res://vehicle_audio.gd")
const Physics = preload("res://vehicle_physics.gd")
const DT := 1.0 / 60.0
var failures := 0
func expect(condition: bool, message: String) -> void:
 if not condition:
  failures += 1
  push_error(message)
func _initialize() -> void:
 _run.call_deferred()
func _run() -> void:
 Engine.max_fps = 60
 AudioServer.add_bus()
 var bus := AudioServer.bus_count - 1
 AudioServer.set_bus_name(bus, "GolfDSGValidation")
 AudioServer.set_bus_mute(0, true)
 var recorder := AudioEffectRecord.new()
 recorder.format = AudioStreamWAV.FORMAT_16_BITS
 AudioServer.add_bus_effect(bus, recorder)
 var audio := Audio.new()
 root.add_child(audio)
 for player in audio.players: player.bus = "GolfDSGValidation"
 audio.dsg_player.bus = "GolfDSGValidation"
 var car := Physics.new(Physics.profile_for("GOLF_R"))
 car.reset(14.0)
 var expected_shifts := 0
 var previous_gear: int = car.gear
 recorder.set_recording_active(true)
 # Capture actual engine RPM, throttle and gear changes from the live tire/powertrain model.
 var elapsed := 0.0
 var previous_tick := Time.get_ticks_usec()
 while elapsed < 14.0:
  await process_frame
  var now := Time.get_ticks_usec()
  var delta := minf(float(now - previous_tick) / 1000000.0, 0.1)
  previous_tick = now
  elapsed += delta
  var gas := 1.0 if elapsed < 12.0 else 0.0
  car.step(delta, 0.0, gas, 0.0)
  if car.gear > previous_gear and car.throttle >= 0.42 and car.engine_rpm >= 3100.0:
   expected_shifts += 1
   print("DSG_PHYSICS_SHIFT gear=", car.gear, " rpm=", roundi(car.engine_rpm), " speed=", roundi(car.speed*3.6))
  audio.update_state(delta, "GOLF_R", car.engine_rpm, car.redline_rpm, car.throttle,
    car.shift_remaining > 0.0, true, false, car.gear)
  previous_gear = car.gear
 expect(expected_shifts >= 2, "The acceleration did not exercise multiple DSG shifts.")
 expect(audio.dsg_shift_count == expected_shifts, "Audio did not emit exactly one burst per loaded physical upshift.")
 print("DSG_MATCH shifts=", expected_shifts," bursts=",audio.dsg_shift_count)
 audio.update_state(DT, "GOLF_R", 6000, 6800, 1, false, false, false, car.gear)
 expect(not audio.dsg_player.playing, "Mute left the DSG burst running.")
 for player in audio.players: expect(not player.playing, "Mute left an engine layer running.")
 await create_timer(0.25).timeout
 recorder.set_recording_active(false)
 var recording := recorder.get_recording()
 expect(recording.data.size() > 44100 * 10, "No meaningful audio was captured.")
 var args := OS.get_cmdline_user_args()
 if not args.is_empty(): recording.save_to_wav(args[0])
 # Deterministic event edges: no burst on resume, downshift, coast, or held shift state.
 audio.update_state(DT, "GOLF_R", 5000, 6800, 1, false, true, false, 4)
 var before := audio.dsg_shift_count
 audio.update_state(DT, "GOLF_R", 5000, 6800, 1, true, true, false, 3)
 expect(audio.dsg_shift_count == before, "A downshift was mistaken for an upshift.")
 audio.update_state(0.3, "GOLF_R", 6000, 6800, 1, false, true, false, 3)
 for i in range(30): audio.update_state(DT, "GOLF_R", 6000, 6800, 1, true, true, false, 4)
 expect(audio.dsg_shift_count == before + 1, "Holding the shift flag repeated the burst.")
 audio.update_state(0.3, "GOLF_R", 6000, 6800, 0, false, true, false, 4)
 audio.update_state(DT, "GOLF_R", 6000, 6800, 0, true, true, false, 5)
 expect(audio.dsg_shift_count == before + 1, "A coasting shift emitted a full-load DSG burst.")
 audio.update_state(DT, "BNR34", 6000, 8000, 1, false, true, false, 3)
 audio.update_state(DT, "BNR34", 6000, 8000, 1, true, true, false, 4)
 expect(audio.dsg_shift_count == before + 1 and not audio.dsg_player.playing, "The DSG effect leaked into a different car.")
 audio.queue_free()
 AudioServer.remove_bus_effect(bus, 0)
 AudioServer.remove_bus(bus)
 recorder = null
 await create_timer(0.2).timeout
 if failures: quit(1)
 else:
  print("GOLF_DSG_QA_OK")
  quit()

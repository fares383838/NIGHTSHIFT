extends SceneTree
const VehicleAudio = preload("res://vehicle_audio.gd")
var voice: Node
var recorder: AudioEffectRecord
var failures := 0
func expect(ok: bool, message: String) -> void:
 if not ok:
  failures += 1
  push_error(message)
func _initialize() -> void:
 _run.call_deferred()
func _run() -> void:
 AudioServer.add_bus()
 var bus := AudioServer.bus_count - 1
 AudioServer.set_bus_name(bus, "EngineValidation")
 # Capture the engine bus before muting its send to the physical speakers.
 AudioServer.set_bus_mute(0, true)
 recorder = AudioEffectRecord.new()
 recorder.format = AudioStreamWAV.FORMAT_16_BITS
 AudioServer.add_bus_effect(bus, recorder)
 voice = VehicleAudio.new()
 root.add_child(voice)
 for player in voice.players:
  player.bus = "EngineValidation"
 expect(voice.recordings.size() == 5 and voice.recordings["A45S"] == voice.recordings["GOLF_R"], "AMG playback shares the turbo four-cylinder recordings.")
 for bank in voice.recordings.values():
  for sample in bank:
   expect(sample.get_length() > 0.35 and sample.loop_end > 0, "A recording is missing or cannot loop.")
 recorder.set_recording_active(true)
 for code in ["GOLF_R", "BNR34", "S14", "930", "A45S"]:
  for i in range(300):
   var time := float(i) / 60.0
   var rpm := 1000.0
   var throttle := 0.0
   var shifting := false
   if time > 0.6 and time < 4.0:
    var phase := fposmod((time - 0.6), 1.15) / 1.15
    rpm = lerpf(2800.0, 6700.0, phase)
    throttle = 1.0
    shifting = phase < 0.11
   elif time >= 4.0:
    rpm = lerpf(5200.0, 2000.0, time - 4.0)
   voice.update_state(1.0/60.0, code, rpm, 8000, throttle, shifting, true, false)
   for player in voice.players:
    expect(player.playing and not player.stream_paused, "A live layer unexpectedly stopped.")
    expect(is_finite(player.pitch_scale) and player.pitch_scale > 0, "Invalid playback pitch.")
   await create_timer(1.0/60.0).timeout
  voice.update_state(0.1, code, 1000, 8000, 0, false, false, false)
  for player in voice.players:
   expect(not player.playing and player.volume_db <= -79, "Mute did not silence an engine layer.")
  await create_timer(0.2).timeout
  print("RECORDED_AUDIO_BANK_OK ", code)
 recorder.set_recording_active(false)
 var recording := recorder.get_recording()
 var path := OS.get_cmdline_user_args()[0]
 expect(recording != null and recording.data.size() > 44100 * 15, "The real audio mixer produced no recording.")
 recording.save_to_wav(path)
 print("AUDIO_CAPTURE bytes=", recording.data.size(), " duration=", recording.get_length())
 AudioServer.remove_bus_effect(bus, 0)
 AudioServer.remove_bus(bus)
 voice.queue_free()
 recorder = null
 await create_timer(0.15).timeout
 if failures: quit(1)
 else:
  print("RECORDED_AUDIO_QA_OK")
  quit()




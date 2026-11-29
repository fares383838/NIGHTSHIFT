extends SceneTree
var game
func _initialize() -> void:
 _run.call_deferred()
func _run() -> void:
 AudioServer.set_bus_mute(0, true)
 game = load("res://main.tscn").instantiate()
 root.add_child(game)
 game.smoke = true
 await create_timer(0.07).timeout
 assert(game.engine_audio != null)
 game.traffic_option.button_pressed = false
 game.using_touch = false
 game._select_car(0)
 game._start()
 game.held.go = true
 await create_timer(3.2).timeout
 assert(game.engine_audio.players[0].playing)
 assert(game.engine_audio.dsg_shift_count >= 1)
 assert(game.engine_audio.players[0].playing)
 game.set_sound_enabled(false)
 await create_timer(0.07).timeout
 assert(not game.engine_audio.dsg_player.playing)
 for player in game.engine_audio.players: assert(not player.playing)
 game.set_sound_enabled(true)
 await create_timer(0.07).timeout
 for player in game.engine_audio.players: assert(player.playing)
 game._pause()
 await create_timer(0.07).timeout
 for player in game.engine_audio.players: assert(not player.playing)
 game._resume()
 await create_timer(0.07).timeout
 for player in game.engine_audio.players: assert(player.playing)
 game._show_menu()
 await create_timer(0.07).timeout
 for player in game.engine_audio.players: assert(not player.playing)
 game.queue_free()
 await create_timer(0.2).timeout
 print("NATIVE_RECORDED_AUDIO_INTEGRATION_OK")
 quit()



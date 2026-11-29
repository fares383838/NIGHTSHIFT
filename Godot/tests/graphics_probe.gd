extends SceneTree
func _initialize() -> void:
 _run.call_deferred()
func _run() -> void:
 var directory := OS.get_cmdline_user_args()[0]
 AudioServer.set_bus_mute(0,true)
 var game = load("res://main.tscn").instantiate()
 root.add_child(game)
 game.smoke = true
 game.set_process(false)
 game.set_physics_process(false)
 game._select_car(0)
 game._apply_paint(0)
 game._start()
 game.station = game.world.bridge_start + 115.0
 game.lateral = -3.5
 game._reset_dynamics(27.0)
 game._pose(game.player,game.station,game.lateral)
 game.camera_mode = 0
 game._follow_camera(0,true)
 var sun = game.world.get_node("RoseKey")
 for variant in ["bias045","bias085","no-shadow"]:
  sun.shadow_normal_bias = 0.85 if variant == "bias085" else 0.45
  sun.shadow_enabled = variant != "no-shadow"
  for i in range(6): await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(directory.path_join(variant+".png"))
 print("GRAPHICS_PROBE_OK")
 game.queue_free()
 await create_timer(.2).timeout
 quit()

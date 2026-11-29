extends SceneTree
const Visuals = preload("res://vehicle_visuals.gd")
func _initialize() -> void:
 _run.call_deferred()
func _run() -> void:
 var model = load("res://GolfR2019.tscn").instantiate()
 root.add_child(model)
 var rig = Visuals.new(model, {"code": "GOLF_R"})
 assert(rig._wheels.size() == 4)
 var front := 0
 for wheel in rig._wheels:
  assert(wheel.radius > 0.28 and wheel.radius < 0.35)
  if wheel.front: front += 1
 assert(front == 2)
 assert(rig._lenses.size() == 1 and rig._golf_rear_lamps != null)
 var cover := model.find_child("light_glass_R_red_glass_0", true, false) as MeshInstance3D
 var optic := cover.get_active_material(0) as ShaderMaterial
 assert(optic.shader == preload("res://golf_lamp_cover.gdshader"))
 assert(rig._body.get_node("OptiquesGolf7Phase2/Gauche/Hayon/ChambreRecul") is MeshInstance3D)
 assert(rig._body.get_node("OptiquesGolf7Phase2/Droite/Aile/StopDédié") is MeshInstance3D)
 var lamps = rig._golf_rear_lamps
 rig.update(0.1, 25, 1, true)
 for wheel in rig._wheels:
  assert(abs(wheel.spin.rotation.x) > 0.01)
  assert(abs(wheel.hub.rotation.y) > 0.01 if wheel.front else abs(wheel.hub.rotation.y) < 0.001)
 for lens in rig._lenses: assert(lens.emission_energy_multiplier > Visuals.TAIL_GLOW)
 for channel in ["running", "dual", "brake"]:
  assert(float(lamps._materials[channel].get_shader_parameter("energy")) == lamps.BRAKE_ENERGY)
 assert(optic.get_shader_parameter("brake_on"))
 for light in lamps._road_spill: assert(is_equal_approx(light.light_energy, 0.54))
 rig.update(1.0 / 60.0, 25, 0, false)
 assert(not optic.get_shader_parameter("brake_on"))
 for light in lamps._road_spill: assert(is_equal_approx(light.light_energy, 0.16))
 assert(float(lamps._materials.running.get_shader_parameter("energy")) == lamps.PARKING_ENERGY)
 assert(is_zero_approx(float(lamps._materials.brake.get_shader_parameter("energy"))))
 assert(is_zero_approx(rig._lenses[0].emission_energy_multiplier))
 lamps.set_indicator(lamps.Indicator.LEFT)
 lamps.advance(0.12, false)
 assert(is_equal_approx(float(lamps._materials.indicator[0].get_shader_parameter("phase")), 0.55))
 assert(is_zero_approx(float(lamps._materials.indicator[1].get_shader_parameter("energy"))))
 lamps.advance(0.35, true)
 assert(is_zero_approx(float(lamps._materials.indicator[0].get_shader_parameter("energy"))))
 assert(float(lamps._materials.reverse.get_shader_parameter("energy")) > 0.0)
 lamps.set_fog(true)
 assert(float(lamps._materials.fog.get_shader_parameter("energy")) > 0.0)
 rig.reset_motion()
 for channel in ["brake", "reverse", "fog"]:
  assert(is_zero_approx(float(lamps._materials[channel].get_shader_parameter("energy"))))
 var bounds := AABB()
 for node in model.find_children("*", "MeshInstance3D", true, false):
  var box: AABB = node.global_transform * node.get_aabb()
  bounds = bounds.merge(box) if bounds.has_surface() else box
 print("GOLF_MODEL_OK wheels=4 steerable=2 lamps=",rig._lenses.size()," bounds=",bounds)
 model.free()
 rig = null
 quit()

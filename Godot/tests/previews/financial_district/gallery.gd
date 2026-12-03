extends Node3D
## Standalone approval set. Cameras use promenade-local coordinates.
const PALMS := preload("res://assets/environment/miami/palm_tree_pack_lowpoly.glb")
const CENTERS := [-88., -53., -17., 17., 52., 90.]
const HEIGHTS := [86.72, 105.82, 55.12, 94.34, 74.05, 89.2]

func _ready() -> void:
	$Sun.basis = Basis.looking_at(Vector3(.42,-.104,.902),Vector3.UP)
	$Atmosphere.environment.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	var source := PALMS.instantiate()
	for i in 7:
		var palm := MeshInstance3D.new()
		palm.mesh = (source.find_child("MiamiPalm%d" % (1+i%3),true,false) as MeshInstance3D).mesh
		var bounds := palm.mesh.get_aabb()
		var scale_factor := (9.5+float(i%3)) / bounds.size.y
		palm.scale = Vector3.ONE*scale_factor
		palm.rotation.y = float(i)*2.25
		palm.position = Vector3([-107,-70,-35,0,34,72,109][i],-bounds.position.y*scale_factor,11.5)
		$Promenade.add_child(palm)
	source.free()
	compose($Camera,Vector3(10,38,235),Vector3(0,49,0),30.6)

func compose(camera: Camera3D, eye: Vector3, target: Vector3, field: float) -> void:
	camera.global_position = $Promenade.to_global(eye)
	camera.look_at($Promenade.to_global(target),Vector3.UP)
	camera.fov = field

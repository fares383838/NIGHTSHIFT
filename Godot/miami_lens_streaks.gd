extends MultiMeshInstance3D
## Single depth-tested batch for the emitting car lamps, not a screen-buffer
## blur. Completely disabled on Mobile; distant lighting is regular Glow.
var _front := Color("#baceff")
var _stop := Color("#ff6644")

func _ready() -> void:
	name="MiamiLensStreaks"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad:=QuadMesh.new()
	quad.size=Vector2(1.42,.142)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://miami_lens_streak.gdshader")
	quad.material=mat
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=quad
	batch.instance_count=2
	batch.visible_instance_count=0
	multimesh=batch
	custom_aabb=AABB(Vector3(-124000,-1000,-124000),Vector3(248000,2000,248000))
	hide()

func aim(camera: Camera3D, beam: Node3D, car: Node3D, length: float,width: float,
		night_supply: float,flash: bool,braking: bool,enabled: bool) -> void:
	if not enabled or not is_instance_valid(beam) or not is_instance_valid(car):
		hide()
		return
	var camera_delta := camera.global_position-car.global_position
	if camera_delta.length_squared()>585.0:
		hide()
		return
	var forward := car.global_basis.z.normalized()
	var facing := forward.dot(camera_delta.normalized())
	var is_front := facing>.27
	if not is_front and (facing>-.32 or not braking):
		hide()
		return
	var gain := (.49 if flash else .18*night_supply) if is_front else (.22 if braking else 0.0)*maxf(.42,night_supply)
	if gain < .018:
		hide()
		return
	var tint:=_front if is_front else _stop
	tint.a=gain
	for i in 2:
		var hand:=float(i)*2.0-1.0
		var point: Vector3
		if is_front and beam.get_child_count()>=2:
			point=(beam.get_child(i) as Node3D).global_position+forward*.12
		else:
			point=car.to_global(Vector3(hand*width*.36,.66,-length*.5-.035))
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,to_local(point)))
		multimesh.set_instance_color(i,tint)
	multimesh.visible_instance_count=2
	show()

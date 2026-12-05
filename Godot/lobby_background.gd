extends Node3D
## A real route preview on Home, a stationary rooftop on Garage and Career.
const Visuals = preload("res://vehicle_visuals.gd")
const RenderQuality = preload("res://render_quality.gd")
const CarPaint = preload("res://car_paint.gd")
const Rooftop = preload("res://lobby_rooftop_scenery.gd")
const PreviewRoute = preload("res://lobby_rolling_route.gd")
const LowBeams = preload("res://low_beams.gd")
const ROLLING_SPEED := 39.0 # 140 km/h, independent of the player's race or progression.
const SHOWROOM_PAINT := Color("#f2f0e7")
const SHOTS := [
	Vector4(6.54,1.80,44.0,.721),
	Vector4(5.96,1.32,45.0,.712),
	Vector4(7.58,2.13,46.0,.756),
	Vector4(6.69,1.78,44.0,.726),
]
const SHOT_YAW := [0.55,1.16,.33,2.51]
const SHOT_LOOK_Y := [.72,.56,.77,.76]
var rig: RefCounted
var vehicle: Node3D
var active := false
var _angle: float=SHOT_YAW[0]
var _angles_tween: Tween
var _frame: Vector4=SHOTS[0]
var _look_height: float=SHOT_LOOK_Y[0]
var _page := 0
var _roof: Rooftop
var _rooftop_environment: Environment
var _mobile_profile := -1
var _fit := 1.0
var _model_box := Vector3(1.82,1.56,4.28)
var _car_paint := SHOWROOM_PAINT
var _paint_name := ""
var _career_finish := 0
var _cyan_box: OmniLight3D
var _soft_box: OmniLight3D
var _settings_atmosphere: Environment
var _rolling: PreviewRoute
var _rolling_world: WanganWorld
var _rolling_miami := true
var rolling_distance_m := 0.0
var _graphics_options := {}
var _rolling_beams: LowBeams
var _contact: MeshInstance3D
var _rolling_elapsed := 0.0
var _rolling_loop_shade: ColorRect
@onready var camera: Camera3D = $CinematicCamera


func _ready() -> void:
	# Main copies this legacy atmosphere and these unmodified directional
	# nodes into Yokohama immediately after adding the Lobby node. Switch
	# only our camera to the new isolated environment on graphics setup.
	camera.environment=_atmosphere(false)
	_settings_atmosphere=camera.environment.duplicate() as Environment
	_rooftop_environment=_atmosphere(true)
	_roof=Rooftop.new()
	_roof.name="MiamiRooftop"
	add_child(_roof)
	_roof.build()
	_cyan_box=_soft_light("IndigoSoftBox",Vector3(3.1,2.56,-2.36),Color("#75bbff"),1.26,7.1)
	_soft_box=_soft_light("WarmSoftBox",Vector3(-3.10,3.54,4.32),Color("#ffe3cf"),1.02,8.35)
	var under_ui:=CanvasLayer.new()
	under_ui.layer=0
	add_child(under_ui)
	_rolling_loop_shade=ColorRect.new()
	_rolling_loop_shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_rolling_loop_shade.color=Color("#070c14")
	under_ui.add_child(_rolling_loop_shade)
	_rolling_loop_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rolling_loop_shade.hide()
	get_viewport().size_changed.connect(_layout_camera)
	_layout_camera()
	set_active(false)


func _atmosphere(rooftop:bool) -> Environment:
	var result:=Environment.new()
	var sky:=Sky.new()
	var mat:=ShaderMaterial.new()
	if rooftop:
		mat.shader=preload("res://lobby_rooftop_sky.gdshader")
		mat.set_shader_parameter("veils",preload("res://assets/lobby_nebula_dust.png"))
	else:
		mat.shader=preload("res://lobby_nebula.gdshader")
		mat.set_shader_parameter("dust",preload("res://assets/lobby_nebula_dust.png"))
	sky.sky_material=mat
	sky.process_mode=Sky.PROCESS_MODE_QUALITY if rooftop else Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size=Sky.RADIANCE_SIZE_256
	result.sky=sky
	result.background_mode=Environment.BG_SKY
	result.background_energy_multiplier=1.0
	result.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	result.ambient_light_color=Color("#b7c8f2") if rooftop else Color("#c2a2ed")
	result.ambient_light_energy=.42 if rooftop else .44
	result.ambient_light_sky_contribution=.30 if rooftop else .33
	result.fog_enabled=not rooftop
	result.fog_density=.000085
	result.fog_light_color=Color("#18132c")
	result.fog_sky_affect=0.0
	result.fog_sun_scatter=0.0
	return result


func _soft_light(title:String,at:Vector3,tint:Color,energy:float,reach:float) -> OmniLight3D:
	var lamp:=OmniLight3D.new()
	lamp.name=title
	lamp.position=at
	lamp.light_color=tint
	lamp.light_energy=energy
	lamp.light_specular=.69
	lamp.light_volumetric_fog_energy=0.0
	lamp.omni_range=reach
	lamp.omni_attenuation=1.35
	add_child(lamp)
	return lamp


func apply_graphics_profile(options: Dictionary) -> void:
	_graphics_options=options.duplicate()
	var profile:=int(options.get("mobile_profile",-1))
	_mobile_profile=profile
	if not _rolling:
		camera.far=128.0 if profile==0 else 178.0
	var key:DirectionalLight3D=$RoseKey
	var rim:DirectionalLight3D=$VioletRim
	RenderQuality.apply(_rooftop_environment,key,options,true)
	_rooftop_environment.ambient_light_color=Color("#b8c5e5")
	_rooftop_environment.ambient_light_energy=.43 if profile<0 else .49
	_rooftop_environment.ambient_light_sky_contribution=.28
	_rooftop_environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	_rooftop_environment.tonemap_exposure=1.03
	_rooftop_environment.tonemap_white=4.5
	_rooftop_environment.adjustment_enabled=false
	_rooftop_environment.fog_enabled=false
	_rooftop_environment.volumetric_fog_enabled=false
	_rooftop_environment.ssao_enabled=false
	_rooftop_environment.ssil_enabled=false
	_rooftop_environment.ssr_enabled=false
	var can_glow:=int(options.get("glow",1))>0 and profile!=0
	_rooftop_environment.glow_enabled=can_glow
	_rooftop_environment.glow_intensity=.22
	_rooftop_environment.glow_hdr_threshold=1.5
	_rooftop_environment.glow_bloom=0.0
	key.rotation_degrees=Vector3(-42.,162.,0.)
	key.light_color=Color("#ffe2e7")
	key.light_energy=.78 if profile<0 else .72
	key.light_specular=.38
	key.directional_shadow_max_distance=13.0
	key.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	key.shadow_blur=1.45
	rim.rotation_degrees=Vector3(-29.,-82.,0.)
	rim.light_color=Color("#7fa8f9")
	rim.light_energy=.54
	rim.light_specular=.42
	_cyan_box.visible=profile!=0 and (_page==1 or _page==3)
	_soft_box.light_energy=1.02 if profile!=0 else .76
	_roof.set_mobile(profile)
	if is_instance_valid(vehicle) and not _paint_name.is_empty():
		set_paint(_car_paint,_paint_name,profile>=0,_career_finish)
	if _rolling:
		_begin_rolling()
	else:
		_layout_camera()


func set_active(on:bool) -> void:
	active=on
	visible=on
	process_mode=Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	set_process(on)
	if on:
		_sync_backdrop()
		camera.make_current()
	else:
		_drop_rolling()
		camera.far=128.0 if _mobile_profile==0 else 178.0
		if _angles_tween and _angles_tween.is_valid():
			_angles_tween.kill()
		_snap_page(_page)


func bind_rolling_world(world: WanganWorld) -> void:
	_rolling_world=world


func set_rolling_course(miami:bool) -> void:
	if _rolling_miami==miami:
		return
	_rolling_miami=miami
	if active and _page==0:
		_begin_rolling()


func _sync_backdrop() -> void:
	var showroom:=_page==1 or _page==3
	_roof.visible=showroom
	$RoseKey.visible=showroom
	$VioletRim.visible=showroom
	$WheelFill.visible=showroom
	_cyan_box.visible=showroom and _mobile_profile!=0
	_soft_box.visible=showroom
	$Vehicle.visible=_page!=2
	if _page==0:
		if not _rolling:
			_begin_rolling()
		return
	_drop_rolling()
	camera.environment=_rooftop_environment if showroom else _settings_atmosphere
	camera.far=128.0 if _mobile_profile==0 else 178.0
	_layout_camera()


func _begin_rolling() -> void:
	_drop_rolling()
	if not is_instance_valid(_rolling_world):
		return
	_rolling=PreviewRoute.new()
	_rolling.bind_world(_rolling_world)
	if not _rolling.setup(_rolling_miami,_graphics_options):
		_rolling=null
		return
	_rolling_world.show()
	camera.environment=_rolling.environment()
	if _rolling_miami:
		camera.far=260.0 if _mobile_profile>=0 else 365.0
	else:
		camera.far=525.0 if _mobile_profile>=0 else 930.0
	rolling_distance_m=_rolling.start_distance_m
	_rolling_elapsed=0.0
	_rolling.stream_at(rolling_distance_m)
	if _rolling_beams:
		_rolling_beams.show()
	if _contact:
		_contact.show()
	_update_rolling_pose()


func _drop_rolling() -> void:
	if _rolling:
		camera.environment=_rooftop_environment
		_rolling_world.hide()
		_rolling.release()
		_rolling=null
	if _rolling_loop_shade:
		_rolling_loop_shade.hide()
	$Vehicle.transform=Transform3D.IDENTITY
	if _rolling_beams:
		_rolling_beams.hide()
	if _contact:
		_contact.hide()
	if rig and _rolling_elapsed>0.0:
		rig.reset_motion()
		rig.update(.05,0.0,0.0,false)
		_seat_ground()
	_rolling_elapsed=0.0


func set_vehicle(scene:PackedScene,info:Dictionary) -> void:
	if scene==null:
		return
	_rolling_beams=null
	_contact=null
	for child in $Vehicle.get_children():
		$Vehicle.remove_child(child)
		child.queue_free()
	vehicle=scene.instantiate() as Node3D
	if not vehicle:
		return
	$Vehicle.add_child(vehicle)
	rig=Visuals.new(vehicle,info)
	if str(info.get("code",""))=="GOLF_R":
		var lenses:=RenderQuality.golf_headlights(vehicle)
		for lens in lenses:
			lens.emission_enabled=true
			lens.emission=Color("#a8ccff")
			lens.emission_energy_multiplier=1.28
	rig.update(.05,0.0,0.0,false)
	_seat_ground()
	_model_box=Vector3(float(info.get("width",1.82)),1.57,float(info.get("length",4.28)))
	_fit=clampf(maxf(_model_box.z/4.28,_model_box.x/1.82),.94,1.18)
	_rolling_beams=LowBeams.new()
	rig._body.add_child(_rolling_beams)
	_rolling_beams.position=-Visuals.BODY_PIVOT
	_rolling_beams.build(_model_box.x,_model_box.z,bool(info.get("halogen",false)))
	_rolling_beams.set_detailed(false)
	_rolling_beams.visible=_rolling!=null
	_add_contact_stamp()
	_layout_camera()
	set_paint(SHOWROOM_PAINT,str(info.get("paint","")),_mobile_profile>=0)


func set_paint(color:Color,material_name:String,mobile:=false,career_finish:=0) -> void:
	_car_paint=color
	_paint_name=material_name
	_career_finish=clampi(career_finish,0,2)
	if is_instance_valid(vehicle):
		CarPaint.apply(vehicle,material_name,color,mobile or RenderingServer.get_current_rendering_method()=="mobile",_career_finish)


func focus_page(index:int) -> void:
	var chosen:=clampi(index,0,SHOTS.size()-1)
	if _page==chosen:
		return
	_page=chosen
	if _angles_tween and _angles_tween.is_valid():
		_angles_tween.kill()
	if not active:
		_snap_page(chosen)
		return
	_sync_backdrop()
	if chosen==0:
		return
	var initial_angle:=_angle
	var initial_frame:=_frame
	var initial_height:=_look_height
	var angular_travel:=angle_difference(initial_angle,float(SHOT_YAW[chosen]))
	var duration:=.69+absf(angular_travel)*.20
	_angles_tween=create_tween()
	_angles_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_angles_tween.tween_method(func(t:float)->void:
		_angle=initial_angle+angular_travel*t
		_frame=initial_frame.lerp(SHOTS[chosen],t)
		_look_height=lerpf(initial_height,float(SHOT_LOOK_Y[chosen]),t)
		_layout_camera(),0.0,1.0,duration)


func _snap_page(index:int) -> void:
	_angle=float(SHOT_YAW[index])
	_frame=SHOTS[index]
	_look_height=float(SHOT_LOOK_Y[index])
	_layout_camera()


func _layout_camera() -> void:
	if not is_instance_valid(camera):
		return
	if _rolling:
		_update_rolling_pose()
		return
	var resolution:=get_viewport().get_visible_rect().size
	var aspect:=clampf(resolution.x/maxf(1.0,resolution.y),.56,3.10)
	var pivot:=Vector3(0.,_look_height,0.)
	var radius:=minf(10.2,_frame.x*_fit*maxf(1.0,1.30/aspect))
	var outward:=Vector3(sin(_angle),0.0,cos(_angle))
	var right:=Vector3.UP.cross(outward)
	var normal_center:float=lerpf(.55,_frame.w,smoothstep(.70,1.55,aspect))
	var horizontal_tangent:=tan(deg_to_rad(_frame.z)*.5)*aspect
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.fov=_frame.z
	if aspect<1.08:
		camera.keep_aspect=Camera3D.KEEP_WIDTH
		camera.fov=_frame.z*1.50
		horizontal_tangent=tan(deg_to_rad(camera.fov)*.5)
	var view_width:=maxf(1.0,resolution.x)
	for _attempt in 3:
		var aim_distance:=Vector3(0.,_frame.y-_look_height,radius).length()
		camera.position=outward*radius+Vector3.UP*_frame.y
		var shift:float=(normal_center-.5)*2.0*horizontal_tangent*aim_distance
		camera.look_at(pivot-right*shift,Vector3.UP)
		var outer:=0.0
		# A conservative real vehicle envelope keeps both side-view wheels in
		# the picture. Evaluated only on camera layout or a brief page Tween.
		for x in [-.5,.5]:
			for z in [-.5,.5]:
				for y in [0.0,1.0]:
					var corner:=Vector3(x*_model_box.x,y*_model_box.y,z*_model_box.z)
					var screen_x:=camera.unproject_position(to_global(corner)).x/view_width
					outer=maxf(outer,maxf(screen_x-normal_center,normal_center-screen_x))
		var limit:=minf(1.0-normal_center-.028,normal_center-(.44 if aspect>1.40 else .055))
		if outer<=limit or radius>=10.18:
			break
		radius=minf(10.20,radius*clampf(outer/maxf(.05,limit),1.01,1.28))


func _seat_ground() -> void:
	if not is_instance_valid(vehicle) or not rig:
		return
	var bottom:=INF
	for wheel in rig._wheels:
		var in_model:Transform3D=Visuals._relative_transform(wheel.hub,vehicle)
		bottom=minf(bottom,in_model.origin.y-float(wheel.radius)*in_model.basis.y.length())
	if is_finite(bottom):
		vehicle.position.y=.003-bottom


func _add_contact_stamp() -> void:
	var falloff:=Gradient.new()
	falloff.offsets=PackedFloat32Array([0.0,.62,1.0])
	falloff.colors=PackedColorArray([Color("#050913bd"),Color("#070a125c"),Color("#070a1200")])
	var texture:=GradientTexture2D.new()
	texture.gradient=falloff
	texture.width=64
	texture.height=64
	texture.fill=GradientTexture2D.FILL_RADIAL
	texture.fill_from=Vector2(.5,.5)
	texture.fill_to=Vector2(1.,.5)
	var material:=StandardMaterial3D.new()
	material.albedo_texture=texture
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	var footprint:=PlaneMesh.new()
	footprint.size=Vector2(_model_box.x*1.35,_model_box.z*1.12)
	_contact=MeshInstance3D.new()
	_contact.name="RollingContact"
	_contact.mesh=footprint
	_contact.material_override=material
	_contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	$Vehicle.add_child(_contact)
	_contact.position.y=.018
	_contact.visible=_rolling!=null


func _update_rolling_pose() -> void:
	var pose:Transform3D=_rolling.road_pose(_rolling.wrap_station(rolling_distance_m))
	$Vehicle.transform=pose
	var viewport_size:=get_viewport().get_visible_rect().size
	var aspect:=clampf(viewport_size.x/maxf(1.,viewport_size.y),.56,3.10)
	# Opposite angles sell the map switch: Miami chase / Wangan front low.
	# Always offset towards the lanes rather than through the roadside wall.
	var breath:=sin(_rolling_elapsed*.38)
	var focal:=Vector3(0.,.67,0.)
	var camera_local:=Vector3(3.2+.22*breath,1.54+.05*breath,-6.0 if _rolling_miami else 5.85)
	camera_local*=maxf(1.0,1.37/aspect)*_fit*1.065
	camera.keep_aspect=Camera3D.KEEP_HEIGHT if aspect>=1.08 else Camera3D.KEEP_WIDTH
	camera.fov=43.0 if aspect>=1.08 else 64.5
	var horizontal:=tan(deg_to_rad(camera.fov)*.5)*(aspect if aspect>=1.08 else 1.0)
	var center:=lerpf(.56,.703,smoothstep(.70,1.58,aspect))
	var aim_right:=Vector3.UP.cross(camera_local-focal).normalized()
	var shift:=(center-.5)*2.0*horizontal*camera_local.distance_to(focal)
	camera.position=pose*camera_local
	camera.look_at(pose*(focal-aim_right*shift),pose.basis.y)


func _process(dt:float) -> void:
	if _rolling:
		var step:=minf(dt,.10)
		_rolling_elapsed+=step
		rolling_distance_m+=ROLLING_SPEED*step
		var at:=_rolling.wrap_station(rolling_distance_m)
		_rolling.stream_at(at)
		_update_rolling_pose()
		if rig:
			rig.update(step,ROLLING_SPEED,0.,false)
			if _mobile_profile>=0 or _rolling_world.wants_miami_vehicle_reflections():
				_rolling.update_hero_reflections($Vehicle)
		_update_loop_shade(at)
	elif rig and (_page==1 or _page==3):
		rig.update(dt,0.,0.,false)


func _update_loop_shade(at: float) -> void:
	# Hide the editorial loop cut with a few frames of ink behind the menu.
	var edge_m:=ROLLING_SPEED*.20
	var before:=smoothstep(_rolling.loop_end_distance_m-edge_m,_rolling.loop_end_distance_m,at)
	var after:=0.0
	if rolling_distance_m>=_rolling.loop_end_distance_m:
		after=1.0-smoothstep(_rolling.start_distance_m,_rolling.start_distance_m+edge_m,at)
	var opacity:=maxf(before,after)
	_rolling_loop_shade.visible=opacity>.001
	_rolling_loop_shade.modulate.a=opacity

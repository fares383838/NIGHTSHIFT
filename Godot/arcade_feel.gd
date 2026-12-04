extends Node3D
## Two reusable plume meshes per real outlet, no particle systems or point lights.
## Holds its stock timed intro interface and loaded-shift trigger.
var flame_time := 0.0
var camera_kick := 0.0
var _jets: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _jet_rest: Array[Vector3] = []
var _jet_stock_colors: Array[Color] = []
var _outlets: Array[Vector3] = []
var _intro_sampled := false
var _was_throttle := false
var _previous_load := 0.0
var _debounce := 0.0
var _duration := .15
var _event_power := 0.0
static var _plume_profile: GradientTexture2D


func build(info: Dictionary) -> void:
	if _plume_profile == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, .13, .45, .72, 1.0])
		ramp.colors = PackedColorArray([Color(1.,.98,.93,.10),Color.WHITE,Color(1.,.83,.56,.64),Color(1.,.56,.31,.23),Color(1.,.36,.18,.0)])
		_plume_profile = GradientTexture2D.new()
		_plume_profile.gradient = ramp
		_plume_profile.width = 4
		_plume_profile.height = 64
		_plume_profile.fill_from = Vector2(.5,1.0)
		_plume_profile.fill_to = Vector2(.5,.0)
	var outlets: Array = info.get("exhausts", []).duplicate()
	if not info.has("exhausts"):
		if info.code=="GOLF_R":
			# Four outlet mouths of the stock Golf mesh, in chassis metres.
			for side: float in [-1.0, 1.0]:
				outlets.append(Vector3(side*.456,.273,-2.059))
				outlets.append(Vector3(side*.579,.279,-2.038))
		else:
			var locations: Array = [-0.64, 0.64] if info.code=="930" else [-0.58]
			for x in locations:
				outlets.append(Vector3(x,0.27,-float(info.length)*.5+.09))
	for outlet: Vector3 in outlets:
		for layer in 2:
			var is_core := layer==1
			var cone := CylinderMesh.new()
			cone.radial_segments=9 if is_core else 8
			cone.rings=1
			cone.top_radius=.005 if is_core else .008
			cone.bottom_radius=.044 if is_core else .065
			cone.height=.30 if is_core else .43
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			material.albedo_texture = _plume_profile
			material.albedo_color = Color("#ffb85d") if is_core else Color("#675fff")
			var jet := MeshInstance3D.new()
			jet.mesh=cone
			jet.material_override=material
			jet.rotation.x=-PI*.5
			jet.position=outlet-Vector3.BACK*cone.height*.5
			jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(jet)
			_jets.append(jet)
			_materials.append(material)
			_jet_rest.append(jet.position)
			_jet_stock_colors.append(material.albedo_color)
			_outlets.append(outlet)
	reset()


func reset() -> void:
	_intro_sampled=false
	flame_time=0.0
	camera_kick=0.0
	_was_throttle=false
	_previous_load=0.0
	_debounce=0.0
	_event_power=0.0
	for i in _jets.size():
		var jet := _jets[i]
		jet.hide()
		jet.scale = Vector3.ONE
		jet.position = _jet_rest[i]
		_materials[i].albedo_color = _jet_stock_colors[i]


func advance(dt: float, previous_gear: int, next_gear: int, rpm_ratio: float, throttle: bool, low: bool, boost := 0.0) -> void:
	if _intro_sampled:
		reset()
	flame_time=maxf(0.0,flame_time-dt)
	_debounce=maxf(0.0,_debounce-dt)
	camera_kick=move_toward(camera_kick,0.0,dt*6.0)
	var upshift := next_gear>previous_gear and previous_gear>=1 and rpm_ratio>.77 and throttle
	# A loaded turbo overruns briefly when the real pedal is released. The
	# previous sample, not the current boost after lift, decides eligibility.
	var lift := _was_throttle and not throttle and rpm_ratio>.68 and _previous_load>.31
	if upshift or (lift and _debounce<=0.0):
		_duration=.146 if upshift else .116
		flame_time=_duration
		_event_power=.92 if upshift else lerpf(.48,.78,clampf(_previous_load,0.0,1.0))
		_debounce=.45
		if upshift:
			camera_kick=.72 if low else 1.0
	_was_throttle=throttle
	_previous_load=boost
	if flame_time<=0.0:
		for jet in _jets:
			jet.hide()
		return
	var t:=1.-flame_time/_duration
	var force:=_event_power*smoothstep(-.07,.15,t)*(1.-smoothstep(.32,1.,t))
	_render_plume(force,t,low,false)


## Same vehicle-local geometry and material used in driving, with the
## authored intro's sole brief throttle release. A skip resets its state.
func sample_intro(remaining: float, intensity: float, t: float, low: bool) -> void:
	_intro_sampled=true
	flame_time=maxf(0.,remaining)
	camera_kick=0.
	_render_plume(clampf(intensity,0.,1.) if flame_time>0.0 else 0.0,t*3.1,low,true)


func _render_plume(force: float, phase: float, low: bool, intro: bool) -> void:
	for i in _jets.size():
		var jet:=_jets[i]
		var core:=i%2==1
		jet.visible=force>.015 and (not low or core)
		if not jet.visible:
			continue
		var length:=lerpf(.22,1.17 if core else 1.23,force)
		if not intro:
			length*=.91+.09*sin(phase*29.0+float(i)*.83)
		var radius:=lerpf(.56,1.07,force)
		jet.scale=Vector3(radius,length,radius)
		jet.position=_outlets[i]-Vector3.BACK*((.30 if core else .43)*length*.5)
		var material:=_materials[i]
		var color := _jet_stock_colors[i]
		if intro:
			color = Color("#ffedc8") if core else Color("#ff924e")
		elif core:
			color = Color("#ffb85d").lerp(Color("#ffe3a5"),force*.79)
		var pulse := .90+.10*sin(phase*27.0+float(i)*.83)
		color.a = force*pulse*(.96 if core else .57)
		material.albedo_color = color

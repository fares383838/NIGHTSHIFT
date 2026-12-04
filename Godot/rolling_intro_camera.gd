extends RefCounted
## Four clean edits, with deterministic vehicle-mounted dollies within each shot.
## No springs, road shake, oscillation, wall-clock time or frame-rate offsets.
const END := 5.2
const FRONT_CUT := 1.30
const AERIAL_CUT := 2.60
const HERO_CUT := 3.90
const FOLLOW_START := 4.50
const CABIN_START := 4.18
const FOCUS_META := &"rolling_intro_focus"


static func apply(game, t: float, _rev: float, _impact: float) -> void:
	var camera: Camera3D = game.camera
	var car: Node3D = game.player
	var info: Dictionary = game.CAR_DATA[game.selected]
	var nose := float(info.length) * .5
	var flank := float(info.width) * .5
	# Local +X is opposite the course's positive lateral coordinate.
	# Keep the closest rails on the far side of the low dollies.
	var inboard := -1.0 if float(game.lateral) <= 0.0 else 1.0
	var time := clampf(t, 0.0, END)
	var eye := Vector3.ZERO
	var aim := Vector3.ZERO
	var focus := Vector3.ZERO
	var lens := 50.0
	var clipping := .075
	if time < FRONT_CUT:
		var u := _drift(time / FRONT_CUT)
		var front := _wheel_local(game,true,inboard,Vector3(inboard*flank*.80,.30,nose*.61))
		var rear := _wheel_local(game,false,inboard,Vector3(inboard*flank*.80,.30,-nose*.61))
		var hub := front.lerp(rear, u)
		# Start on the front rotor and travel down the sill to the rear rim.
		# Aim above the hub, keeping the wheel clear of the lower letterbox.
		eye = Vector3(inboard*(flank + lerpf(1.43,1.71,u)),
			maxf(.43,hub.y+lerpf(.18,.23,u)),hub.z+lerpf(.66,-.32,u))
		aim = Vector3(hub.x,hub.y+.25,hub.z+lerpf(-.19,.26,u))
		focus = Vector3(hub.x,hub.y+.10,hub.z)
		lens = lerpf(49.0,53.0,u)
	elif time < AERIAL_CUT:
		var u := _drift((time-FRONT_CUT) / (AERIAL_CUT-FRONT_CUT))
		# Low three-quarter grille. Both projectors remain clear for both
		# light pulses rather than being hidden on the far front corner.
		eye = Vector3(inboard*(flank + lerpf(.88,.16,u)),
			lerpf(.66,.93,u),nose+lerpf(2.34,2.92,u))
		aim = Vector3(inboard*lerpf(.14,.02,u),lerpf(.67,.75,u),nose-.14)
		focus = Vector3(0.0,.62,nose-.10)
		lens = lerpf(51.5,47.0,u)
	elif time < HERO_CUT:
		var u := _drift((time-AERIAL_CUT) / (HERO_CUT-AERIAL_CUT))
		# Start low and close long enough for the hand-off flame, then release
		# into a rear-diagonal rise. Aim down the road to retain the horizon,
		# ocean-side verge and the skyline instead of looking at the roof.
		eye = Vector3(lerpf(inboard*1.15,2.72,u),
			lerpf(1.43,5.75,u),-nose-lerpf(2.45,8.35,u))
		aim = Vector3(lerpf(inboard*.14,-.48,u),lerpf(.80,1.40,u),lerpf(-nose*.28,9.3,u))
		focus = Vector3(0.0,.70,-nose*.34)
		lens = lerpf(53.5,60.0,u)
		clipping = .090
	else:
		var u := _drift((time-HERO_CUT) / (END-HERO_CUT))
		# Hero rear starts above the shoulder and descends towards chase.
		eye = Vector3(lerpf(inboard*1.11,0.0,u),lerpf(2.65,1.38,u),
			-nose-lerpf(3.55,2.62,u))
		aim = Vector3(inboard*lerpf(.11,0.0,u),lerpf(.83,.74,u),lerpf(-nose*.24,.08,u))
		focus = Vector3(0.0,.62,-nose*.42)
		lens = lerpf(48.5,46.0,u)

	var cinematic := _look(car, eye, aim)
	camera.set_meta(FOCUS_META,car.to_global(focus))
	var cabin: bool = game.camera_mode == game.CAMERA_COCKPIT
	var bonnet: bool = game.camera_mode == 1
	var blend_start := CABIN_START if cabin or bonnet else FOLLOW_START
	if time <= blend_start:
		camera.global_transform = cinematic
		camera.fov = lens
		camera.near = clipping
		return

	# Ask for the exact native pose. The player disables procedural vibration
	# while this is evaluated, so there is no last-frame camera snap.
	game._follow_camera(0.0,true)
	if time >= END:
		return
	var native := camera.global_transform
	var optical_native := camera.fov
	var near_native := camera.near
	var u := clampf((time-blend_start) / (END-blend_start),0.0,1.0)
	var blend := _ease(u)
	var shot := cinematic.interpolate_with(native,blend)
	if cabin or bonnet:
		var native_eye := car.to_local(native.origin)
		# Swing outside the rear quarter before advancing. Cross the near
		# glazing at seat height for cockpit; lift above the panel for bonnet.
		var bypass := inboard*(flank+.42)
		var detour := Vector3(lerpf(eye.x,bypass,_ease(u/.39)),
			lerpf(eye.y,native_eye.y+(.40 if bonnet else .025),_ease(u/.45)),
			lerpf(eye.z,native_eye.z,_ease((u-.075)/.84)))
		var approach := _ease((u-.57)/.43)
		detour.x = lerpf(detour.x,native_eye.x,approach)
		detour.y = lerpf(detour.y,native_eye.y,approach)
		shot.origin = car.to_global(detour)
		if cabin:
			game.cockpit.set_active(absf(detour.x) < flank+.12)
	camera.global_transform = shot
	camera.fov = lerpf(lens,optical_native,blend)
	camera.near = lerpf(clipping,near_native,blend)


static func focus_distance(game) -> float:
	var camera: Camera3D = game.camera
	var car: Node3D = game.player
	var target: Vector3 = camera.get_meta(FOCUS_META,car.to_global(Vector3(0.0,.60,-1.0)))
	# Pixel-space focus should be driven by axial depth, not radial distance.
	return clampf((target-camera.global_position).dot(-camera.global_basis.z.normalized()),.55,22.0)


static func _wheel_local(game, is_front: bool, side: float, fallback: Vector3) -> Vector3:
	if game.vehicle_rig != null:
		for wheel in game.vehicle_rig._wheels:
			if wheel.front == is_front and is_instance_valid(wheel.hub):
				var hub: Vector3 = game.player.to_local(wheel.hub.global_position)
				if hub.x*side > .12:
					return hub
	return fallback


static func _look(car: Node3D, eye: Vector3, aim: Vector3) -> Transform3D:
	var position := car.to_global(eye)
	var direction := car.to_global(aim)-position
	return Transform3D(Basis.looking_at(direction,Vector3.UP),position)


static func _ease(value: float) -> float:
	var u := clampf(value,0.0,1.0)
	return u*u*u*(10.0+u*(-15.0+6.0*u))


static func _drift(value: float) -> float:
	var u := clampf(value,0.0,1.0)
	# Quintic ease plus low linear creep means the shot is never frozen while
	# its acceleration remains smooth. These phases do not bridge edit cuts.
	return lerpf(_ease(u),u,.18)

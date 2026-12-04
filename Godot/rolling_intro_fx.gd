extends RefCounted
## Pure, vehicle-local cues for the rolling intro. Sampling the same time
## always yields the same lights, regardless of FPS or whether a shot was skipped.
const DURATION := 5.2
const TAIL_START := 0.24
const FRONT_START := 1.41
const FLAME_START := 2.85
const FLAME_PEAK := 2.93
const FLAME_END := 3.03


static func _pulse(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(peak, end, t))


static func rev(t: float) -> float:
	# One rev that sounds like a brief neutral blip. Only the local audio
	# presentation uses this curve; the rolling drivetrain stays coupled.
	# Leave room below redline for the richest recording without the limiter.
	return 0.87 * _pulse(t, 2.64, 2.86, 3.15)


static func tail_on(t: float) -> bool:
	return t >= TAIL_START


static func front_on(t: float) -> bool:
	return t >= FRONT_START


static func beams_on(t: float) -> bool:
	# Two steady high-beam pulses in the front shot. DRLs remain on in
	# between: the high beams, not the entire lamp, are switched back off.
	return (1.73 <= t and t < 1.90) or (2.11 <= t and t < 2.28)


static func flame_intensity(t: float) -> float:
	# Just one short pearl as the throttle is released, not a series of pops.
	return _pulse(t, FLAME_START, FLAME_PEAK, FLAME_END)


static func flame(t: float) -> float:
	# Compatible with ArcadeFeel's positive flame_time flag for LAN. Always
	# real remaining shot time; never accumulate or carry it into driving.
	return FLAME_END - t if FLAME_START <= t and t < FLAME_END else 0.0


static func impact(_t: float) -> float:
	return 0.0


static func body_offset(_t: float, _rev_level: float) -> Vector3:
	return Vector3.ZERO

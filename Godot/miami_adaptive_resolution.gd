extends RefCounted
## Pixel budget only: no traffic, route, physics or replay inputs. Step slowly
## to avoid resize churn and use a longer stable period to recover crispness.
const TARGET := 1.0/60.0
const FLOOR_BY_PROFILE := [.46,.49,.56]
var _profile := -1
var _ceiling := 1.0
var _sample := 0.0
var _pressure := 0.0
var _headroom := 0.0
var _average := TARGET
var _ignore := 0.0

func forget() -> void:
	_profile = -1
	_sample = 0.0
	_pressure = 0.0
	_headroom = 0.0
	_average = TARGET
	_ignore = 0.0

func observe(view: Viewport, dt: float, profile: int) -> void:
	if profile < 0:
		if _profile >= 0:
			view.scaling_3d_scale = _ceiling
			forget()
		return
	if _profile != profile:
		forget()
		_profile = profile
		_ceiling = view.scaling_3d_scale
		_ignore = 1.25
	if dt <= 0.0:
		return
	_ignore = maxf(0.0,_ignore-dt)
	if _ignore>0.0:
		return
	var frame := minf(dt,.095)
	_average = lerpf(_average,frame,1.0-exp(-frame*4.8))
	_sample += frame
	if _sample < .42:
		return
	if _average > TARGET*1.14:
		_pressure += _sample
		_headroom = 0.0
	elif _average < TARGET*1.035:
		_headroom += _sample
		_pressure = 0.0
	else:
		_pressure = maxf(0.0,_pressure-_sample)
		_headroom = maxf(0.0,_headroom-_sample)
	_sample=0.0
	var current := view.scaling_3d_scale
	var floor_scale := minf(_ceiling,FLOOR_BY_PROFILE[profile])
	if _pressure >= 1.65 and current>floor_scale+.009:
		view.scaling_3d_scale = maxf(floor_scale,current-.0625)
		_pressure=0.0
		_ignore=.80
	elif _headroom >= 7.0 and current<_ceiling-.015:
		view.scaling_3d_scale = minf(_ceiling,current+.035)
		_headroom=0.0
		_ignore=1.1

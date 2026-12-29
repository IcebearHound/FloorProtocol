extends RefCounted
## Sample the host's motion clock, not the spacing between packet arrivals.
## A chapter update and a fast pose can arrive in either order or together.
const BUFFER=.12 # Two 50 ms packets plus one tick of jitter.
const GAP=.4

class Sample:
	var time: float
	var frame: Transform3D
	var controls: Vector4
	var speed: float

	func _init(at: float,pose: Transform3D,axes: Vector4,pace: float):
		time=at; frame=pose; controls=axes; speed=pace

var samples: Array[Sample]=[]
var cursor=0.
var rate=1.
var frame: Transform3D
var controls=Vector4.ZERO
var speed=0.

func push(at: float,pose: Transform3D,axes: Vector4,pace=0.):
	if not samples.is_empty():
		var last=samples.back()
		if at<=last.time: return
		if at-last.time>GAP or pose.origin.distance_squared_to(last.frame.origin)>36.:
			samples.clear()
	if samples.is_empty():
		cursor=at-BUFFER; rate=1.
		frame=pose; controls=axes; speed=pace
	else:
		# Absorb ordinary delivery jitter. Correct long-term clock drift
		# gently rather than restarting a new chase on each packet.
		var drift=at-cursor-BUFFER
		rate=clampf(1.+signf(drift)*maxf(0.,absf(drift)-.025)*2.,.9,1.18)
		cursor=maxf(cursor,at-.25)
	samples.append(Sample.new(at,pose,axes,pace))
	if samples.size()>16: samples.pop_front()

func advance(dt: float):
	if samples.is_empty(): return
	# A late host holds the last confirmed pose, never coast past a wall.
	cursor=minf(samples.back().time,cursor+dt*rate)
	while samples.size()>1 and samples[1].time<=cursor: samples.pop_front()
	var a=samples[0]
	if samples.size()==1 or cursor<=a.time:
		frame=a.frame; controls=a.controls; speed=a.speed
		return
	var b=samples[1]
	var weight=(cursor-a.time)/(b.time-a.time)
	frame=a.frame.interpolate_with(b.frame,weight)
	controls=a.controls.lerp(b.controls,weight)
	speed=lerpf(a.speed,b.speed,weight)

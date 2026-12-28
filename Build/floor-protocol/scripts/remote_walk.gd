extends RefCounted
## A presentation clock for one remote rig. Sender ticks only space visible
## samples; never use them to authorize movement, interactions or flight.
const INTERVAL=.05
const BUFFER=.10
const GAP=.40
var through=-1 # Last world snapshot already superseded by a fast pose.
var tick=-1
var first_tick=0
var revision=-1
var samples: Array[Vector4]=[] # xyz and sender time (seconds)
var cursor=0.
var shown=Vector3.ZERO
var speed=0.
var silence=0.

func reset():
	through=-1
	tick=-1
	samples.clear()
	speed=0.

func push(frame: int,at: Vector3,generation: int):
	if frame<0 or frame>2147483647: return
	if generation!=revision:
		reset()
		revision=generation
	if frame<=tick: return
	if not samples.is_empty() and (frame-tick>GAP*Engine.physics_ticks_per_second or at.distance_squared_to(latest())>2.25):
		samples.clear()
	if samples.is_empty():
		first_tick=frame
		cursor=-BUFFER
		shown=at
		speed=0.
	tick=frame
	silence=0.
	var t=float(frame-first_tick)/Engine.physics_ticks_per_second
	samples.append(Vector4(at.x,at.y,at.z,t))
	if samples.size()>12: samples.pop_front()

func latest() -> Vector3:
	var s=samples[-1]
	return Vector3(s.x,s.y,s.z)

func advance(dt: float):
	if samples.is_empty(): return
	silence+=dt
	if silence>GAP:
		reset()
		return
	# Don't restart the blend on packet arrival. Steer the clock gently
	# back towards two packets of headroom, including after a burst loss.
	var end=samples[-1].w
	var drift=end-cursor-BUFFER
	var rate=clampf(1.+drift*2.,.90,1.30)
	cursor=minf(end,maxf(end-.24,cursor+dt*rate))
	while samples.size()>1 and samples[1].w<=cursor: samples.pop_front()
	var goal=latest()
	speed=0.
	if samples.size()>1:
		var a=samples[0]; var b=samples[1]
		var span=b.w-a.w
		var pose=a.lerp(b,clampf((cursor-a.w)/span,0.,1.))
		goal=Vector3(pose.x,pose.y,pose.z)
		speed=Vector2(b.x-a.x,b.z-a.z).length()/span
	# Never project a player through a closed door when packets dry up.
	# Limit catch-up after a render hitch without delaying actual warps.
	var catch_up=clampf(speed*1.35,4.,8.)
	var planar=Vector2(goal.x-shown.x,goal.z-shown.z)
	# A sustained low frame rate must not leave the rig metres behind.
	planar=planar.limit_length(maxf(minf(dt,.04)*catch_up,planar.length()-.40))
	shown+=Vector3(planar.x,clampf(goal.y-shown.y,-18.*dt,8.*dt),planar.y)

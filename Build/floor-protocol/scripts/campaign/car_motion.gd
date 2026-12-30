extends "res://scripts/campaign/ride_motion.gd"
## Arcade bicycle model: a driven rear axle, finite front grip, and a
## damped lateral velocity in the car's frame. All controls are unitless.
## A tap of S at speed is a stop, not an immediate reversal.
const Cars=preload("res://scripts/campaign/road_models.gd")
const GEARS=[.265,.435,.615,.802,1.025]
var drive: Vector4
var wheelbase: float
var mass=1.
var wet=0.
var gear=1
var rpm=950.
var shift=0.
var lockout=0.
var lateral=0.
var rack=0.
var skid=0.
var pedal=0.
var drift=0.
var pitch_rate=0.
var roll_rate=0.
var forced=false
var grade=0.

func tune(model: String):
	var spec=Cars.MODELS[model]
	motor=true
	drive=spec.drive
	wheelbase=spec.axles.w-spec.axles.z

func stop():
	super.stop()
	gear=1; shift=0.; lockout=0.; rpm=950.; pedal=0.
	lateral=0.; rack=0.; skid=0.; drift=0.; pitch_rate=0.; roll_rate=0.

func grip_limit() -> float:
	return drive.z*(1.-.17*wet)/mass

func curvature() -> float:
	# The rear can slide further than the steering stops on a tight turn.
	# Derive the same physical steering angle on both ends of the wire.
	var arc=minf(tan(.636)/wheelbase,grip_limit()/maxf(1.,speed*speed))*lerpf(1.,1.65,drift)
	rack=-atan(minf(tan(.636),arc*wheelbase))*steer
	return arc

func gearbox(dt: float):
	var ratio=absf(speed)/drive.x
	var top=GEARS[gear-1]
	shift=maxf(0.,shift-dt)
	if speed<0.: gear=1
	elif shift==0.:
		if gear<GEARS.size() and ratio>top:
			gear+=1; shift=.135
		elif gear>1 and ratio<GEARS[gear-2]*.755:
			gear-=1; shift=.095
	var pulling=maxf(pedal,0.)
	var idling=950.+(1100.+drift*1750.)*pulling
	var target=maxf(idling,ratio/GEARS[gear-1]*7350.+pulling*440.)
	rpm=lerpf(rpm,minf(7900.,target),1.-exp(-(21. if shift>.03 else 13.)*dt))

func advance(dt: float,command: Vector2,sport: bool,handbrake: bool) -> Vector3:
	var old=speed
	var v=absf(old)
	var throttle=0. if forced else command.y
	var opposite=throttle*old<0.
	if throttle>=0.: lockout=0.
	elif old>.12: lockout=.34
	else: lockout=maxf(0.,lockout-dt)
	brake=forced or opposite or handbrake or lockout>0.
	# An unattended straight stop (phone, focus loss or parking)
	# must not start a drift on its own. Require steering input.
	var slide=handbrake and absf(command.x)>.065 and not forced and old>4. and not opposite
	var light=clampf(absf(throttle),0.,1.)
	var limit=drive.x if sport else drive.x*.632
	var top=4.9 if throttle<0. else limit
	var drag=1.52+.0049*v*v
	var demand=top*throttle
	var force=drive.y*lerpf(1.,.35,smoothstep(.27,1.1,v/drive.x))
	# Sport is felt in a single city block, not just at the speed limiter.
	# Ease away in Drive, keep precision on a shallow analogue squeeze.
	if not sport: force*=.82
	force*=1.-wet*.084*(1.-smoothstep(2.,12.,v))
	if shift>.042: force*=.34
	if throttle<0.: force=4.18
	if brake:
		var rate=6.4 if slide else 15.6 if forced else lerpf(9.2,15.35,light)
		if handbrake and not slide: rate=maxf(rate,13.7)
		if not forced: rate*=1.-wet*.13
		speed=move_toward(old,0.,dt*rate/mass)
		pedal=0.
	elif light<.018 or v>absf(demand)+.02:
		speed=move_toward(old,0. if light<.018 else demand,dt*maxf(.63,drag/mass+signf(old)*grade))
		pedal=0.
	else:
		pedal=lerpf(pedal,light,1.-exp(-dt*17.))
		var power=force*lerpf(.16,1.,pedal)/mass-signf(demand)*grade
		speed=move_toward(old,demand,maxf(.62,power)*dt)
	acceleration=(speed-old)/dt
	v=absf(speed)
	gearbox(dt)
	var pace=smoothstep(3.,23.,v)
	var request=0. if forced else command.x
	var response=lerpf(6.8,3.42,pace)
	if request*steer<0.: response*=1.85
	elif absf(request)<absf(steer): response*=1.48
	steer=move_toward(steer,request,response*dt)
	drift=lerpf(drift,1. if slide else 0.,1.-exp(-dt*(6.7 if slide else 4.5)))
	# Front lock is geometry limited at walking pace, traction limited at
	# speed. No pivot at rest. Reversing flips yaw, not steering animation.
	var grip=grip_limit()
	var arc=curvature()
	var target=-steer*minf(1.77,v*arc)*signf(speed)
	var catching=turn.rate*target<0.
	var tau=lerpf(.054,.155,pace)*mass*(.51 if catching else 1.)
	if v<.48: tau=.027
	var spin=turn.advance(target,dt,tau) if v>.02 else 0.
	if v<=.02: turn.rate=0.
	var mid=yaw+spin*.5
	yaw=wrapf(yaw+spin,-PI,PI)
	var load=clampf(-turn.rate*speed/grip,-1.4,1.4)
	var trail=lerpf(14.2,2.46,drift)
	var following=turn.rate*speed/trail
	if lateral*following<0.: trail*=1.54
	lateral=lerpf(lateral,following,1.-exp(-trail*dt))
	lateral=clampf(lateral,-v*.59,v*.59)
	tilt=lateral/maxf(2.,v)
	skid=clampf((absf(tilt)-.085)*2.16+drift*.46+.28*float(brake and v>8.),0.,1.)
	# Slightly underdamped springs; tyres continue to meet the road.
	var lean=load*.051*mass
	var nose=clampf(acceleration*.0047,-.065,.046)
	roll_rate+=((lean-bank)*171.-roll_rate*19.5)*dt
	pitch_rate+=((nose-pitch)*195.-pitch_rate*21.)*dt
	pitch+=pitch_rate*dt
	bank+=roll_rate*dt
	var run=(old+speed)*.5*dt
	roll=fposmod(roll+run,TAU*10.56)
	# The chassis moves about the rear contact patch. A small feed-forward
	# component gives the driver a direct turn-in at parking speeds.
	var side=lateral*dt-spin*wheelbase*.46
	return Vector3(side,0.,-run).rotated(Vector3.UP,mid)

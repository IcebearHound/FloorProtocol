extends RefCounted
## Signed metres/second, radians. The same input drives steering and
## weight transfer: countersteering unloads the outside tyre, no QTE.
const CRUISE=[5.8,9.4]
const SPRINT=[8.8,15.2]
const LIMIT=[.32,.43]
const WARNING=.60
var motor=false
var speed=0.
var acceleration=0.
var yaw=0.
var turn=preload("res://scripts/campaign/turn_inertia.gd").new()
var tilt=0.
var steer=0.
var bank=0.
var pitch=0.
var cut=0.
var brake=false
var roll=0.

func stop():
	turn.rate=0.
	speed=0.; acceleration=0.; steer=0.; bank=0.; pitch=0.; tilt=0.; cut=0.; brake=true

func traction(dt: float,demand: float,throttle: float,mass: float):
	var gap=demand-speed
	if gap==0.:
		acceleration=0.
		return
	var v=absf(speed)
	var rate: float
	var response=.095 if motor else .045
	if brake:
		# Brake immediately, then unload the fork just before rest.
		rate=(13.8 if motor else 12.4)*lerpf(.56,1.,smoothstep(0.,1.5,v))
		response=0.
	elif demand==0.:
		# Rolling drag plus air resistance. The board regenerates harder;
		# a two-up bike rolls farther without increasing its top speed.
		rate=3.45+.0185*v*v if motor else 5.4+.031*v*v
		rate*=lerpf(.52,1.,smoothstep(0.,1.55,v))
	elif absf(demand)<v:
		# Easing off the stick or releasing boost isn't a brake tap.
		rate=5.1 if motor else 6.25
	elif demand<0.:
		# Walking backwards out of a tight spot needs prompt take-up.
		rate=8.5 if motor else 9.
		response=0.
	else:
		var top=SPRINT[int(motor)]
		rate=(9.15 if motor else 9.8)*lerpf(.52,1.,throttle)
		rate*=lerpf(1.,.62,smoothstep(top*.46,top,v))
	if demand!=0.:
		rate*=lerpf(.28,1.,smoothstep(0.,rate*.15,absf(gap)))
	rate/=mass
	# Integrate the rise in wheel force over this tick. Keep the force
	# already pulling in the requested direction, never push after release.
	var direction=signf(gap)
	var change=rate*dt
	if response>0.:
		var initial=clampf(acceleration*direction,.32*rate,rate)
		var final=lerpf(initial,rate,1.-exp(-dt/response))
		change-=(final-initial)*response
		acceleration=direction*final
	else: acceleration=direction*rate
	speed=move_toward(speed,demand,change)
	if speed==demand: acceleration=0.

func integrate(dt: float,stick: Vector2,boost: bool,holding: bool,loaded: bool) -> float:
	var kind=int(motor)
	var mass=1.18 if loaded and motor else 1.
	var throttle=stick.y
	var reversing=throttle*speed<0.
	var previous=speed
	cut=maxf(cut-dt,0.)
	brake=holding or reversing or cut>0.
	var limit=(SPRINT[kind] if boost else CRUISE[kind])-(.8 if loaded else 0.)
	var demand=throttle*(limit if throttle>=0. else (2.4 if motor else 2.9))
	if brake: demand=0.
	traction(dt,demand,throttle,mass)
	var v=absf(speed)
	var fast=smoothstep(CRUISE[kind]*.68,SPRINT[kind],v)
	# The bars follow the stick before the chassis leans into the turn.
	# Keep parking manoeuvres direct; a passenger adds yaw inertia at speed.
	var pace=smoothstep(2.4,SPRINT[kind]*.94,v)
	var response=lerpf(10.6,4.9,pace) if motor else lerpf(13.2,7.3,pace)
	if steer*stick.x<0.: response*=2.25
	elif absf(stick.x)<absf(steer): response*=1.65
	steer=move_toward(steer,stick.x,response*dt/mass)
	var slow=1.-smoothstep(1.2,CRUISE[kind]*.74,v)
	var arc=lerpf(1.63+.18*slow,.82,fast)/mass if motor else lerpf(2.45+.32*slow,1.45,fast)
	# Feet down: walk the bike around with the bars before applying power.
	# Braking to a stop still holds the chassis, including a passenger stop.
	if motor: arc*=lerpf(0. if brake else .63,1.,smoothstep(0.,1.7,v))
	var backwards=previous<0. or (previous==0. and throttle<0.)
	var target=steer*arc*(1. if backwards else -1.)
	var lag=(.105 if motor else .074)*pace*mass
	if brake: lag*=.22
	yaw=wrapf(yaw+turn.advance(target,dt,lag),-PI,PI)
	var load=steer*fast*(1.44 if motor else 1.58)*mass
	var relief=2.9 if brake else 1.05
	if steer*tilt<-.03: relief+=1.3
	if fast<.45 or absf(steer)<.14: relief+=2.6
	var decay=exp(-relief*dt)
	tilt=tilt*decay+load*(1.-decay)/relief
	if absf(tilt)>=1. and cut<=0.:
		# The limiter only cuts assist. The rider stays aboard and can
		# steer to safety, including with a passenger on a narrow road.
		tilt=signf(tilt); cut=.64 if motor else .52; brake=true
	bank=lerpf(bank,LIMIT[kind]*(steer*minf(v/4.,1.)*.49+tilt*.51),1.-exp(-6.*dt))
	pitch=lerpf(pitch,clampf((speed-previous)/dt*.009,-.11,.09),1.-exp(-5.*dt))
	var distance=(previous+speed)*.5*dt
	roll=fposmod(roll+distance,TAU*10.56)
	return distance

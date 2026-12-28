extends RefCounted
## Signed metres/second, radians. The same input drives steering and
## weight transfer: countersteering unloads the outside tyre, no QTE.
const CRUISE=[5.8,9.4]
const SPRINT=[8.8,15.2]
const LIMIT=[.32,.43]
const WARNING=.60
var motor=false
var speed=0.
var yaw=0.
var tilt=0.
var steer=0.
var bank=0.
var pitch=0.
var cut=0.
var brake=false
var roll=0.

func stop():
	speed=0.; steer=0.; bank=0.; pitch=0.; tilt=0.; cut=0.; brake=true

func integrate(dt: float,stick: Vector2,boost: bool,holding: bool,loaded: bool) -> float:
	var kind=int(motor)
	var mass=1.18 if loaded and motor else 1.
	var throttle=stick.y
	var reversing=throttle*speed<0. and absf(speed)>.15
	var previous=speed
	cut=maxf(cut-dt,0.)
	brake=holding or reversing or cut>0.
	var limit=(SPRINT[kind] if boost else CRUISE[kind])-(.8 if loaded else 0.)
	var demand=throttle*(limit if throttle>=0. else (2.4 if motor else 2.9))
	if brake: demand=0.
	var rate=(7.8 if motor else 8.6)/mass
	if brake: rate=(13.8 if motor else 12.4)/mass
	elif absf(demand)<absf(speed): rate=(4.9 if motor else 6.2)/mass
	speed=move_toward(speed,demand,rate*dt)
	var v=absf(speed)
	var fast=smoothstep(CRUISE[kind]*.68,SPRINT[kind],v)
	# Quick take-up in a courtyard, progressive turn-in at speed. Unwind
	# faster on release or countersteer so a short tap doesn't keep turning.
	var response=lerpf(6.6,4.2,fast) if motor else lerpf(8.4,6.8,fast)
	if steer*stick.x<=0. or absf(stick.x)<absf(steer): response*=1.65
	steer=move_toward(steer,stick.x,response*dt/mass)
	var arc=lerpf(1.63,.86,fast)/mass if motor else lerpf(2.45,1.55,fast)
	# Feet down: walk the bike around with the bars before applying power.
	# Braking to a stop still holds the chassis, including a passenger stop.
	if motor: arc*=lerpf(0. if brake else .57,1.,smoothstep(0.,1.7,v))
	var backwards=speed<0. or (speed==0. and throttle<0.)
	yaw=wrapf(yaw-steer*arc*dt*(-1. if backwards else 1.),-PI,PI)
	var load=steer*fast*(1.44 if motor else 1.58)*mass
	var relief=2.9 if holding or cut>0. else 1.05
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

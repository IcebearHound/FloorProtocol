extends Node3D
## Only for the people still on the street. What initially looks like a
## second coat takes a step behind the stationary player and recoils in light.
const Guest=preload("res://scripts/campaign/airless.gd")
const Path=preload("res://scripts/campaign/lost_stride.gd")
var echo: Guest
var last=0
var sample_time=-1.
var remaining=0.
var at=0.
var light=0.
var clock=0.

func fit():
	name="OnePaceBehind"
	echo=Guest.new()
	add_child(echo)
	echo.build(2)
	echo.scale=Vector3(.83,1.06,.76)
	echo.rotation.y=PI

func play(c,row: Dictionary,delta: float):
	var dt=clampf(delta,0.,.1)
	var t=row.t+maxf(0.,row.out)
	var fresh=not visible or sample_time<0. or t-sample_time>Path.STALE
	if c.game.authority or fresh:
		at=row.at
		light=row.light
		clock=t
		remaining=0.
	else:
		# Interpolate the signed distance, not a wrapped animation phase.
		# A delayed witness never invents an extra footfall or keeps walking.
		if t>sample_time: remaining=minf(t-sample_time,Path.MAX_LEAD)
		var part=minf(dt/remaining,1.) if remaining>0. else 1.
		at=lerpf(at,row.at,part)
		light=lerpf(light,row.light,part)
		remaining=maxf(0.,remaining-dt)
		clock=clampf(clock+dt,t,t+Path.MAX_LEAD)
	sample_time=t
	visible=true
	var departure=clock-row.t if row.out>=0. else 0.
	var amount=(1.-smoothstep(.04,.98,departure))*(1.-light*.74)
	var walk=Path.foot_phase(row.kind,at)
	echo.position=Vector3(.18+.156*sin(walk*PI),.02-.39*light,.28+.21*amount)
	echo.rotation.z=-.12-.28*amount
	echo.pose(clock,.67*amount,.33+.61*light,walk)
	var beat=floori(walk)
	if not fresh and row.out<0. and beat!=last:
		c.game.sound.spatial(["step_heavy","step_wet","step_metal"][row.kind],global_position+global_basis.z*.38,-19.)
	last=beat

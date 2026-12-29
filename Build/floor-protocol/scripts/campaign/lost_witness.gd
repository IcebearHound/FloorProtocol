extends Node3D
## Only for the people still on the street. What initially looks like a
## second coat takes a step behind the stationary player and recoils in light.
const Guest=preload("res://scripts/campaign/airless.gd")
const Path=preload("res://scripts/campaign/lost_stride.gd")
var echo: Guest
var last=0

func fit():
	name="OnePaceBehind"
	echo=Guest.new()
	add_child(echo)
	echo.build(2)
	echo.scale=Vector3(.83,1.06,.76)
	echo.rotation.y=PI

func play(c,row: Dictionary,p):
	var observer=c.game.local_player
	visible=is_instance_valid(observer) and observer.global_position.distance_squared_to(p.global_position)<225. and row.t>.25 and row.out<.92
	if not visible: return
	var amount=(1.-smoothstep(.04,.98,row.out))*(1.-row.light*.74)
	var walk=[Path.treads(row.at),row.at/.676,row.at/Path.RUNG][row.kind]
	echo.position=Vector3(.18+.156*sin(walk*PI),.02-.39*row.light,.28+.21*amount)
	echo.rotation.z=-.12-.28*amount
	echo.pose(row.t,.67*amount,.33+.61*row.light,walk)
	var beat=floori(walk)
	if beat!=last:
		last=beat
		c.game.sound.spatial(["step_heavy","step_wet","step_metal"][row.kind],global_position+global_basis.z*.38,-19.)

extends Node3D
## The gate insert shows neighbours converging from other streets. They
## exist only for the shot, never in saves, pathfinding or the latch sensor.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Street=preload("res://scripts/campaign/east_retreat.gd")
const Edit=preload("res://scripts/campaign/east_signal.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
# Cast, take, height, foot phase; time at threshold, m/s, lane, approach.
const GROUPS=[
	["09",Street.HURRY,1.02,.27,9.46,3.87,-1.24,-1.1],
	["Female_02",Street.PACE,.92,.88,9.59,2.25,.83,.94],
	["39_Female",Street.DRIVE,.98,.38,10.18,3.48,-.28,-2.68],
	["Male_41",Street.PACE,1.,.05,10.27,2.25,1.55,.64],
	["01",Street.HURRY,.96,.76,10.44,3.71,-1.53,-3.4],
	["Female_09",Street.DRIVE,.91,.43,11.08,3.28,.26,-1.87],
	["Male_35",Street.VEER,1.03,.52,11.26,2.44,-.74,-.54],
	["06",Street.HURRY,.98,.16,11.97,4.05,1.23,1.56],
	["44_Female",Street.DRIVE,.96,.94,12.06,3.29,-1.46,-2.53],
	["Male_36",Street.DRIVE,1.04,.25,12.18,3.63,.07,-1.27],
	["Female_06",Street.PACE,.95,.70,13.03,2.16,1.48,.25],
	["31",Street.VEER,1.,.37,13.2,2.27,-.93,-1.7],
	["33_Female",Street.HURRY,.93,.61,13.69,3.68,.42,-.6],
	["Male_38",Street.DRIVE,1.01,.13,14.23,3.38,-1.63,-3.42],
]
var people=[]
var offset=Vector3.ZERO
var aperture=1.

func install(c):
	name="OtherStreets"
	offset=Space.offset(c,"east_gate")
	aperture=.77 if Space.active(c) else 1.
	hide()

func build_one():
	var row=GROUPS[people.size()]
	var actor=Avatar.new()
	add_child(actor)
	actor.build(false,3,Street.CAST+row[0],true)
	actor.remove_from_group("dialogue_actors")
	Street.dress(actor,{"take":row[1],"height":row[2],"phase":row[3]})
	# Sample a single playback head, including on a mid-shot join. There
	# is no local AI or independent frame timer to drift from the cut.
	actor.set_process(false)
	actor.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actor.animation.play("motion/run")
	people.append([actor,actor.rotation.y])

func mark(row: Array,metres: float) -> Vector3:
	var lane=float(row[6])*aperture
	var approach=row[7]*smoothstep(.36,10.8,-metres)
	var fan=lane*1.05*smoothstep(.8,8.55,metres)
	var x=35.2-metres
	return offset+Vector3(x,.026+.104*(1.-smoothstep(37.88,39.,x)),lane+approach+fan)

func sample(t: float):
	visible=t>=Edit.GATE and t<Edit.SKY
	if t>=Edit.SKY: return
	var needed=clampi(floori((t-5.51)*3.52),0,GROUPS.size())
	# A normal entrance prepares one skin at a time, off camera.
	while people.size()<needed: build_one()
	if not visible: return
	for i in people.size():
		var row=GROUPS[i]
		var actor=people[i][0]
		var metres=(t-row[4])*row[5]
		actor.position=mark(row,metres)
		var facing=mark(row,metres+.06)-actor.position
		actor.rotation.y=atan2(facing.x,facing.z)+people[i][1]
		var phase=fposmod(row[3]+metres/actor.run_metres,1.)
		actor.animation.seek(phase*row[1].period,true)
		if row[1]==Street.VEER:
			actor.skeleton.get_node("ShoulderCheck").sample(t-row[4]+.55)

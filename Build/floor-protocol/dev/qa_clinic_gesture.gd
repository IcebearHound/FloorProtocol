extends "res://dev/qa_clinic_hands.gd"
## Hand/skin probes at the actual origin, with a second visitor (no camera).
class Visitor extends Node3D:
	var crouching=false
	var downed=false
	var captured=false
	var hidden=false

var contact_gap=INF
var alignment=0.
var raised=0.

func probe():
	var h=w.clinic.demo.hands
	var r=h.reception
	if not r.active: return
	var wrist=h.world_pose(h.chains.left.hand)
	var fingers=(wrist.basis*h.palms.left.frame.y).normalized()
	alignment=fingers.dot(wrist.origin.direction_to(r.handset))
	contact_gap=wrist.origin.y+h.palm_bounds("left",Basis.IDENTITY).position.y-h.table
	raised=(h.world_pose(h.chains.right.hand).basis*h.palms.right.frame.y).normalized().y

func advance(count: int):
	for tick in count:
		w.clinic.nurse.clock+=.05
		w.clinic.demo.visuals()

func frame(tag: String,at: Vector3,target: Vector3,lens: float=49.):
	if DisplayServer.get_name()!="headless":
		await super.frame(tag,at,target,lens)
		return
	for i in 4:
		w.clinic.nurse.animation.advance(.016)
		await process_frame

func run():
	stage()
	var ward=w.clinic
	var h=ward.demo.hands
	h.modification_processed.connect(probe)
	var r=h.reception
	var f=c.public.five_day
	var s=f.world.clinic
	# The full map is not loaded here. Recreate the phone's original
	# anchor (including the supporting table), then fit its real switch.
	var base=MeshInstance3D.new()
	base.mesh=BoxMesh.new()
	w.root.add_child(base)
	base.name="Table"
	base.position=desk+Vector3(-.69,-.511,-.653)
	base.hide()
	var original=MeshInstance3D.new()
	original.mesh=BoxMesh.new()
	w.root.add_child(original)
	original.position=base.position
	ward.phone=preload("res://scripts/campaign/observation_switch.gd").new()
	ward.props.add_child(ward.phone)
	ward.phone.build(original)
	ward.phone.set_state("calling",0,0)
	for id in [9,3]:
		var visitor=Visitor.new()
		w.root.add_child(visitor)
		visitor.position=desk+Vector3(.91,-1.059,-.64)
		c.game.players[id]=visitor
	var other=c.game.players[3]
	eye.position=desk+Vector3(1.12,.558,-.69)
	eye.look_at(w.root.to_global(desk+Vector3(0,.36,0)))
	for frame_index in 4: await process_frame
	check(not r.active and not h.studying,"no early response to an undelivered trolley")
	s.delivered=true
	f.done.lane=true
	advance(20)
	check(r.cue=="receipt" and r.indicate==0. and r.look.distance_to(ward.fittings.clinic_card.global_position)<.08,"acknowledge the visitor, then look at the physical H03-17 sign")
	f.done.label=true
	advance(16)
	check(r.guest==0 and r.cue=="receive","visitors cannot skip the wheelchair")
	s.chair_leg=1
	advance(17)
	var doorway=ward.chair.position+Vector3(1.79,1.47,-.31)
	var nurse=ward.nurse.position+Vector3.UP*1.34
	await frame("clear",doorway,nurse)
	print("CLEAR ",r.wrist_error)
	check(r.cue=="clear" and r.door==1. and r.wrist_error<.009,"guide the moving chair without stretching")
	f.done.wheelchair=true
	advance(9)
	await frame("stop",doorway,nurse)
	print("HALT ",r.wrist_error," finger.up=",raised)
	check(r.cue=="steady" and r.stop==1. and r.wrist_error<.009 and raised>.97,"upright palm after parking")
	f.done.door=true
	advance(13)
	var at=desk+Vector3(1.12,.558,-.69)
	var where=desk+Vector3(-.067,.286,.06)
	await frame("brace",at,where)
	print("CONTACT ",r.wrist_error," skin/table=",contact_gap," t=",r.elapsed)
	check(r.guest==3 and r.support==1.,"ties between two actual visitors break by lower peer ID")
	other.position.x+=1.27
	advance(1)
	check(r.guest==9,"nearest visitor takes precedence over peer ID")
	advance(9)
	await frame("hand",desk+Vector3(.57,.25,-.257),desk+Vector3(.155,.036,.085),37.)
	print("BRACE ",r.wrist_error," skin/table=",contact_gap," t=",r.elapsed)
	check(absf(contact_gap)<.006 and r.wrist_error<.009,"lead-in settles the left palm on the desk")
	advance(18)
	await frame("switch",at,where,56.)
	print("POINT ",r.wrist_error," aim=",alignment," t=",r.elapsed)
	check(r.indicate>.98 and alignment>.99 and r.wrist_error<.009,"open hand points to the switch, never to an answer key")
	advance(41)
	await frame("return",at,where)
	print("AFTER ",r.wrist_error," skin/table=",contact_gap)
	check(r.indicate==0. and absf(contact_gap)<.006,"do not point indefinitely")
	other.hidden=true
	c.game.players[9].downed=true
	advance(14)
	check(not r.guest and r.support==0. and r.stop==0.,"release and return to patient if both leave or need help")
	ward.fittings.active_echo=true
	advance(10)
	check(r.look.distance_to(c.targets.five_medical_isolation.global_position)<.05,"the knock draws her eyes to the far side of the door")
	ward.fittings.active_echo=false
	other.hidden=false
	other.crouching=true
	other.position.x-=1.27
	f.done.extension=true
	advance(50)
	await frame("lower",at-Vector3.UP*.39,where)
	check(r.guest==3 and r.indicate==0. and r.look.y<1.26,"acknowledge the crouched partner, do not replay the phone")
	for t in [.42,.48,.54]:
		hold("surface",t)
		await frame("handoff"+str(t),at,where)
		print("TRANSFER ",r.active," wipe=",h.wiping," IK=",h.wipe_error," gap=",wipe," frame=",h.palms.left.frame)
		check(not r.active and h.wiping and h.wipe_error<.009 and absf(wipe)<.008,"teaching hold takes back both hands and the original cloth")
	ward.restore()
	w.root.free()
	print("WARD_RECEPTION checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

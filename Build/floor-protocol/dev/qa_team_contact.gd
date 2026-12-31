extends "res://dev/qa_stair_constraints.gd"
## Two owners on the stair fixture. Exchange accepted positions at 20 Hz;
## neither controller may write the other capsule while resolving a stride.
class Room extends Node3D:
	var campaign
	var authority=true
	var practice=true
	var players={}
	var state={"elapsed":0.}
	func clear_line(a: Vector3,b: Vector3,mask: int) -> bool:
		if a.distance_squared_to(b)<.015*.015: return true
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,mask)).is_empty()

const DT=1./60.
var room: Room
var mate

class QuietShift:
	func enabled(): return false

func pair():
	await setup()
	room=Room.new(); fixtures.add_child(room)
	mate=load("res://scripts/player.gd").new()
	fixtures.add_child(mate)
	mate.set_process(false); mate.set_physics_process(false); mate.set_process_unhandled_input(false)
	mate.add_child(p.get_child(0).duplicate())
	mate.collision_layer=2; mate.collision_mask=9; mate.floor_snap_length=.3
	mate.peer_id=2; mate.position=p.position; mate.step_supported=true
	room.players={1:p,2:mate}
	for body in room.players.values():
		body.game=room; body.local=true; body.target_pos=body.position
	await physics_frame

func stride(body,wish: Vector2):
	var current=Vector2(body.velocity.x,body.velocity.z)
	var motion=body.team_contact.resolve(body,body.steer(current,wish,DT),wish,DT)
	body.velocity.x=motion.x; body.velocity.z=motion.y
	body.step_vertical(DT,true,false)
	body.move_with_steps(DT)

func shared_landing():
	await pair()
	var space=preload("res://scripts/campaign/residential_space.gd").new()
	var recovery=preload("res://scripts/campaign/walking_recovery.gd")
	var c={"game":room,"map_kind":"home","ORIGIN":Vector3.ZERO,"map":fixtures,"residential_space":space}
	var at=p.global_position
	var beside=recovery.beside_party(c,p,at)
	check(beside.distance_to(at)>.54 and absf(beside.y-at.y)<.06 and space.valid_motion(c,at,beside) and mate.position==at,"shared lift return lands beside the first rider on the same floor")
	for i in 4:
		var horizontal=i%2==0
		var axis=Vector3.RIGHT if horizontal else Vector3.BACK
		box("Partition"+str(i),Vector3(.04,2,1) if horizontal else Vector3(1,2,.04),at+Vector3.UP+axis*(.42 if i<2 else -.42))
	await physics_frame
	check(recovery.beside_party(c,p,at)==at,"never cross the wall of a tiny landing just to separate the team")

	box("Cabinet",Vector3(.2,.72,.2),at+Vector3.UP*.36)
	var fallback=at+Vector3.BACK*3.
	await physics_frame
	check(not space.clear_position(c,at) and space.restore_position(c,at,fallback)==fallback,"a save embedded in furniture cannot escape a sealed landing through its walls")
	fixtures.get_node("Partition2").free()
	var leaf=fixtures.get_node("Partition0")
	leaf.collision_layer=8
	leaf.position.x=at.x+.18
	await physics_frame
	var restored=space.restore_position(c,at,fallback)
	check(space.clear_position(c,at+Vector3.RIGHT*.5) and restored.x<at.x-.4 and restored.distance_to(at)<1.51 and space.clear_position(c,restored),"escape the cabinet to the open side, not through a closed leaf already touching the starting capsule")

	await pair()
	var pivot=Node3D.new()
	fixtures.add_child(pivot)
	pivot.position=Vector3(0,0,2)
	box("Leaf",Vector3(2,2,.04),Vector3(0,1,2))
	fixtures.get_node("Leaf").reparent(pivot)
	box("RightJamb",Vector3(.04,2,1),Vector3(.4,1,2.35))
	p.position.z=2.01
	mate.position.z=2.34
	var partner=mate.position
	pivot.rotation.y=.03
	await physics_frame
	preload("res://scripts/campaign/door_separation.gd").advance({"game":room},pivot,0.,.2)
	check(p.position.z>2.30 and p.position.x<-.53 and mate.position==partner and p.get_collision_exceptions().is_empty(),"a closing door chooses the free shoulder, not the teammate, jamb or opposite room")

func airborne_rescue():
	await pair()
	var recovery=preload("res://scripts/campaign/walking_recovery.gd")
	var c={"game":room,"map_kind":"home","ORIGIN":Vector3.ZERO,"map":fixtures,
		"residential_space":preload("res://scripts/campaign/residential_space.gd").new(),
		"active":true,"paused":false,"failure":false,"five_day":QuietShift.new(),
		"life_view":{"sleeping":false},"rides":{"riders":{}},"fence_vault":{"sessions":{}}}
	box("Tread",Vector3(1.5,.3,1.5),Vector3(0,.15,2))
	box("Table",Vector3(1.5,.06,1.5),Vector3(2,.69,2))
	mate.position=Vector3(-1.5,.01,2)
	var jump=Vector3(0,1.37,2)
	p.position=jump; p.grounded=false; p.jump_buffer=.06
	p.motion_guard.air_since=.1; p.campaign_pose_history.append(jump)
	await physics_frame
	recovery.settle_patient(c,p,true)
	var feet=p.position
	check(feet.x==jump.x and feet.z==jump.z and absf(feet.y-.3)<.04 and p.grounded,"a jump interrupted by a hit ends on the actual stair tread")
	check(p.jump_buffer==0 and p.campaign_pose_history.is_empty() and p.motion_guard.air_since<0,"downing clears the buffered jump and old flight")
	recovery.settle_patient(c,p,false)
	check(p.motion_guard.accept(p,feet,feet+Vector3.RIGHT*.04,DT,5.6,6.) and p.motion_guard.accept(p,feet+Vector3.RIGHT*.04,feet+Vector3(.04,.2,0),.05,5.6,6.05),"first stride and new jump remain host-valid after a long rescue")
	p.position=Vector3(2,1.6,2)
	var table=recovery.patient_landing(c,p)
	check(table.is_finite() and absf(table.y-.72)<.04,"do not fall through a tabletop to the floor")
	p.position=Vector3(4,1.8,2)
	check(not recovery.patient_landing(c,p).is_finite(),"do not relocate to a distant lower storey")
	mate.position=feet; p.position=jump; p.grounded=false
	await physics_frame
	recovery.settle_patient(c,p,true); recovery.settle_patient(c,p,false)
	var now=Time.get_ticks_msec()/1000.
	check(p.position==jump and mate.position==feet and not p.grounded,"never force the patient onto the rescuer")
	check(not p.motion_guard.accept(p,jump,jump+Vector3.UP*.12,.05,5.6,now) and p.motion_guard.accept(p,jump,jump-Vector3.UP*.12,.05,5.6,now),"an occupied landing resumes descent without granting a second jump")

func run():
	await shared_landing()
	await airborne_rescue()
	await pair()
	var idle=Vector2.ZERO
	var approach=Vector2.UP*2.85
	mate.target_pos=p.position+Vector3.FORWARD*.49
	var front=p.team_contact.resolve(p,approach,approach,DT)
	var glance=p.team_contact.resolve(p,Vector2(1.,-2.),Vector2(1.,-2.),DT)
	check(front.y>-.5 and front.x>0. and is_equal_approx(glance.x,1.),"brake into a shoulder, slide along it")
	check(p.team_contact.resolve(p,-approach,-approach,DT)==-approach,"unrestricted retreat")
	check(mate.position==p.position and mate.target_pos!=p.position,"contact reads the accepted pose without moving its owner")
	for flag in ["hidden","traversing","downed","captured","dev_noclip","lift_riding"]:
		mate.set(flag,true)
		check(p.team_contact.resolve(p,approach,approach,DT)==approach,"ignore "+flag)
		mate.set(flag,false)
	mate.collision_mask=1<<20
	check(p.team_contact.resolve(p,approach,approach,DT)==approach,"independent passage")
	mate.collision_mask=9; mate.target_pos=p.position+Vector3.UP*3.2
	check(p.team_contact.resolve(p,idle,idle,DT)==idle,"no push between floors")
	p.lift_riding=true; mate.lift_riding=true
	check(p.team_contact.resolve(p,idle,idle,DT).x>0.,"same cabin uses passenger positions")
	p.lift_riding=false; mate.lift_riding=false
	var third=load("res://scripts/player.gd").new()
	third.game=room; third.peer_id=3; third.collision_layer=2; third.collision_mask=9
	room.players[3]=third
	mate.target_pos=p.position+Vector3.RIGHT*.45
	third.target_pos=p.position+Vector3.LEFT*.45
	check(p.team_contact.resolve(p,idle,idle,DT).is_zero_approx(),"equal crowd pressure cancels")
	third.target_pos=mate.target_pos
	var push=p.team_contact.resolve(p,idle,idle,DT)
	check(push.x<-.5 and push.length()<=.78,"a group cannot stack impulses")
	mate.downed=true; mate.target_pos=p.position+Vector3.RIGHT*2.29
	p.revive_target=2
	check(p.team_contact.resolve(p,idle,idle,DT)==idle,"a bystander cannot push the rescuer beyond the 2.3 m hold range")
	var reach_step=Vector2.RIGHT*2.
	check(p.team_contact.resolve(p,reach_step,reach_step,DT).x<1.,"a moving rescuer still meets the bystander's shoulder")
	p.revive_target=0; mate.downed=false
	check(p.team_contact.resolve(p,idle,idle,DT).x<-.5,"normal contact resumes when the hold ends")
	room.players.erase(3); third.free()

	var peak=0.; var gap=0.; var stable=true
	for tick in 80:
		if tick%3==0 and tick!=12:
			p.target_pos=p.position; mate.target_pos=mate.position
		stride(p,idle); stride(mate,idle)
		var next=p.position.distance_to(mate.position)
		peak=maxf(peak,(next-gap)/DT)
		stable=stable and next>=gap-.0005 and (tick<60 or absf(next-gap)<.0005)
		gap=next
		await physics_frame
	check(stable and gap>.5 and gap<.57 and peak<1.61,"coincident spawn settles without oscillation or an impulse spike")

	await pair()
	mate.position.z-=1.8
	var nearest=INF
	for tick in 110:
		if tick%3==0:
			p.target_pos=p.position; mate.target_pos=mate.position
		stride(p,approach); stride(mate,-approach)
		nearest=minf(nearest,p.position.distance_to(mate.position))
		await physics_frame
	check(nearest>.30 and p.position.z<mate.position.z-.8,"head-on walkers pass on opposite shoulders")

	await pair()
	for side in [-1,1]: box("Jamb"+str(side),Vector3(.4,2.,6.),Vector3(side*.52,1.,0.))
	mate.position.z=0.; mate.target_pos=mate.position; mate.local=false
	await physics_frame
	var legal=true; var slowed=false
	for tick in 140:
		var before=p.position
		stride(p,approach)
		var step=p.position-before
		if p.position.z>.4 and p.position.z<.55 and absf(step.z)<.01: slowed=true
		if absf(p.position.x)>.055 or not p.motion_guard.accept(p,before,p.position,DT,5.6,tick*DT): legal=false
		await physics_frame
	check(slowed and legal and p.position.z<-.8 and mate.position==mate.target_pos,"pinned in a 64 cm opening: yield without crossing a jamb or failing host validation")
	box("Divider",Vector3(1.,2.,.04),p.position+Vector3(0.,1.,-.2))
	mate.target_pos=p.position+Vector3.FORWARD*.40
	await physics_frame
	check(p.team_contact.resolve(p,idle,idle,DT)==idle,"no shove through a closed leaf")
	fixtures.free()
	print("TEAM_CONTACT checks=",checks.size()," failures=",failures.size()," nearest=",nearest," release=",gap)
	quit(0 if failures.is_empty() else 1)

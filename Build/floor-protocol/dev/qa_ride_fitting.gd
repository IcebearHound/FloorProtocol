extends SceneTree
## Check every selectable uniform, with the full skin fit and palm solver.
## Compare footrests and grip targets at rest and in left and right bends.
const Cast=preload("res://scripts/cast.gd")
const Vehicle=preload("res://scripts/campaign/duty_vehicle.gd")
const Rider=preload("res://scripts/campaign/ride_pose.gd")
class Player:
	extends Node3D
	var avatar
	var local=false
	var role=0
	var game={"campaign":null}

var rig_count=0
var tested=0
var faults=0
var hands=0.
var feet=0.
var kit
var motor
var board

func _initialize(): call_deferred("run")

func run():
	kit=load(Vehicle.kit_path()).instantiate(); root.add_child(kit)
	motor=Vehicle.new()
	motor.motor=true; motor.motion.motor=true; motor.model=kit.get_node("Motorcycle")
	motor.steering=motor.model.get_node("Steering")
	board=Vehicle.new(); board.model=kit.get_node("Board")
	for entry in Cast.employees():
		check_rig(entry.key)
		if rig_count%9==0: await process_frame
	print("FITTING rigs=",rig_count," tests=",tested," faults=",faults," hands=",hands," feet=",feet)
	kit.free()
	quit(1 if faults>0 or rig_count==0 else 0)

func check_rig(skin: String):
	var p=Player.new(); root.add_child(p)
	var a=load("res://scripts/staff_avatar.gd").new(); p.avatar=a; p.add_child(a)
	a.build(false,3,skin); a.rotation.y=PI; a.set_process(false)
	var rig=a.skeleton
	if not rig:
		print("MISSING RIG ",skin); faults+=1; p.free(); return
	var e=load("res://scripts/actor_equipment.gd").new()
	rig.add_child(e); e.active=false; e.build(p,rig)
	rig.skeleton_updated.disconnect(e.capture_final_pose)
	rig_count+=1
	if not e.palms.has("left") or not e.palms.has("right") or not e.chains.has("left") or not e.chains.has("right") or not e.chains.right.has("foot") or not e.chains.left.has("foot"):
		print("MISSING CHAINS ",skin); faults+=1; p.free(); return
	for sample in [[board,0],[motor,0],[motor,1]]:
		var v=sample[0]; var seat=sample[1]; var m=v.motion
		var rec={"v":v,"seat":seat,"time":1.,"side":1.,"approach":1.1,"bones":{},"foot_error":0.}
		for i in [-1.,0.,1.]:
			rig.reset_bone_poses()
			a.animation.play("motion/idle"); a.animation.seek(.73,true)
			m.speed=absf(i)*(12. if v.motor else 7.)
			m.bank=i*(.342 if v.motor else .26)
			m.steer=i; m.tilt=i*.73; m.pitch=i*.079
			v.model.rotation.z=-m.bank if v.motor else 0.
			v.model.rotation.x=0. if v.motor else -m.pitch*.75
			if v.motor: v.steering.basis=Basis(Vector3(0,.86,.51).normalized(),-m.steer*lerpf(.36,.065,smoothstep(0.,10.,absf(m.speed))))
			p.position=Vector3.BACK*(.717 if seat==1 else .267 if v.motor else 0.)
			Rider.bind_body(e,rec)
			tested+=1; hands=maxf(hands,e.hand_error); feet=maxf(feet,rec.foot_error)
			if not rec.bones.has("hips") or not rec.bones.has("spine") or rec.foot_error>.005 or e.hand_error>.005 or not is_finite(rec.foot_error) or not is_finite(e.hand_error):
				faults+=1; print("FITERR ",skin," motor=",v.motor," seat=",seat," lean=",i," feet=",rec.foot_error," hands=",e.hand_error)
	p.free()

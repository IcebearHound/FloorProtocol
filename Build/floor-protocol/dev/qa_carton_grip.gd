extends SceneTree
## Compare the original two Skin meshes against the same carton the world
## displays 3 km from the origin. Capture before working poses are restored.
const Box=preload("res://scripts/campaign/parcel_hold.gd")
const Carton=preload("res://scripts/campaign/post_carton.gd")
class Delivery extends RefCounted:
	const ORIGIN=Vector3(3000,0,0)
	var active=true
	var enabled=true
	var public={}
	var five_day:
		get: return self
	var underground={"repair":null}
	func carrying(_state,id): return id==1
class Carrier extends Node3D:
	var avatar
	var local=false
	var crouching=false
	var downed=false
	var captured=false
	var traversing=false
	var grounded=true
	var bob=0.
	var yaw=0.
	var pitch=0.
	var velocity=Vector3.ZERO
	var inventory={"equipped":"parcel"}
	var held_item=preload("res://scripts/held_item_state.gd").new()
	var perch=preload("res://scripts/campaign/shoulder_pose.gd").new()
	var game={"campaign":Delivery.new(),"head_bob":true,"state":{}}
	var peer_id=1

var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var rows=[]
var failures=[]
var ready=false
var sample=""

func _initialize(): call_deferred("run")

func inspect(e):
	if sample.is_empty() or not e.push.active: return
	var frame=Box.carry_pose(e.player).translated(Delivery.ORIGIN)
	var inv=frame.affine_inverse()
	for side in ["left","right"]:
		var wrist=e.world_pose(e.chains[side].hand)
		var seat=inv*wrist.origin
		var points=e.palm_points(side,frame.basis)
		var gap=INF
		var near=0
		var peak=0.
		for point in points:
			var at=seat+point
			var delta=at.abs()-Vector3(Box.RIM,Carton.HEIGHT,.18)
			var outside=maxf(delta.x,maxf(delta.y,delta.z))
			if outside<.004: near+=1
			gap=minf(gap,outside)
			peak=maxf(peak,at.y)
		var row={"skin":e.actor.appearance,"clip":sample,"side":side,"error":e.push.error,"pad":e.palms[side].carton_pad,"wrist":seat,"gap":gap,"near":near,"points":points.size(),"top":peak}
		rows.append(row)
		if e.palms[side].skin.is_empty() or e.push.error>.003 or gap<-.001 or gap>.004:
			failures.append(row)
			if failures.size()<6: print("CARTON_MISS ",row)
	ready=true; sample=""

func run():
	var keys=[]
	for spec in preload("res://scripts/cast.gd").employees():
		if "--sample" in OS.get_cmdline_user_args() and spec.key.get_file() not in ["Character_07","Character_20_Female_Police","Character_29_Female","Character_41_Female","Character_Male_34"]: continue
		keys.append(spec.key)
	var clips=[["carry_idle",.68,0.,0.],["carry",.28,.91,3.5],["carry",.83,PI,2.7],["crouch",.24,-1.35,1.15],
		["carry_idle",.68,0.,0.,-.48],["carry",.28,.91,3.5,-.36],["carry",.83,PI,2.7,-.65],["crouch",.24,-1.35,1.15,-.59]]
	for key in keys:
		var carrier=Carrier.new()
		root.add_child(carrier)
		carrier.position=Delivery.ORIGIN+Vector3(-40,.15,-21)
		carrier.held_item.current="cargo"
		var actor=preload("res://scripts/staff_avatar.gd").new()
		carrier.add_child(actor); carrier.avatar=actor
		actor.build(false,3,key); actor.rotation.y=PI
		actor.set_process(false)
		var rig=actor.skeleton
		var e=preload("res://scripts/actor_equipment.gd").new()
		rig.add_child(e); e.build(carrier,rig)
		rig.skeleton_updated.connect(inspect.bind(e))
		for pose in clips:
			carrier.crouching=pose[0]=="crouch"
			carrier.pitch=pose[4] if pose.size()>4 else 0.
			carrier.yaw=pose[2]; carrier.rotation.y=pose[2]
			carrier.velocity=Vector3.RIGHT*pose[3]
			carrier.bob=pose[1]*TAU
			actor.animation.play("motion/"+pose[0])
			actor.animation.pause()
			actor.animation.seek(pose[1],true); actor.animation.advance(0)
			ready=false
			sample=pose[0]+" "+str(pose[1])+" pitch "+str(carrier.pitch)
			for i in 6:
				await process_frame
				if ready: break
			if not ready:
				print("CARTON_NO_POSE ",key," ",sample)
				quit(2); return
		carrier.free()
	if not folder.is_empty():
		var file=FileAccess.open(folder.path_join("palms.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(rows)); file.close()
	print("CARTON_HANDS ",keys.size()," rigs ",rows.size()," grips ",failures.size()," failures")
	quit(0 if keys.size()>0 and failures.is_empty() and rows.size()==2*keys.size()*clips.size() else 1)

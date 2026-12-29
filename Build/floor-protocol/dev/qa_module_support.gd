extends SceneTree
## Isolate the service tray / carry / seat poses at the real map offset.
## The route test owns controls and live hold timing; this checks the final
## skinned hand of every selectable rig against the original steel housing.
const Service=preload("res://scripts/campaign/five_day_well_repair.gd")
class Bench extends RefCounted:
	var Rules:
		get: return self
	var skill_checks:
		get: return self
	var active=false
	var public={"five_day":{"event":"D5-03","holds":{},"world":{"well_lift":{"owner":1},"well_repair":{"selected":1,"holder":1}}}}
	func find_task(_data,_id): return {"seconds":3.}
	func working(_who,_task): return true

class Operator extends Node3D:
	var avatar
	var equipment
	var inventory={"equipped":"well_bypass","bag_open":false}
	var game={"state":{},"campaign":null}
	var peer_id=1
	var captured=false
	var hidden=false
	var held_item=preload("res://scripts/held_item_state.gd").new()
	var perch=preload("res://scripts/campaign/shoulder_pose.gd").new()
	var downed=false
	var death_until=0
	var traversing=false
	var crouching=false
	var local=false

class Equipment extends "res://scripts/actor_equipment.gd":
	var station
	func well_repair(): return station

var errors=[]
var seen=0
var rows=[]
var origin=Vector3(2980.93,-9.322,-26.03)
var rack=Transform3D(Basis(Vector3.UP,PI),Vector3(2981.40,-9.305532,-25.35)+Service.tray_offset(1))
var seat=Transform3D(Basis(Vector3.UP,PI),Vector3(2981.80,-8.025532,-25.67))

func _initialize(): call_deferred("run")

func pose(op,move: String,t: float):
	var anim=op.avatar.animation
	anim.play("motion/"+move); anim.pause(); anim.seek(t,true); anim.advance(0)
	await process_frame
	await process_frame

func test(skin: String):
	var op=Operator.new()
	root.add_child(op); op.position=origin
	var avatar=preload("res://scripts/staff_avatar.gd").new(); op.add_child(avatar); op.avatar=avatar
	avatar.build(false,3,skin); avatar.set_process(false); avatar.animation.pause()
	var bench=Bench.new(); op.game.campaign=bench
	var repair=Service.new(); repair.c=bench; repair._world=weakref(bench)
	var module=preload("res://assets/five-day/authored/bypass_module.tscn").instantiate()
	root.add_child(module); module.global_transform=rack; repair.BPFace.install(module)
	repair.module_visuals=[module]
	var socket=Marker3D.new(); root.add_child(socket); socket.global_transform=seat; repair.module_socket=socket
	var eq=Equipment.new(); avatar.skeleton.add_child(eq); eq.station=repair; op.equipment=eq
	eq.build(op,avatar.skeleton)
	await pose(op,"idle",0.)
	repair.pickup_started-=1000
	await pose(op,"idle",.25)
	var report={"skin":skin,"touch":repair.pickup_attached,"reach":-1.,"seat":-1.,"slip":0.,"gap":0.,"clip":0.,"anchor":str(repair.pickup_contact)}
	var dims=module.get_node("InsulatedHousing").mesh.get_aabb().size
	var ready=true
	for stage in ["tray","carry","turn","offer","seat"]:
		if stage=="carry":
			repair.pickup_lift_started-=1000
			await pose(op,"walk",.2)
		if stage=="turn":
			op.rotation.y=1.21; await pose(op,"walk",.5)
		if stage=="offer":
			op.rotation.y=-.44; op.position=Vector3(2981.99,-9.322,-25.99)
			await pose(op,"idle",.0)
			bench.public.five_day.holds.module={"progress":.01,"actor":1}
			await pose(op,"idle",.1)
		if stage=="seat":
			bench.public.five_day.holds.module.progress=2.96667
			await pose(op,"idle",.75)
		var final=eq.well_module_pose
		if final.is_empty() or not repair.module_pose_ready(op): ready=false; break
		var palm=final.palm
		if not palm.is_equal_approx(module.global_transform): ready=false
		var pad=palm.basis.inverse()*(palm.origin-final.skin_hand.origin)
		report.slip=maxf(report.slip,pad.distance_to(repair.pickup_contact))
		var closest=INF; var top=-INF
		for v in final.skin_points:
			var d=palm.basis.inverse()*(v-palm.origin)
			top=maxf(top,d.y)
			if absf(d.x)<=dims.x*.5 and absf(d.z)<=dims.z*.5: closest=minf(closest,-d.y)
		report.clip=maxf(report.clip,top); report.gap=maxf(report.gap,closest)
		seen+=1
		if stage=="tray":
			report.reach=palm.origin.distance_to(rack.origin)
			if repair.pose_angle(palm,rack)>repair.CONTACT_ANGLE: ready=false
		if stage=="seat":
			report.seat=palm.origin.distance_to(seat.origin)
			if repair.pose_angle(palm,seat)>repair.CONTACT_ANGLE: ready=false
	rows.append(report)
	if not ready or not report.touch or report.seat>repair.SEAT_DISTANCE or report.reach>repair.CONTACT_DISTANCE or report.gap>.0017 or report.clip>0 or report.slip>.012:
		errors.append(report)
		if errors.size()<5: print("SERVICE_DETAIL ",report)
	op.free(); module.free(); socket.free()

func run():
	var skins=preload("res://scripts/cast.gd").employees()
	for e in skins:
		await test(e.key)
	if skins.is_empty() or seen!=skins.size()*5: errors.append("missing pose")
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not folder.is_empty():
		var file=FileAccess.open(folder.path_join("bypass-poses.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(rows,"  ")); file.close()
	print("SERVICE_POSES skins=",skins.size()," poses=",seen," errors=",errors.size())
	quit(0 if errors.is_empty() else 1)

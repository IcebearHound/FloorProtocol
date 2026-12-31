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
	var game={"state":{},"campaign":null,"head_bob":true}
	var pitch=-.78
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
	if DisplayServer.get_name()=="headless" and "--detail" in OS.get_cmdline_user_args(): avatar.install_detail(true)
	var detailed=is_instance_valid(avatar.detailed_face)
	var original=avatar.detailed_face.mesh if detailed else null
	if not detailed and (DisplayServer.get_name()!="headless" or "--detail" in OS.get_cmdline_user_args()):
		errors.append("missing staff hand: "+skin)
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
	report.detail=detailed; report.side_gap=0.; report.thumb=1.; report.curl=1.
	var dims=module.get_node("InsulatedHousing").mesh.get_aabb().size
	var ready=true
	for stage in ["tray","carry","look","turn","offer","seat","withdraw"]:
		if stage=="carry":
			repair.pickup_lift_started-=1000
			await pose(op,"walk",.2)
		if stage=="look":
			op.position.z-=.7; op.pitch=-1.12
			await pose(op,"idle",.6)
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
		if stage=="withdraw":
			bench.public.five_day.holds.clear()
			await pose(op,"idle",.78)
			if repair.module_work_active or not repair.pickup_attached: ready=false
			repair.withdraw_started-=1000
			await pose(op,"idle",.8)
		var final=eq.well_module_pose
		if final.is_empty() or not repair.module_pose_ready(op): ready=false; break
		var palm=final.palm
		if not palm.is_equal_approx(module.global_transform): ready=false
		var pad=palm.basis.inverse()*(palm.origin-final.skin_hand.origin)
		report.slip=maxf(report.slip,pad.distance_to(repair.pickup_contact))
		var closest=INF; var top=-INF; var thumb=0.; var curl=0.
		var left=INF; var right=INF
		for v in final.skin_points:
			var d=palm.basis.inverse()*(v-palm.origin)
			var under=absf(d.x)<=dims.x*.5 and absf(d.z)<=dims.z*.5
			# The lower runners extend to 59 mm. A raised digit must be
			# beside the slide, never inside the steel or its rubber rim.
			if not detailed or under or (absf(d.x)<.059 and absf(d.z)<.084 and d.y>.005):
				top=maxf(top,d.y)
			if under: closest=minf(closest,-d.y)
			if d.y>.006 and d.y<.065 and absf(d.z)<.084:
				if d.x>0.:
					thumb=maxf(thumb,d.y); right=minf(right,d.x-.059)
				else:
					curl=maxf(curl,d.y); left=minf(left,-d.x-.059)
		if detailed:
			if not eq.bypass_grip.active() or not is_finite(left+right): ready=false
			report.side_gap=maxf(report.side_gap,maxf(left,right))
			report.thumb=minf(report.thumb,thumb); report.curl=minf(report.curl,curl)
		report.clip=maxf(report.clip,top); report.gap=maxf(report.gap,closest)
		seen+=1
		if stage=="tray":
			report.reach=palm.origin.distance_to(rack.origin)
			if repair.pose_angle(palm,rack)>repair.CONTACT_ANGLE: ready=false
		if stage=="seat":
			report.seat=palm.origin.distance_to(seat.origin)
			if repair.pose_angle(palm,seat)>repair.CONTACT_ANGLE: ready=false
		if stage=="withdraw" and palm.origin.distance_to(seat.origin)<.08: ready=false
	if detailed:
		if report.thumb<.024 or report.curl<.032 or report.side_gap>.008: ready=false
		op.inventory.bag_open=true; op.held_item.current="well_bypass"
		await pose(op,"idle",.83)
		if avatar.detailed_face.mesh!=original or eq.bypass_grip.active() or not eq.well_module_pose.is_empty(): ready=false
	rows.append(report)
	if not ready or not report.touch or report.seat>repair.SEAT_DISTANCE or report.reach>repair.CONTACT_DISTANCE or report.gap>.0017 or report.clip>0 or report.slip>.012:
		errors.append(report)
		if errors.size()<5: print("SERVICE_DETAIL ",report)
	op.free(); module.free(); socket.free()

func run():
	var carry=rack.translated_local(Vector3(.22,-.12,.22))
	carry.basis*=Basis(Vector3.UP,.21)
	var clear=Service.lift_from_tray(rack,carry,.42)
	var offset=rack.affine_inverse()*clear.origin
	if absf(offset.x)>.001 or offset.y<.03 or offset.z<.14 or not clear.basis.is_equal_approx(rack.basis):
		errors.append("BP turned before leaving its tray")
	var skins=preload("res://scripts/cast.gd").employees()
	for e in skins:
		await test(e.key)
	if skins.is_empty() or seen!=skins.size()*7: errors.append("missing pose")
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not folder.is_empty():
		var file=FileAccess.open(folder.path_join("bypass-poses.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(rows,"  ")); file.close()
	print("SERVICE_POSES skins=",skins.size()," poses=",seen," errors=",errors.size())
	quit(0 if errors.is_empty() else 1)

extends "res://dev/qa_route_frames.gd"
## Check rendered hub phase against the path actually taken, including
## steering the supply trolley round the two corners on its way to H03.
const STOCK={"cart":"D2-03","trolley":"D3-02","track":"D3-04"}
var ride
var odometer=0.
var observed=0
var phase=0.
var wander=0.
var visible_hub=false
var latched=0
var last_pose=Vector3.INF
var seen_tread=false
var dressed=0
var seam=0.
var free_distance=0.
var grip_floor=INF
var grip_ceil=-INF
var shoulder_lag=0.
var edges={}
var moved_to=Vector3.INF

# At process_frame the body has already moved on the next physics tick,
# but SkeletonModifier3D and the active skin still belong to N-1. Sample
# the actual same-draw positions of skin, grip, socket and both cuffs.
func rendered_grip():
	if not is_instance_valid(ride): return
	var station=c.five_day.camp
	var gate=station.hands.get(p.peer_id)
	if not is_instance_valid(gate) or gate.sampled!="track" or gate.contacts.size()!=2: return
	var cart=station.cart
	if moved_to==cart.global_position or ride.bogie.traveled<=0.:return
	var e=gate.equipment
	for side in ["left","right"]:
		var view=gate.view_rigs[side]
		var pair=view.cuffs
		if pair.is_empty() or not pair[0].is_visible_in_tree() or not pair[1].is_visible_in_tree(): return
		var reach=gate.contacts[side]
		var wrist=pair[0].global_position
		seam=maxf(seam,wrist.distance_to(reach[3]))
		var centre=cart.to_global(Vector3(.102 if side=="right" else -.102,.853,.27))
		seam=maxf(seam,centre.distance_to(reach[1]))
		shoulder_lag=maxf(shoulder_lag,gate.body_error)
		var chain=e.chains[side]
		var skin=view.delta*gate.primary(side).global_transform
		var visible_hand=skin*view.rig.get_bone_global_pose(chain.hand)
		var visible_elbow=skin*view.rig.get_bone_global_pose(chain.forearm)
		seam=maxf(seam,visible_hand.origin.distance_to(wrist))
		seam=maxf(seam,visible_elbow.origin.distance_to(pair[1].global_position))
		if edges.has(side) and dressed%7!=0: continue
		if not edges.has(side):
			edges[side]=e.push.edges(e.palms[side])
			view.solver.palms=e.palms
		var relative=cart.global_basis.inverse()*skin.basis*view.rig.global_basis.inverse()
		var points=view.solver.palm_points(side,relative.inverse())
		var seat=cart.global_basis.inverse()*(visible_hand.origin-centre)
		var clearance=INF
		for edge in edges[side]:
			var a=seat+points[edge.x]; var b=seat+points[edge.y]
			var v=Vector2(a.y,a.z); var span=Vector2(b.y,b.z)-v
			var t=clampf(-span.dot(v)/maxf(.0000000001,span.length_squared()),0.,1.)
			if absf(lerpf(a.x,b.x,t)+(.102 if side=="right" else -.102))>.182:continue
			clearance=minf(clearance,(v+span*t).length()-.03)
		grip_floor=minf(grip_floor,clearance)
		grip_ceil=maxf(grip_ceil,clearance)
	dressed+=1
	moved_to=cart.global_position

func sample_frame():
	super.sample_frame()
	if not is_instance_valid(ride): return
	var rig=ride.bogie
	if rig==null or not is_instance_valid(rig.chassis) or not rig.chassis.is_visible_in_tree(): return
	var center=rig.chassis.global_position
	var road=center-last_pose; road.y=0.
	last_pose=center
	if road.length()<.9: free_distance+=road.length()
	if rig.traveled<=odometer: return
	odometer=rig.traveled
	for pair in rig.axles:
		var hub=pair.tyre
		var at=rig.chassis.to_local(hub.global_position)
		var turn=Basis(Vector3.RIGHT,pair.distance/rig.RAD)
		phase=maxf(phase,hub.basis.y.normalized().distance_to(turn.y))
		wander=maxf(wander,absf(at.y-rig.RAD))
		visible_hub=hub.is_visible_in_tree() and hub.mesh!=null
	observed+=1
	if rig.traveled>.41 and not seen_tread:
		seen_tread=true; capture_endpoint("wheels-rolling")
	if "clips" in ride and ride.clips.size()==2 and ride.clips[0].is_visible_in_tree() and absf(ride.clips[1].rotation.x)<.05:
		latched+=1
		var e=p.equipment
		if not e.push.active or not is_instance_valid(e.push.sleeves) or not e.push.sleeves.is_visible_in_tree(): return
		for side in ["left","right"]:
			var seam_arm=e.push.cuffs[side]
			var chain=e.chains[side]
			var tip=e.push.view.global_transform*e.push.view.get_bone_global_pose(chain.hand).origin
			var bend=e.push.view.global_transform*e.push.view.get_bone_global_pose(chain.forearm).origin
			if not seam_arm[0].is_visible_in_tree() or not seam_arm[1].is_visible_in_tree(): return
			seam=maxf(seam,tip.distance_to(seam_arm[0].global_position))
			seam=maxf(seam,bend.distance_to(seam_arm[1].global_position))
		dressed+=1

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if STOCK.get(task_id)!=current_endpoint(): return await super.physical(task_id,move_to_station)
	var line=c.five_day
	var model=line.camp if task_id=="track" else line.fuel if task_id=="cart" else line.clinic
	ride=model.stage if task_id=="cart" else model.fittings
	if not check(is_instance_valid(ride) and ride.bogie.axles.size()==4,"the moving body owns four road wheels"): return false
	odometer=ride.bogie.traveled
	var start=odometer
	observed=0; phase=0.; wander=0.; latched=0; free_distance=0.
	last_pose=ride.bogie.chassis.global_position; seen_tread=false
	if task_id=="track":RenderingServer.frame_post_draw.connect(rendered_grip)
	var ok=await super.physical(task_id,move_to_station)
	if task_id=="track":RenderingServer.frame_post_draw.disconnect(rendered_grip)
	if not ok: return false
	await step(3)
	await capture_endpoint("wheels-parked")
	var travel=odometer-start
	print("ROLLING_STOCK ",task_id," moved=",free_distance," path=",travel," moving=",observed," phase=",phase," level_mm=",wander*1000.," latched=",latched)
	ride=null
	if not check(visible_hub and observed>=6 and free_distance>.8 and travel>=.9*free_distance and travel<=1.1*free_distance,"actual swivel travel matches the pushed distance"): return false
	if task_id=="track":
		print("GATE_SLEEVES count=",dressed," gap=",seam*1000.," skin_mm=",grip_floor*1000.,"..",grip_ceil*1000.," pose_mm=",shoulder_lag*1000.)
		if not check(grip_floor>-.0006 and grip_ceil<.003 and shoulder_lag<.003,"hands wrap the sixty mm rail without sinking through the bar"):return false
		if not check(dressed>=4 and seam<.012,"two projected cuffs stay on the relief cart hand grips"): return false
	if task_id=="trolley":
		print("WORK_GLOVES hands=",dressed," seam_mm=",seam*1000.)
		if not check(dressed>3 and seam<.001,"both sleeves follow the grip and its view-space elbows"): return false
	if task_id=="trolley" and not check(latched>2,"two cam latches close on the loaded cooler"): return false
	return check(wander<.0006 and phase<.002,"all four treads turn on their actual axles")

extends "res://dev/qa_transfer_station.gd"
## Same bridge save and normal boarding route as qa_transfer_station.
## Use FLOOR_PROTOCOL_CONTINUOUS_RESULT to retain the real sight lines.
var contact_gap:=INF
var wrist_at:=Vector3.ZERO
var cuff_clearance:=0.
var balanced:=false

func route():
	if "--from-platform" not in OS.get_cmdline_user_args():
		await super.route()
		return
	# The E-02-train pause save is taken on the platform, after the nurse
	# but before boarding. Door leaves may already be open when restored.
	var f=c.public.five_day
	if not check(c.five_day.evacuation.journey.choosing(f) and not f.world.evacuation.boarded,"resume the original platform save before automatic selection"): return
	await dawn_evacuation_route()

func aim_seated(yaw: float,pitch: float) -> void:
	var motion:=Vector2(wrapf(p.yaw-p.rotation.y-yaw,-PI,PI),p.pitch-pitch)
	p.apply_mouse_look(motion/(game.sensitivity*p.study.scale))

func ride_to(t: float) -> bool:
	for i in 800:
		if c.failure or c.public.stage!="home": return false
		if float(c.public.five_day.world.evacuation.ride_seconds)>=t: return true
		await step()
	return check(false,"train reaches "+str(t))

# Final skin poses are temporary in Godot. Read the actual fingers before
# the mixer restores its unmodified tracks, not from the solver's target.
func contact() -> void:
	var ride=c.five_day.evacuation.ride
	var eq=p.equipment
	var sheet: Transform3D=ride.card.global_transform
	var half: Vector2=ride.medical_card.SIZE*.5
	var wrist: Vector3=eq.world_pose(eq.chains.right.hand).origin
	wrist_at=p.to_local(wrist)
	var origin:=sheet.affine_inverse()*wrist
	cuff_clearance=origin.z-half.y
	var left=eq.chains.left
	var free_wrist: Vector3=p.to_local(eq.world_pose(left.hand).origin)
	var knee: Vector3=p.to_local(eq.world_pose(left.shin).origin)
	var other: Vector3=p.to_local(eq.world_pose(eq.chains.right.shin).origin)
	var pelvis: Vector3=p.to_local(eq.world_pose(ride.poses[p.peer_id].bench.hips).origin)
	var cushion: Vector3=ride.seats[ride.slot(c.public,p.peer_id)].cushion
	var height: float=cushion.y-c.five_day.evacuation.entry.y
	balanced=pelvis.y>height+.1 and pelvis.y<height+.22 and absf(pelvis.z)<.08
	balanced=balanced and knee.x<-.07 and other.x>.07 and maxf(knee.z,other.z)<-.26
	balanced=balanced and free_wrist.x<-.055 and free_wrist.z<-.07 and free_wrist.y>knee.y+.065
	for side in eq.chains:
		var foot: Vector3=p.to_local(eq.world_pose(eq.chains[side].foot).origin)
		balanced=balanced and foot.y>-.03 and foot.y<.19 and foot.z<-.29
	contact_gap=INF
	var points: PackedVector3Array=eq.palm_points("right",sheet.basis)
	for v: Vector3 in points:
		var pad:=origin+v
		if absf(pad.x)<=half.x and absf(pad.z)<=half.y:
			contact_gap=minf(contact_gap,-pad.y)
	# Independently sample the actual skinned edges at sub-mm intervals
	# wherever a long triangle could be closer than its in-bounds tip.
	for pair: Vector2i in eq.palms.right.page_edges:
		var a:=origin+points[pair.x]
		var b:=origin+points[pair.y]
		if -maxf(a.y,b.y)>=contact_gap: continue
		if minf(a.x,b.x)>half.x or maxf(a.x,b.x)<-half.x or minf(a.z,b.z)>half.y or maxf(a.z,b.z)<-half.y: continue
		var steps:=ceili(a.distance_to(b)/.0005)
		for i in range(1,steps):
			var v:=a.lerp(b,float(i)/steps)
			if absf(v.x)<=half.x and absf(v.z)<=half.y:
				contact_gap=minf(contact_gap,-v.y)

func sample(tag: String,turn: float,pitch: float) -> bool:
	var ride=c.five_day.evacuation.ride
	aim_seated(turn,pitch)
	await step(3)
	await process_frame
	if not check(absf(wrapf(p.camera.rotation.y-turn,-PI,PI))<.01 and absf(p.camera.rotation.x-pitch)<.01,"free seat look: "+tag): return false
	if not check(absf(contact_gap-.002)<.0015,"palm supports page without fingers through it: "+tag): return false
	if not check(cuff_clearance>.04,"the near card edge clears the bandaged wrist: "+tag): return false
	if not check(balanced,"hips on cushion, legs forward, feet at floor and free wrist above thigh: "+tag): return false
	var skin=ride.seated_skin
	if not check(skin.is_visible_in_tree() and skin.rig==p.equipment.rig and not skin.pieces.is_empty() and ride.cradle.meshes.is_empty(),"only the continuous seated skin is rendered: "+tag): return false
	if not check(skin.pieces.any(func(piece): return piece.copy.is_visible_in_tree() and piece.copy.layers==2 and piece.copy.get_node(piece.copy.skeleton)==skin.rig),"original seated bones in the eye layer: "+tag): return false
	await capture_endpoint(tag)
	return true

func train_ride_assertions(with_card: bool=false) -> bool:
	if not await super.train_ride_assertions(with_card): return false
	if not with_card:
		if not await ride_to(2.65): return false
		aim_seated(-.58,-.48)
		await capture_endpoint("train-reach")
		if not await ride_to(3.98): return false
		await capture_endpoint("train-two-palms")
		aim_seated(0.,c.five_day.evacuation.ride.Seat.PITCH)
		return true
	p.equipment.rig.skeleton_updated.connect(contact)
	var ok:=await inspect_card()
	p.equipment.rig.skeleton_updated.disconnect(contact)
	aim_seated(0.,c.five_day.evacuation.ride.Seat.PITCH)
	return ok

func inspect_card() -> bool:
	var ride=c.five_day.evacuation.ride
	if not await sample("train-reading",0.,ride.Seat.PITCH): return false
	var held: Vector3=p.to_local(ride.card.global_position)
	var wrist:=wrist_at
	for point in [["train-right",-.96,-.58],["train-down",0.,-1.4],["train-left",1.42,-.91],["train-behind",3.1,-1.32]]:
		if not await sample(point[0],point[1],point[2]): return false
		if not check(wrist.distance_to(wrist_at)<.018 and held.distance_to(p.to_local(ride.card.global_position))<.025,"turning the head leaves both grips in seat space"): return false
	if not await ride_to(11.8): return false
	if not await sample("train-lap",-.18,-1.16): return false
	var lap: Vector3=p.to_local(ride.card.global_position)
	return check(lap.y<held.y-.105 and lap.z>held.z+.035 and ride.card.global_basis.y.dot(Vector3.UP)>.96,"the original sheet settles flat over the knees")

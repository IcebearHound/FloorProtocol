extends "res://dev/qa_route_frames.gd"
## Exercise the actual two-handed payload, free drop, reclaim and bin at night.
var tracing=false
var folds=[]
var opening=false
var shut=false
var records=0
var worst=0.
var hinge_error=0.
var seen_shroud=false
var gap=[]
var wing=false
var spot_samples=0
var dark_samples=0
var poorest=1.
var went_in=false
var released_at=-1
var resumed=false

func sample_frame():
	super.sample_frame()
	if not is_instance_valid(c) or not is_instance_valid(p) or not c.active or not c.public.has("five_day") or current_endpoint()!="D3-06": return
	var night=c.five_day.night
	var cargo=c.public.five_day.world.get("night",{})
	if cargo.is_empty() or not is_instance_valid(night.package): return
	if night.door_view(c.public) and not night.skip_camera and not night.saved_cameras.is_empty():
		if p.lamp.visible:
			var ray=(night.chicken.global_position+Vector3.UP*.41-p.lamp.global_position).normalized()
			poorest=minf(poorest,-p.lamp.global_basis.z.dot(ray))
			spot_samples+=1
		elif not p.effective_flashlight(): dark_samples+=1
	if not wing and cargo.started and not cargo.fallen and night.bird.travel>.4:
		var toward=night.END-night.START; toward.y=0.
		wing=night.bird.feathers.coated.size()>1 and (-night.chicken.basis.z).dot(toward.normalized())>.99
	if folds.size()<4 and night.cinch>=[.173,.408,.627,.953][folds.size()]:
		var screen=night.package.get_node("FoldedShroud")
		if screen.is_visible_in_tree() and screen.material_override and absf(screen.material_override.get_shader_parameter("cinch")-night.cinch)<.001:
			folds.append(night.cinch)
			capture_endpoint("cinch-%d"%folds.size())
	if not tracing: return
	var receiver=night.receiver
	var selected=receiver.bins[int(cargo.get("bin",0))]
	hinge_error=maxf(hinge_error,selected.lid.position.distance_to(selected.hinge))
	var mod=night.contacts.get(p.peer_id)
	if is_instance_valid(mod) and not mod.rig.skeleton_updated.is_connected(final_grasp):
		mod.rig.skeleton_updated.connect(final_grasp)
	if receiver.loft and night.package.visible:
		went_in=true
		if not seen_shroud and float(cargo.lid)<.80:
			seen_shroud=true
			capture_endpoint("bin-cast")
	if not opening and float(cargo.lid)>.75 and not cargo.disposed:
		opening=true
		var other=receiver.bins[1-int(cargo.get("bin",0))]
		check(receiver.bins.size()==2 and receiver.bins.all(func(bin): return bin.body.get_meta("faces_driveway",false) and bin.lid.get_parent()==c.map.get_node("Buildings/A02") and absf(bin.closed.y.normalized().y)<.001),"both native bins have level lids and face the driveway")
		check(not selected.lid.basis.is_equal_approx(selected.closed) and other.lid.basis.is_equal_approx(other.closed),"only the chosen lid pivots")
		capture_endpoint("bin-open")
	if opening and not resumed and not cargo.disposed:
		if released_at<0 and float(cargo.lid)>=.995:
			key(KEY_E,false,true)
			released_at=Engine.get_physics_frames()
		elif released_at>0 and Engine.get_physics_frames()>released_at+54:
			check(float(cargo.lid)<.01 and night.carrying(p.peer_id) and night.package.is_visible_in_tree() and not receiver.loft,"letting go shuts the lid but keeps the payload")
			resumed=true
			capture_endpoint("bin-released")
			key(KEY_E,true,true)
	if opening and not shut and cargo.disposed and float(cargo.lid)<.05:
		shut=true
		capture_endpoint("bin-closed")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if current_endpoint()!="D3-06": return await super.physical(task_id,move_to_station)
	if task_id=="wrap":
		var n=c.five_day.night
		await step(35)
		await aim(c.targets.five_night_chicken)
		await capture_endpoint("plumage")
		print("LAMP at threshold lit=",spot_samples," dark=",dark_samples," boresight=",poorest)
		check(spot_samples+dark_samples>=2 and poorest>=.967,"a lit lamp covers the walking body up to free look; a dark lamp stays dark")
		check(wing and n.bird.tumble>=.99,"headless bird walks forward and the folded wing rests on the floor")
		return await super.physical(task_id,move_to_station)
	if task_id!="dispose": return await super.physical(task_id,move_to_station)
	print("HEM captured=",folds)
	if not check(folds.size()==4 and not c.five_day.night.package.get_node("FoldedShroud").material_override,"four stages of the original canvas close, then leave a sealed mesh"): return false
	if not await take_out_owned("contaminated_parcel"): return false
	var th=c.five_day.night
	await step(18)
	tracing=true
	p.pitch=-.6
	await step(6)
	await capture_endpoint("bundle-carry")
	var at=th.package.global_position
	dispatched_key(KEY_G); dispatched_key(KEY_G,false)
	await step(14)
	if not check(not th.carrying(p.peer_id) and th.package.is_visible_in_tree(),"G sets the original bundle down"): return false
	var target=c.targets.five_night_chicken
	await aim(target)
	await capture_endpoint("bundle-down")
	var cast=PhysicsRayQueryParameters3D.create(th.package.global_position+Vector3.UP*.14,th.package.global_position-Vector3.UP*1.5,9)
	cast.exclude=[p.get_rid()]
	var hit=p.get_world_3d().direct_space_state.intersect_ray(cast)
	var clearance=1. if hit.is_empty() else th.package.global_position.y-hit.position.y
	if not check(absf(clearance)<.007,"the bag settles against the real floor after G"): return false
	print("DROP clearance_mm=",1000*clearance," original=",at-c.ORIGIN," grounded=",th.package.position," feet=",p.position-c.ORIGIN," aim=",c.aim())
	# Repeat this handoff on the real D3-06 checkpoint, not a jump into
	# an empty night.world. A stale pickup and a missing carrier used to
	# strand progress here. Keep the remote out of the local input stream.
	var peer=2
	game.roster[peer]=game.roster[p.peer_id].duplicate(true)
	game._spawn_player(peer)
	var other=game.players[peer]
	other.set_physics_process(false)
	other.position=p.position+Vector3(0,0,.61)
	other.yaw=p.yaw; other.rotation.y=p.yaw
	other.target_pos=other.position
	th.cargo(peer,"pickup")
	th.cargo(p.peer_id,"pickup")
	var snapshot=JSON.parse_string(JSON.stringify(c.model.data))
	var passed=th.carrying(peer) and not th.carrying(p.peer_id)
	check(passed and c.model.valid(snapshot) and int(snapshot.five_day.world.night.carrier)==peer,"one teammate owns the serialized parcel even after stale pickup")
	th.tick(DT)
	game.players.erase(peer); game.roster.erase(peer)
	other.queue_free()
	await step(10)
	if not check(not th.carrying(peer) and th.package.is_visible_in_tree() and absf(th.package.global_position.y-hit.position.y)<.028,"disconnect returns the bundle to the actual floor"): return false
	await aim(target)
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(15)
	if not check(th.carrying(p.peer_id),"actual pickup ray returns the single contaminated parcel"): return false
	var ok=await super.physical(task_id,move_to_station)
	if not ok: return false
	await step(80)
	tracing=false
	gap.sort()
	print("BUNDLE samples=",records," median_mm=",1000*gap[gap.size()/2] if records else -1.," entered=",went_in," wing=",wing)
	check(resumed and hinge_error<.0001 and went_in,"fixed trunnion and actual sealed object pass the open rim")
	check(records>=5 and gap[gap.size()/2]<.009,"both animated palms under the two tied webbing straps")
	print("DROP samples=",records," worst_mm=",1000*worst," hinge_mm=",hinge_error*1000.)
	return check(shut and not th.package.visible,"real lid closes and removes the carried object")

func final_grasp():
	# After all modifiers, before Skeleton3D restores its animation pose.
	if not tracing or not is_instance_valid(c) or not is_instance_valid(p): return
	var night=c.five_day.night
	var mod=night.contacts.get(p.peer_id)
	if is_instance_valid(mod) and is_instance_valid(mod.arms) and mod.arms.is_visible_in_tree() and mod.usable() and mod.contact.size()==2:
		var pose=night.package.global_transform
		var equipment=p.equipment
		var frame=pose.basis*Basis(Vector3.RIGHT,mod.Bundle.CRADLE)
		var error=0.
		for side in mod.contact:
			var hand=equipment.world_pose(equipment.chains[side].hand).origin
			var touch=hand+frame*equipment.palm_contact(side,frame,1,1.)
			var at=pose*mod.contact[side]
			error=maxf(error,touch.distance_to(at))
			if records in [0,12,30,80,152]:
				print("GRIP ",side," ",records," gap=",touch-at," shoulder=",pose.affine_inverse()*equipment.world_pose(equipment.chains[side].arm).origin," hand=",pose.affine_inverse()*hand," fingers=",frame.inverse()*equipment.world_pose(equipment.chains[side].hand).basis.orthonormalized()*equipment.palms[side].frame.y)
		worst=maxf(error,worst)
		gap.append(error); records+=1

extends "res://dev/qa_route_frames.gd"
## D1: refuse her, look through the broken pane, take the only kit from
## the open cabinet and keep E down until all six boards seat.
var ids=[]
var sounds=[]
var at_frame=[]
var outside=[]
var filmed={}
var flat_rows={}
var skin_samples=0
var palm_gap=0.
var off_center=0.
var below=0.
var eye
var stack
var bind_sound
var origin=Vector3.INF
var left=false
var first_step=0.
var distance=0.
var bend=0.
var shower=false
var settled=false
var poses={}
var windowsill
var foot_origin={}
var slip=0.
var pavement=0.
var coverage=0
var slat_hud={}
var slip_at_seam=0.

func against_glass():
	var guest=c.five_day.actors.get("aunt")
	if not is_instance_valid(guest): return
	if not is_instance_valid(c.five_day.silhouette): return
	var body=c.five_day.silhouette
	if not body.active: return
	var moment=body.age
	if not body.rising and moment<.30 or body.rising and moment>.67: return
	for side in body.chains:
		var chain=body.chains[side]
		var ankle=body.world_pose(chain.foot).origin
		if not foot_origin.has(side): foot_origin[side]=ankle
		slip=maxf(slip,foot_origin[side].distance_to(ankle))
	var sample="low"
	if body.rising:
		if moment<.265: return
		sample="tilt" if moment>.512 else "appears"
	if poses.has(sample): return
	var bounds=preload("res://scripts/cast.gd").posed_bounds(guest.avatar.model,guest)
	var ray=PhysicsRayQueryParameters3D.create(guest.global_position+Vector3.UP*.35,guest.global_position-Vector3.UP*.4,1)
	var hit=guest.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit: pavement=hit.position.y
	var floor_gap=guest.global_position.y+bounds.position.y-pavement
	var face=body.world_pose(body.bone.head)
	var hand=body.world_pose(body.chains.right.hand)
	var ring=body.rig.get_node_or_null("EmptyHands")
	var present=is_instance_valid(ring) and is_instance_valid(ring.band) and ring.band.is_visible_in_tree()
	poses[sample]={"crown":bounds.end.y,"gap":floor_gap,"head":face.basis.orthonormalized(),"keys":present}
	print("VISITOR ",sample," t=",moment," skin=",bounds," gap_mm=",floor_gap*1000.," hand=",guest.to_local(hand.origin)," head=",guest.to_local(face.origin)," left=",guest.to_local(body.world_pose(body.chains.left.hand).origin)," feet=",foot_origin," keys=",present)

func guest_results():
	var complete=poses.has_all(["low","appears","tilt"])
	if not check(complete,"both sides of the window beat"): return
	check(poses.low.crown<.833 and poses.appears.crown>1.57,"she stays below the windowsill then reaches the glass")
	var tilt=poses.tilt.head.get_rotation_quaternion().angle_to(poses.appears.head.get_rotation_quaternion())
	print("VISITOR slip_mm=",slip*1000.," turn_deg=",rad_to_deg(tilt))
	check(tilt>.18 and tilt<.62,"delayed tilt rather than a horizontal walk cycle")
	check(poses.values().all(func(item):return item.keys),"same knot on the stranger at the window")
	check(slip<.006 and poses.values().all(func(item):return absf(item.gap)<.013),"planted shoes and skin at pavement height")


func listen(node):
	if node.name!="WorldInteractionAudio": return
	bind_sound=node
	if not node.cue_played.is_connected(beat): node.cue_played.connect(beat)

func beat(key,source_id):
	var source=instance_from_id(source_id)
	if not source is Node3D or not stack.bundle.is_ancestor_of(source): return
	sounds.append(key)
	at_frame.append(float(c.public.total_time))
	outside.append(source.global_position)
	if source.name!="OutsideTap" and source_id not in ids: check(false,"a real piece must make each knock")

func contact():
	if not stack.carrying(c.public,p.peer_id) or p.inventory.equipped!="window_boards": return
	var e=p.equipment
	if not e.palms.has("right") or not e.palms.has("left"): return
	var rows=stack.rows_in_place(c.public.five_day.world.emergency_boards)
	var index=mini(5,floori(rows))
	if rows-index>.44: return
	var row=stack.bundle.get_child(index)
	var frame=row.global_basis
	# Sample the deformed skin after the modifier, not the bind pose or
	# the IK solver's requested target. Check against the rendered board.
	var hand=e.world_pose(e.chains.right.hand).origin+frame*e.palm_contact("right",frame,2,1.)
	var on_wood=row.to_local(hand)
	var garment=stack.modifiers[p.peer_id].sleeves
	if garment.size()==2 and garment.right[0].is_visible_in_tree():
		coverage+=1
		for side in garment:
			var wrist=e.world_pose(e.chains[side].hand).origin
			slip_at_seam=maxf(slip_at_seam,wrist.distance_to(garment[side][0].global_position))
	var bottom=stack.bundle.get_child(5)
	var pose=p.avatar.global_basis.orthonormalized()
	var support=e.world_pose(e.chains.left.hand).origin+pose*e.palm_contact("left",pose,1,1.)
	if index<5 or rows<=5.:
		below=maxf(below,absf(bottom.to_local(support).z-stack.TOP))
	palm_gap=maxf(palm_gap,absf(on_wood.z+stack.TOP))
	off_center=maxf(off_center,Vector2(on_wood.x+.151,on_wood.y+.032).length())
	var hud=c.interaction_indicator
	if hud.is_visible_in_tree() and hud.slats.is_visible_in_tree() and hud.card_layout=="short_side":
		var spot=p.camera.unproject_position(hand)
		if not hud.get_global_rect().has_point(spot):
			var shown=hud.status_label.text.get_slice(" / ",0)
			if shown.is_valid_int() and absi(int(shown)-index)<=1: slat_hud[shown]=true
	flat_rows[index]=true
	skin_samples+=1

func photo(tag):
	if filmed.has(tag) or captures>0: return
	filmed[tag]=true
	capture_endpoint(tag)

func frame():
	var day=c.public.five_day
	if day.event not in ["D1-03","D1-04"]: return
	var aunt=c.five_day.actors.get("aunt")
	var phase=day.world.actors.aunt.phase
	var edges=c.five_day.window.edges
	if edges.flying and edges.is_visible_in_tree() and edges.loose.is_visible_in_tree():
		shower=shower or edges.fall.any(func(t):return t.pack.position.y>t.to.y+.08)
	elif edges.is_visible_in_tree() and edges.loose.is_visible_in_tree():
		settled=edges.fall.all(func(t):return t.pack.position.is_equal_approx(t.to) and absf(t.to.z)<1.)
	if is_instance_valid(aunt):
		if phase in ["crouched","rising"] and not windowsill:
			windowsill=aunt.avatar.skeleton
			windowsill.skeleton_updated.connect(against_glass)
		if phase=="crouched" and day.world.window.elapsed>.31 and p.camera.global_position.distance_to(aunt.global_position)<2.72: photo("below")
		if phase=="rising":
			if day.world.window.elapsed>.52: photo("tilt")
			origin=aunt.global_position
			if day.world.window.elapsed>.28: photo("rise")
		if phase=="leaving" and origin.is_finite():
			var delta=aunt.global_position-origin
			first_step=maxf(first_step,delta.x)
			distance=maxf(distance,delta.length())
		if phase=="left": left=true
	var kit=day.world.get("emergency_boards",{})
	if kit.get("mode")=="installed":
		photo("sealed")
		bend=maxf(bend,-stack.joiner.skin.position.z)
		return
	if kit.get("mode")!="held" or p.inventory.equipped!="window_boards" or not stack.bundle.visible: return
	if not eye:
		eye=p.equipment.rig
		eye.skeleton_updated.connect(contact)
	var progress=stack.rows_in_place(kit)
	if progress<=0.: photo("carry")
	elif progress>1.28 and progress<1.62: photo("push")
	elif progress>3.5 and progress<3.88: photo("seat")
	elif progress>5.05: photo("last")

func solid(slab: Mesh) -> bool:
	var tris=slab.get_faces()
	var edges={}
	for i in range(0,tris.size(),3):
		for edge in 3:
			var a=tris[i+edge]
			var b=tris[i+(edge+1)%3]
			if not edges.has(a): edges[a]=[]
			edges[a].append(b)
	for a in edges:
		for b in edges[a]:
			if edges[a].count(b)!=1 or not edges.has(b) or not edges[b].has(a): return false
	return tris.size()==52*3

# If either end is buried in the wall, only the studs will be visible.
# Cast before anybody moves to the cabinet, while the reveal is empty.
func measure_jamb():
	var space=p.get_world_3d().direct_space_state
	for sign_x in [-1,1]:
		var at=stack.installed[2]*Vector3(sign_x*(stack.length/2.-.026),0.,0.)
		var q=PhysicsRayQueryParameters3D.create(at-Vector3.RIGHT*.50,at+Vector3.RIGHT*.40,1)
		var hit=space.intersect_ray(q)
		var gap=hit.position.x-at.x if hit else INF
		check(gap>=stack.TOP and gap<=.030,"end clip reaches the plaster, board stays outside: "+str(sign_x))

func d1_emergency_boards() -> bool:
	if stack.state().mode!="cabinet": return await super.d1_emergency_boards()
	var point=c.targets.five_side_window
	await aim(point)
	await step(8)
	if not check(c.aim()=="five_side_window" and c.handbook.destination()==stack.KEY,"broken window routes to the only kit"): return false
	var route=c.handbook.navigation_destination()
	if not check(route.title=="玄关柜" and route.goal.distance_to(stack.target.get_parent().to_global(stack.pickup_at))<.005,"guide to cabinet approach, not through its back"): return false
	if not check(not c.interaction_indicator.visible and not " E " in c.prompt.text,"looking at empty window suggests no impossible hold"): return false
	key(KEY_E); await step(12)
	if not check(c.five_day.local_hold=="" and not c.public.five_day.holds.has("board"),"empty hand sends no hold"): return false
	key(KEY_E,false)
	await step(6)
	await capture_endpoint("need-board")
	if not await super.d1_emergency_boards(): return false
	if not check(c.handbook.destination()=="five_side_window","new destination after physical pickup"): return false
	if "--recover-kit" in OS.get_cmdline_user_args():
		key(KEY_G); key(KEY_G,false); await step(35)
		if not check(stack.state().mode=="ground" and c.handbook.destination()==stack.KEY and c.handbook.navigation_destination().title=="应急板","lost bundle is the next waypoint"): return false
		if not check(p.inventory.equipped!="window_boards" and not p.inventory.available("window_boards",p),"dropping the kit clears physical selection"): return false
		await capture_endpoint("recover-board")
		if not await super.d1_emergency_boards(): return false
	return true

func route():
	if not check(current_endpoint()=="D1-03","intact day one save at visitor"): return
	stack=c.five_day.window.emergency
	measure_jamb()
	var dock=c.map.get_node("Buildings/HouseA/Gameplay/Dock/RelayMount")
	var upstairs=c.spiderbot.relay_node("duct_relay")
	check(dock.global_position.distance_to(upstairs.global_position)<.003,"upper relay follows the moved dock instead of hovering in the bathroom")
	var curb=c.spiderbot.relay_node("landing_relay").get_node("Junction")
	var ground=curb.global_transform*curb.get_aabb()
	var hit=c.map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(curb.global_position,curb.global_position-Vector3.UP*.43,1))
	check(not hit.is_empty() and absf(hit.position.y-ground.position.y)<.006,"the outside relay's shoe sits on the actual paving")
	var bay=c.five_day.window
	check(not bay.edges.visible and not bay.shards.visible and bay.pane.visible and bay.collision.collision_layer==1,"intact window has no loose or hanging fragments")
	check(solid(stack.joiner.closed),"no exposed edges even from below")
	for board in stack.bundle.get_children(): ids.append(board.get_instance_id())
	c.game.sound.child_entered_tree.connect(listen)
	for child in c.game.sound.get_children(): listen(child)
	process_frame.connect(frame)
	await super.route()
	for i in 460:
		await process_frame
		if left and sounds.size()>=7 and stack.vibration_at<0.: break
	process_frame.disconnect(frame)
	if is_instance_valid(windowsill): windowsill.skeleton_updated.disconnect(against_glass)
	guest_results()
	if is_instance_valid(eye): eye.skeleton_updated.disconnect(contact)
	if is_instance_valid(bind_sound): bind_sound.cue_played.disconnect(beat)
	c.game.sound.child_entered_tree.disconnect(listen)
	var mode=c.public.five_day.world.emergency_boards.mode
	check(current_endpoint()=="D1-04" and mode=="installed","one continuous boarding completed")
	check(first_step>.35 and distance>8. and left,"she backs out and crosses the pavement instead of running on the sill")
	check(ids.size()==6 and stack.bundle.get_child_count()==6,"one finite set")
	for i in 6:
		var board=stack.bundle.get_child(i)
		check(ids[i]==board.get_instance_id() and board.global_transform.is_equal_approx(stack.installed[i]) and board.get_node("FrameFasteners").visible,"same plank fully seated: "+str(i))
	check(flat_rows.size()==6 and skin_samples>=10 and palm_gap<.015 and below<.012 and off_center<.026,"live palms touch the wood before release")
	check(sounds==["slat_catch","slat_catch","slat_catch","slat_catch","slat_catch","slat_catch","slat_reply"],"six fasteners followed by one unanswered knock")
	if at_frame.size()==7:
		check(at_frame[6]-at_frame[5]>=.56 and at_frame[6]-at_frame[5]<.86 and outside[6].x>stack.installed[2].origin.x+.20,"seventh knock comes later, outside")
	check(bend>.006 and absf(stack.joiner.skin.position.z)<.00001,"the middle board springs in and settles")
	var height=0.
	for data in bay.edges.fall:
		var pos=bay.edges.to_global(data.to)
		var floor_hit=c.map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.055,pos-Vector3.UP*.1,1))
		height=maxf(height,absf(pos.y-floor_hit.position.y) if not floor_hit.is_empty() else INF)
	print("GLASS_FOOT loose_mm=",height*1000.," moving=",shower," landed=",settled)
	check(height<.004,"all scatter patches on the floor under the actual pane")
	check(shower and settled and not bay.pane.visible and not bay.collision.collision_layer,"one shower and a settled scatter below the loss, never an invisible wall")
	check(bay.edges.impact.distance_to(c.map.to_global(bay.frame_bounds.get_center()))<.55,"shattering is audible at the strike, not the map origin")
	print("FASTENERS ",slat_hud)
	check(slat_hud.size()>=4,"the six-piece window cue follows real boards without covering the pushing hand")
	print("WORK_SLEEVES samples=",coverage," seam_mm=",slip_at_seam*1000.)
	check(coverage>3 and slip_at_seam<.003,"both sleeves follow the original moving wrist bones")
	print("WINDOW_TEST visitors=",first_step,",",distance,",",left," palm=",palm_gap," center=",off_center," support=",below," rows=",flat_rows.keys()," samples=",skin_samples," impacts=",sounds," at=",at_frame," flex=",bend)

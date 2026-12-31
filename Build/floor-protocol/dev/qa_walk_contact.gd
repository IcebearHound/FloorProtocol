extends "res://dev/qa_hallway_hud.gd"
## Capture normal play with the moving fittings. Keep image encoding and
## skin evaluation outside both the short pulse and the cancellation.
const Surface=preload("res://scripts/campaign/five_day_evacuation_hands.gd")
const Command=preload("res://scripts/field_prompt.gd")
var takes=[]
var latch_reply=""
var cabinet_only="--cabinet-only" in OS.get_cmdline_user_args()

func drill():
	if c.panel.visible: c.close_panel()
	c.actions.finish()
	if "--bath-only" in OS.get_cmdline_user_args():
		await bath_cycle()
		for take in takes: verify(take)
		return
	var rig=c.wardrobe.cabinets.rig("cabinet_housea_side")
	var arm=p.arm_motion
	if not cabinet_only: await try_lock(arm)
	if not await phone_pull(rig,arm): return
	for take in takes: verify(take)
	takes.clear()
	await opposite_faces(rig,arm)
	for take in takes: verify(take)
	if not cabinet_only:
		takes.clear()
		await bath_cycle()
		for take in takes: verify(take)

# Same inside view for E in both directions. The hinge is on the right;
# after opening, the ray still hits the jamb, not the distant lever.
func bath_cycle():
	var key="bath_door"
	var pivot=c.door_pivot(key)
	if not check(is_instance_valid(pivot) and pivot.has_node("ReturnSpring") and not c.model.flag(key+"_open"),"bathroom starts shut"): return
	var spindle=pivot.get_node("ReturnSpring")
	var arm=p.arm_motion
	c.equip_owned_item(p.peer_id,"none")
	await aim_at(spindle.to_global(Vector3(-.37,-1.006,-.91)),key)
	for opening in [true,false]:
		var label="room-bath-open" if opening else "room-bath-close"
		if not check(c.aim()==key and c.model.flag(key+"_open")!=opening,"same ray ready: "+label): return
		await inspect(spindle,label)
		await create_timer(.45).timeout
		check(c.model.flag(key+"_open")==opening and (absf(pivot.rotation.y)>1.45 if opening else absf(pivot.rotation.y)<.002),"leaf reaches its physical stop: "+label)
		check(arm.contact.age<0. and not arm.driver_hand.visible() and not arm.driver_hand.tailored and is_instance_valid(arm.driver_hand.mesh) and arm.driver_hand.mesh.skin==arm.driver_hand.regular_skin,"working hand released and regular sleeve restored: "+label)
		check(arm.driver_hand.finish.get_shader_parameter("lever_projection")==Vector4.ZERO,"retire the working lens with the sleeve: "+label)
	# Reverse during the loaded push without waiting for either end stop.
	await tap(KEY_E)
	for i in 180:
		if absf(pivot.rotation.y)>.08: break
		await process_frame
	if not check(c.aim()==key and arm.driver_hand.visible() and arm.driver_hand.curl>.94,"same handle still loaded at reversal"): return
	var before=arm.driver_hand.model.global_position
	await tap(KEY_E)
	check(not c.model.flag(key+"_open") and arm.driver_hand.visible() and arm.driver_hand.curl>.94 and arm.driver_hand.model.global_position.distance_to(before)<.16,"turn the loaded hand around without restarting from below the lens")
	await create_timer(.92).timeout
	check(absf(pivot.rotation.y)<.002 and arm.contact.age<0. and not arm.driver_hand.visible(),"reverse swing settles with no stale reach")

func try_lock(arm):
	var inside=c.Layout.home_point(c,"EntryInside","HouseA")
	var latch=c.door_pivot("home_door").get_node("Latch")
	c.equip_owned_item(p.peer_id,"none")
	await aim_at(inside,"home_door")
	check(latch_keys_visible(),"show the bolt and peephole before reaching")
	await inspect(latch.grip,"bolt")
	latch_reply=c.notice.text
	check(latch.short_press and not c.model.flag("home_door_open"),"fingers follow a blocked latch without admitting anyone")
	await create_timer(.48).timeout
	check(arm.contact.age<0. and not arm.hand.visible() and not arm.driver_hand.visible(),"both sleeves retired")
	check(latch_keys_visible(),"bolt and peephole return with the hand at rest")

func phone_pull(rig,arm) -> bool:
	c.equip_owned_item(p.peer_id,"phone")
	await aim_at(rig.exit_position()+rig.global_basis*Vector3(.50,0,.15),"cabinet_housea_side")
	if not check(c.aim()=="cabinet_housea_side" and p.held_item.shows("phone"),"service door, right hand occupied"): return false
	check(c.icon_hints.is_visible_in_tree() and "[ E ] 检修柜" in c.prompt.text,"show the cabinet key before reaching")
	check(cabinet_key_visible(),"the live cabinet E chip is on screen before reaching")
	if not cabinet_only:
		var row=c.field_calm.lanes.feedback
		check(c.notice_kind==c.actions.LATCH_NOTICE+"home_door" and c.notice_time>0. and not latch_reply.is_empty() and row.is_visible_in_tree() and row.signature==latch_reply,"looking away and taking out the phone keep the latch reply readable")
	await inspect(rig.get_node("RightDoor"),"cabinet")
	check(arm.contact.left and arm.hand.visible() and arm.item_models.phone.visible,"left turns the knob while the right still holds the handset")
	if cabinet_only:
		# Natural withdrawal with the phone still in hand. The full route
		# deliberately interrupts this same gesture on the release frame.
		await create_timer(.67).timeout
		check(arm.contact.age<0. and not arm.driver_hand.visible() and not arm.driver_hand.tailored and arm.hand.visible() and arm.item_models.phone.visible and rig.opening>.92,"left sleeve fully retired without stowing the right phone")
		c.equip_owned_item(p.peer_id,"none")
		return true
	c.equip_owned_item(p.peer_id,"none")
	await process_frame
	await process_frame
	check(arm.contact.age<0. and not arm.driver_hand.visible(),"changing equipment cancels the reach, not the cabinet motor")
	var key=c.aim()
	var visible_key=cabinet_key_visible()
	print("WALK_CANCEL aim=",key," hud=",c.aim_key," prompt=",c.prompt.text," chip=",visible_key," opening=",rig.opening," yaw=",rig.get_node("RightDoor").rotation.y," layer=",rig.get_node("Interaction").collision_layer)
	check(c.icon_hints.is_visible_in_tree() and "[ E ] 检修柜" in c.prompt.text,"cancellation restores the key before the motor stops")
	check(visible_key and key==rig.key and c.aim_key==key and not rig.reached_opening(1.),"visible E still targets the moving service door after stowing the phone")
	var cancelled=root.get_texture().get_image() if DisplayServer.get_name()!="headless" else null
	await create_timer(.67).timeout
	check(rig.opening>.92,"cabinet completes independently")
	check(rig.reached_opening(1.) and rig.get_node("Interaction").collision_layer==0,"physical stop frees the ray to the cabinet interior")
	if cancelled: check(cancelled.save_png(dir.path_join("walk-cabinet-cancel.png"))==OK,"normal lens: walk-cabinet-cancel")
	c._door_cue("home_door",c.session_clock_epoch-1,p.peer_id)
	c._door_cue("home_door",c.session_clock_epoch,p.peer_id+1)
	c._door_cue("garage_front",c.session_clock_epoch,0,false,true)
	check(arm.contact.age<0.,"a stale cue or a teammate's door cannot take either hand")
	return true

func cabinet_key_visible() -> bool:
	for chip in c.icon_hints.get_children():
		if not chip is Command or chip.binding!="E" or chip.text!="检修柜": continue
		if chip.unavailable or not chip.is_visible_in_tree(): continue
		var box=chip.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,chip.size)
		if box.has_area() and root.get_visible_rect().encloses(box): return true
	return false

func opposite_faces(rig,arm):
	# Start from the previous accepted open cabinet. Re-close it before
	# crossing to the side with the desk phone in the right of the frame.
	c.request("cabinet","toggle","cabinet_housea_side")
	await create_timer(.81).timeout
	if not check(rig.opening<.01,"service door closed for the empty-hand pull"): return
	var hinge=rig.get_node("RightDoor")
	var side=rig.exit_position()+rig.global_basis*Vector3(-.41,0,.19)
	await aim_at(side,"cabinet_housea_side")
	if not check(c.aim()=="cabinet_housea_side" and p.inventory.equipped=="none","landline angle, no handheld item"): return
	await inspect(hinge,"landline")
	await create_timer(.43).timeout
	check(arm.contact.age<0. and not arm.driver_hand.visible() and not arm.hand.visible() and rig.opening>.92,"withdraw completely while the louvres keep swinging")
	if cabinet_only: return
	var key="bedroom_door"
	var pivot=c.door_pivot(key)
	if not check(is_instance_valid(pivot) and pivot.has_node("ReturnSpring"),"indoor porcelain spindle"): return
	var spring=pivot.get_node("ReturnSpring")
	var shut=spring.global_transform
	for face in [1.,-1.]:
		if c.model.flag(key+"_open"):
			c.door_action(p.peer_id,key)
			await create_timer(.86).timeout
		var at=shut*Vector3(-.17,-1.006,face*.76)
		await aim_at(at,key)
		if not check(not c.model.flag(key+"_open") and c.aim()==key,"approach the shut room leaf from "+str(face)): return
		await inspect(spring,"room-front" if face>0. else "room-back")
		await create_timer(.52).timeout
		check(c.model.flag(key+"_open") and pivot.rotation.y*face>0. and arm.contact.age<0. and not arm.driver_hand.visible(),"opposite swing, same retired left hand: "+str(face))

func latch_keys_visible() -> bool:
	var strip=c.icon_hints
	return strip.is_visible_in_tree() and is_instance_valid(strip.door_chip) and strip.door_chip.motion=="bolt" and strip.get_child_count()==2 and strip.get_child(1).get("motion")=="iris"

func inspect(expected: Node3D,label: String):
	var take={"label":label,"part":expected,"frames":{},"base":expected.global_basis,
		"ages":[],"worst":0.,"late":"","binds":[],"names":[]}
	if label.begins_with("room-"):
		take["hinge"]=expected.get_parent().rotation.y
		take["closing"]=label=="room-bath-close"
		take["continuous"]=true
	takes.append(take)
	var record=observe.bind(take)
	RenderingServer.frame_post_draw.connect(record)
	await tap(KEY_E)
	var last="withdraw" if label=="landline" or (cabinet_only and label=="cabinet") else "release"
	if take.has("hinge"): last="withdraw"
	for i in 300:
		if p.arm_motion.contact.age<0. or take.frames.has(last): break
		await process_frame
	RenderingServer.frame_post_draw.disconnect(record)
	check(take.frames.has("grip"),"contact window: "+label)

# Read the palette that was actually submitted to the renderer, not just
# the current CPU pose. Check the extremities and both sleeve segments on
# *every* draw (including the first); retain the full loaded palettes.
func submitted(take: Dictionary,palm,t: float,loaded: bool) -> Array:
	var mesh: MeshInstance3D=palm.mesh
	if take.binds.is_empty():
		for i in mesh.skin.get_bind_count():
			var bone=mesh.skin.get_bind_bone(i)
			if bone<0: bone=palm.rig.find_bone(mesh.skin.get_bind_name(i))
			take.binds.append(bone)
			take.names.append(str(palm.rig.get_bone_name(bone)))
	var rid=RID()
	if DisplayServer.get_name()!="headless":
		var ref=mesh.get_skin_reference()
		if ref: rid=ref.get_skeleton()
		if not rid.is_valid() or RenderingServer.skeleton_get_bone_count(rid)!=take.binds.size():
			take.worst=INF; take.late="missing palette at "+str(t)
			return []
	var palette=[]
	for i in take.binds.size():
		if not loaded and take.names[i] not in ["Wrist","Forearm","UpperSleeve","IndexTip","ThumbTip"]: continue
		var expected=palm.rig.get_bone_global_pose(take.binds[i])*mesh.skin.get_bind_pose(i)
		var actual=RenderingServer.skeleton_bone_get_transform(rid,i) if rid.is_valid() else expected
		if loaded: palette.append(actual)
		var error=actual.origin.distance_to(expected.origin)
		for j in 3:
			error=maxf(error,.3*actual.basis[j].distance_to(expected.basis[j]))
		if error>take.worst:
			take.worst=error
			take.late=take.names[i]+" at "+str(t)
	return palette

func observe(take: Dictionary):
	var arm=p.arm_motion
	var action=arm.contact
	var t=action.age
	if action.part!=take.part or t<=0.: return
	take.ages.append(t)
	var phase=""
	if take.has("hinge"):
		var moved=absf(take.part.get_parent().rotation.y-take.hinge)
		var released=t-action.fitting.release_at
		if t>=.065 and t<.14: phase="reach"
		elif t>=.194 and moved<.048: phase="grip"
		elif moved>.13 and released<0.:
			phase="through" if take.closing and moved>.84 else "drive"
		elif released>=.085 and released<.16: phase="release"
		elif released>=.18: phase="withdraw"
		if t>=.194 and released<0.:
			take.continuous=take.continuous and arm.driver_hand.visible() and arm.driver_hand.curl>.94 and arm.driver_error<.003
	elif t>=.042 and t<.084: phase="reach"
	elif t>=.105 and t<.15: phase="grip"
	elif t>=.15 and t<.194: phase="drive"
	elif t>=.26 and t<.34: phase="release"
	if take.label=="landline" and take.frames.has("release"):
		if not take.frames.has("half") and absf(take.part.rotation.y)>=.77: phase="half"
		elif t>=.37: phase="withdraw"
	elif cabinet_only and take.label=="cabinet" and t>=.37: phase="withdraw"
	var palm=arm.driver_hand if action.left else arm.hand
	var loaded=phase in ["grip","drive","through"] and not take.frames.has(phase)
	var palette=submitted(take,palm,t,loaded)
	if phase.is_empty() or take.frames.has(phase) or (loaded and palette.is_empty()): return
	var label=take.label
	var frame={"age":t,"curl":palm.curl,"pose":take.part.global_transform}
	if take.has("hinge"): frame["yaw"]=take.part.get_parent().rotation.y
	if label=="cabinet":
		frame["phone"]=arm.hand.visible() and arm.item_models.phone.visible
		if not cabinet_only:
			var row=c.field_calm.lanes.feedback
			frame["old_latch"]=c.notice_kind==c.actions.LATCH_NOTICE+"home_door" or c.notice.text==latch_reply or (row.is_visible_in_tree() and row.signature==latch_reply)
	take.frames[phase]=frame
	if DisplayServer.get_name()!="headless": frame["photo"]=root.get_texture().get_image()
	# Undo both camera projections independently of the fitter.
	var mesh=palm.mesh
	var lens=arm.view_camera
	var ratio=lens.get_camera_projection().y.y/p.camera.get_camera_projection().y.y
	var unproject=Transform3D(Basis.from_scale(Vector3(ratio,ratio,1.)),Vector3.ZERO)
	var local=frame.pose.affine_inverse()*p.camera.get_camera_transform()*unproject*lens.get_camera_transform().affine_inverse()*mesh.global_transform
	frame["eye"]=p.camera.get_camera_transform().affine_inverse()*frame.pose
	frame["projection"]=p.camera.get_camera_projection()
	var wrist=local*palm.rig.get_bone_global_pose(palm.wrist)
	var normal=wrist.basis.z.normalized()
	var towards=(frame.eye.affine_inverse().origin-wrist.origin).normalized()
	frame["wrist"]=wrist
	frame["fore"]=local*palm.rig.get_bone_global_pose(palm.forearm)
	frame["upper"]=local*palm.rig.get_bone_global_pose(palm.sleeve)
	frame["back"]=normal.dot(towards)
	frame["left"]=action.left and palm==arm.driver_hand and palm.visible() and local.basis.determinant()<0.
	frame["empty"]=not arm.hand.visible()
	if label=="landline":
		frame["opening"]=take.part.get_parent().opening
		frame["cap_eye"]=frame.eye*action.center
		frame["yaw"]=take.part.rotation.y
		frame["cloth"]=palm.finish.get_shader_parameter("jacket")
		frame["matches"]=frame.cloth==arm.hand.finish.get_shader_parameter("jacket")
	if not loaded: return
	frame["skin"]=palette.map(func(bind): return local*bind)
	frame["names"]=take.names
	take["mesh"]=mesh.mesh
	if DisplayServer.get_name()!="headless": frame["overlay"]=arm.viewport.get_texture().get_image()
	if phase!="grip": return
	var actual=arm.view_camera.unproject_position(palm.model.global_position)/Vector2(arm.viewport.size)
	var target=p.camera.unproject_position(take.part.to_global(action.center))/p.camera.get_viewport().get_visible_rect().size
	var gap=arm.driver_error if action.left else arm.grip_error
	print("WALK_CONTACT ",label," left=",action.left," wrist_m=",gap," projection=",actual.distance_to(target))
	var grip="Fitting/Lever" if label=="bolt" else "Fitting/Knob"
	if label.begins_with("room-"): grip="Fitting/Round"
	check(palm.visible() and palm.clip==grip and palm.curl>.94 and gap<.003,"closed fingers and fitted wrist: "+label)
	check(actual.distance_to(target)<.024,"projected bore follows the moving fitting: "+label)
	if label in ["bolt","cabinet","landline"]:
		check(c.icon_hints.use_chips and not c.icon_hints.visible and not c.prompt.visible and "[ E ]" in c.prompt.text,"only the rendered strip yields to the hand: "+label)
	if label=="bolt":
		var feedback=c.field_calm.lanes.feedback
		check(feedback.is_visible_in_tree() and "周师傅" in feedback.signature,"blocked latch still explains how to arrange the visit")
	elif label=="cabinet":
		check(action.left and arm.hand.visible() and arm.item_models.phone.visible,"the opposite hand keeps the actual phone during the pull")

# Survey the knob cap or the lever mesh itself. Never take the contact
# centre, dimensions or finger pads from WalkContact.
func geometry(take: Dictionary) -> Dictionary:
	if take.label.begins_with("room-"): return porcelain(take)
	var knob=take.label in ["cabinet","landline"]
	var node=take.part.get_node("Louvres" if knob else "Inside") as MeshInstance3D
	var bounds=node.transform*node.get_aabb()
	var faces=node.mesh.get_faces()
	var patch=PackedVector3Array()
	for i in range(0,faces.size(),3):
		var a=node.transform*faces[i]
		var b=node.transform*faces[i+1]
		var d=node.transform*faces[i+2]
		if knob and minf(a.z,minf(b.z,d.z))<bounds.end.z-.0201: continue
		if (b-a).cross(d-a).length_squared()<1e-18: continue
		patch.append(a); patch.append(b); patch.append(d)
	if not check(not patch.is_empty(),"live metal triangles: "+take.label): return {}
	var box=AABB(patch[0],Vector3.ZERO)
	for v in patch: box=box.expand(v)
	var at=box.get_center()
	if not knob: at.x=.084
	check(absf(box.size.x-(.056 if knob else .142))<.001 and absf(box.size.z-(.020 if knob else .024))<.001,"actual cap or grip contour: "+take.label)
	return {"knob":knob,"at":at,"faces":patch}

# The moulded ceramic grip has both an ivory taper and brass collars.
# Take its actual triangles from the chosen side of the moving spring.
func porcelain(take: Dictionary) -> Dictionary:
	var side=1. if take.label=="room-front" else -1.
	var patch=PackedVector3Array()
	var faces=take.part.mesh.get_faces()
	for i in range(0,faces.size(),3):
		var a=faces[i]
		var b=faces[i+1]
		var d=faces[i+2]
		if minf(side*a.z,minf(side*b.z,side*d.z))<.066 or maxf(a.x,maxf(b.x,d.x))>-.026: continue
		if (b-a).cross(d-a).length_squared()<1e-18: continue
		patch.append(a); patch.append(b); patch.append(d)
	if not check(not patch.is_empty(),"turned metal and ceramic: "+take.label): return {}
	var box=AABB(patch[0],Vector3.ZERO)
	for v in patch: box=box.expand(v)
	var at=box.get_center()
	at.x=-.082
	check(absf(at.z-side*.08486)<.0005 and absf(box.position.x+.143)<.0005 and absf(box.size.y-.032)<.0005,"measured lever axis, tip and collars: "+take.label)
	return {"knob":false,"round":true,"at":at,"faces":patch}

func porcelain_radius(x: float) -> float:
	# Outer profile, including both roll beads. Distances to triangles
	# below still use the full lathe mesh, not a surrogate cylinder.
	const profile=[Vector2(33,16),Vector2(35,14),Vector2(36.8,13.6),Vector2(38,16),Vector2(40,16),Vector2(41,14),Vector2(45,12),Vector2(60,12),Vector2(112,15),Vector2(116.8,15.4),Vector2(118,16),Vector2(120,16),Vector2(121,15.7),Vector2(122.8,15.7),Vector2(124,16),Vector2(126,16),Vector2(127,15),Vector2(138,15),Vector2(143,12)]
	for i in range(1,profile.size()):
		if x<=profile[i].x:
			var a=profile[i-1]
			var b=profile[i]
			return lerpf(a.y,b.y,clampf((x-a.x)/(b.x-a.x),0.,1.))*.001
	return .012

func verify(take: Dictionary):
	var label=take.label
	var frames=take.frames
	print("WALK_UPLOAD ",label," peak_mm=",take.worst*1000.," bone=",take.late," ages=",take.ages)
	check(not take.ages.is_empty() and take.ages.front()<=1./30.+.00001,"first draw starts on the approach: "+label)
	if DisplayServer.get_name()!="headless":
		check(not take.ages.is_empty() and take.worst<.0001,"first reach through return: displayed skin matches this frame's grip and sleeve: "+label)
	for phase in frames:
		var name="walk-"+label+("" if phase=="grip" else "-"+phase)
		if frames[phase].has("photo"):
			check(frames[phase].photo.save_png(dir.path_join(name+".png"))==OK,"normal lens: "+name)
		if frames[phase].has("overlay"):
			check(frames[phase].overlay.save_png(dir.path_join(name+"-skin.png"))==OK,"actual hand layer: "+name)
	# A missing phase must still fail below, but keep the measurements for
	# the other loaded images so the missing frame cannot mask a second bug.
	if take.has("mesh"):
		var hardware=geometry(take)
		if not hardware.is_empty():
			var data=take.mesh.surface_get_arrays(0)
			for phase in ["grip","drive","through"]:
				if not frames.has(phase): continue
				check_sleeve(data,frames[phase],label+" "+phase)
				verify_skin(data,frames[phase],hardware,label+" "+phase)
	var count=6 if label=="landline" else (5 if cabinet_only and label=="cabinet" else 4)
	if take.has("hinge"): count=6 if take.closing else 5
	if not check(frames.size()==count and frames.has_all(["reach","grip","drive","release"]),"reach, grip, drive and open before retreat: "+label): return
	if label=="cabinet":
		if cabinet_only:
			check(frames.has("withdraw") and frames.values().all(func(f): return f.phone),"right phone remains visible through the left sleeve's return")
		else: check(not frames.values().any(func(frame): return frame.old_latch),"the door refusal is gone from reach through cabinet release")
	check(frames.values().all(func(f): return f.left),"one reflected left rig at every phase: "+label)
	check(frames.grip.back>.12 and frames.drive.back>.12 and frames.release.back>.0,"back of left hand stays towards the operator: "+label)
	if label!="cabinet": check(frames.values().all(func(f): return f.empty),"right hand remains empty: "+label)
	if label=="landline" and check(frames.has_all(["half","withdraw"]),"empty-hand half swing and recovery"):
		var middle=frames.half
		var last=frames.withdraw
		var loaded=frames.drive
		var middle_eye=middle.eye*middle.wrist.origin
		var last_eye=last.eye*last.wrist.origin
		print("WALK_LANDLINE fraction=",middle.opening," deg=",rad_to_deg(middle.yaw)," age=",middle.age," wrist=",middle_eye," returned=",last_eye," back=",middle.back,"/",last.back," cloth=",middle.cloth)
		check(frames.values().all(func(f): return f.matches),"the left sleeve uses the player's current jacket throughout")
		check(middle.opening>=.42 and middle.opening<.68 and middle.curl<.24 and middle.back>0. and last.back>0.,"release the visible rim without flipping at half travel")
		check(middle.cap_eye.x>loaded.cap_eye.x and last_eye.y<middle_eye.y-.095 and last_eye.z>middle_eye.z+.14,"right-moving knob, then the left wrist drops and comes home")
	var moved=frames.grip
	if take.has("hinge"):
		moved=frames.drive
		check(take.continuous and frames.has("withdraw") and absf(frames.grip.yaw-take.hinge)<.048,"close on the spindle before the swing and keep contact through the arc: "+label)
		if take.closing:
			check(frames.has("through") and absf(frames.through.yaw)<absf(frames.drive.yaw) and frames.through.curl>.94,"pull the same lever through the middle of the closing arc")
		else:
			check(absf(frames.drive.yaw)>absf(frames.grip.yaw)+.07,"push the lever away: "+label)
	var motion=take.base.get_rotation_quaternion().angle_to(moved.pose.basis.get_rotation_quaternion())
	print("WALK_PHASE ",label," times=",frames.values().map(func(f): return f.age)," curl=",frames.values().map(func(f): return f.curl)," rotation=",motion)
	check(frames.reach.curl<.8 and frames.drive.curl>.94 and frames.release.curl<.24 and motion>.03,"pre-open, load the moving part, then release: "+label)

# The axes are taken from the deformed forearm in this exact frame.
# Measure actual skin and cloth widths, not costume or bone scale flags.
func check_sleeve(data: Array,frame: Dictionary,label: String):
	var vertices=data[Mesh.ARRAY_VERTEX]
	var joints=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var stride=int(joints.size()/vertices.size())
	var wrist=frame.wrist.origin
	var axis=frame.fore.basis.orthonormalized()
	var spans=[null,null,null,null]
	var upper_reach=0.
	var end=-INF
	for i in vertices.size():
		if vertices[i].y>-.004: continue
		var point=Vector3.ZERO
		for j in stride:
			var k=i*stride+j
			if weights[k]>.00001: point+=(frame.skin[joints[k]]*vertices[i])*weights[k]
		var rel=axis.transposed()*(wrist-point)
		var band=-1
		if rel.y>.015 and rel.y<.034: band=0
		elif rel.y>.052 and rel.y<.084: band=1
		elif rel.y>.160 and rel.y<.212: band=2
		elif rel.y>.251 and rel.y<.301:
			band=3
			# How far past the elbow did the sampled cloth start in bind pose?
			upper_reach=maxf(upper_reach,-vertices[i].y-.268)
		if band>=0: spans[band]=AABB(rel,Vector3.ZERO) if spans[band]==null else spans[band].expand(rel)
		if vertices[i].y<-.59:
			var eye=frame.eye*point
			end=maxf(end,eye.y-eye.z/frame.projection.y.y)
	if not check(not spans.has(null),"all four measured sleeve sections present: "+label): return
	var widths=spans.map(func(b): return minf(b.size.x,b.size.z)*1000.)
	var fore_mm=frame.fore.origin.distance_to(wrist)*1000.
	var bend=axis.y.angle_to(frame.wrist.basis.y)
	var fold=axis.y.angle_to(frame.upper.basis.y)
	print("WALK_SLEEVE ",label," wrist_cuff_fore_elbow_mm=",widths," fore_mm=",fore_mm," wrist_angle=",rad_to_deg(bend)," elbow_angle=",rad_to_deg(fold)," upper_in_band_mm=",upper_reach*1000.," back=",frame.back," hem_mm=",end*1000.)
	check(widths[0]>51. and widths[1]>73. and widths[2]>86. and widths[3]>92. and widths.max()<151.,"deformed wrist, folded cuff, sleeve and elbow have volume: "+label)
	if label.begins_with("room-"):
		check(widths[1]>96. and widths[2]>110. and widths[3]>118.,"full cuff and tapered jacket through the elbow: "+label)
	if label.begins_with("room-bath-close") and frame.has("overlay"):
		# A real 3D fold can still read as a rod when the segments project
		# onto the same line. Measure both axes in the normal lens.
		var joint=on_layer(frame,frame.fore.origin)
		var shoulder=on_layer(frame,frame.upper*(Vector3.DOWN*.12))
		var angle=rad_to_deg(absf((joint-on_layer(frame,wrist)).angle_to(shoulder-joint)))
		print("WALK_PULL ",label," wrist=",on_layer(frame,wrist)," elbow=",joint," screen_bend_deg=",angle)
		check(angle>19. and angle<85.,"visible elbow bend on the incoming arc: "+label)
	check(fore_mm>300. and fore_mm<361. and bend<.88 and end<0.,"bounded arm with its upper seam outside the view: "+label)

func verify_skin(data: Array,frame: Dictionary,hardware: Dictionary,label: String):
	var vertices=data[Mesh.ARRAY_VERTEX]
	var joints=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var stride=int(joints.size()/vertices.size())
	var pads={"Thumb":INF,"Index":INF,"Middle":INF}
	if not hardware.knob: pads.merge({"Ring":INF,"Little":INF})
	var points={}
	var metal={}
	var clearance=INF
	var back=INF
	for i in vertices.size():
		if data[Mesh.ARRAY_TEX_UV2][i].y>=.1875: continue
		var point=Vector3.ZERO
		var main=i*stride
		for j in stride:
			var k=i*stride+j
			if weights[k]>weights[main]: main=k
			if weights[k]>.00001: point+=(frame.skin[joints[k]]*vertices[i])*weights[k]
		var v=point-hardware.at
		var distance: float
		if hardware.knob:
			distance=maxf(Vector2(v.x,v.y).length()-.028,absf(v.z)-.010)
			back=minf(back,v.z+.0325)
		elif hardware.get("round",false):
			distance=maxf(Vector2(v.y,v.z).length()-porcelain_radius(-1000.*point.x),maxf(point.x+.033,-.143-point.x))
			back=minf(back,.051+signf(hardware.at.z)*v.z)
		else:
			var corner=Vector2(maxf(absf(v.y)-.0065,0.),maxf(absf(v.z)-.006,0.))
			distance=maxf(corner.length()-.006,maxf(-.004-point.x,point.x-.138))
			back=minf(back,.064-v.z)
		clearance=minf(clearance,distance)
		var bone=frame.names[joints[main]].trim_suffix("Roll")
		if not bone.ends_with("Tip") and (hardware.knob or not bone.ends_with("Mid")): continue
		var finger=bone.left(-3)
		if pads.has(finger) and distance<pads[finger]:
			pads[finger]=distance
			points[finger]=point
	if not check(pads.size()==points.size(),"all loaded finger surfaces present: "+label): return
	var opposed=true
	var thumb=points.Thumb-hardware.at
	check(thumb.x>.004 if hardware.knob else thumb.z*hardware.at.z>0.,"thumb on operator side of lever or right rim of pull: "+label)
	for key in pads:
		var v=points[key]-hardware.at
		if key!="Thumb":
			if hardware.knob: opposed=opposed and v.x*thumb.x<0.
			else: opposed=opposed and v.z*thumb.z<0.
		var gap=INF
		var faces=hardware.faces
		for i in range(0,faces.size(),3):
			var near=Surface.closest_triangle(points[key],faces[i],faces[i+1],faces[i+2])
			var separation=points[key].distance_to(near)
			if separation<gap:
				gap=separation
				metal[key]=near
		pads[key]=gap*1000.
	print("WALK_SKIN ",label," pads_mm=",pads," clearance_mm=",clearance*1000.," panel_mm=",back*1000.," opposed=",opposed)
	check(opposed and pads.values().max()<3.5 and clearance>-.0015 and back>0.,"opposed pads on the metal without penetrating it or the panel: "+label)
	if frame.has("overlay"):
		visible_metal(frame,hardware,label)
		check_pixels(frame,points,metal,label)
		check_contour(frame,label)

func on_layer(frame: Dictionary,point: Vector3) -> Vector2:
	var eye=frame.eye*point
	var clip=frame.projection*Vector4(eye.x,eye.y,eye.z,1.)
	return (Vector2(clip.x,-clip.y)*(.5/clip.w)+Vector2(.5,.5))*Vector2(frame.overlay.get_size())

# Find real coverage at the projected pad and its closest point on the
# hardware. Also check the opaque neighbourhood in the final composite;
# a correctly skinned but displaced or hidden viewport is not a contact.
func check_pixels(frame: Dictionary,points: Dictionary,metal: Dictionary,label: String):
	var image: Image=frame.overlay
	var photo: Image=frame.photo
	var size=Vector2(image.get_size())
	var scale=Vector2(photo.get_size())/size
	var pads={}
	var edges={}
	var matched=0
	var samples=0
	for key in points:
		var pad=on_layer(frame,points[key])
		var edge=on_layer(frame,metal[key])
		pads[key]=INF; edges[key]=INF
		var patch=Rect2i(Vector2i(pad)-Vector2i(8,8),Vector2i(17,17)).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
		for y in range(patch.position.y,patch.end.y):
			for x in range(patch.position.x,patch.end.x):
				var color=image.get_pixel(x,y)
				if color.a<.6: continue
				var at=Vector2(x+.5,y+.5)
				pads[key]=minf(pads[key],at.distance_to(pad))
				edges[key]=minf(edges[key],at.distance_to(edge))
				if color.a<.96 or at.distance_squared_to(pad)>25.: continue
				var out=photo.get_pixelv(Vector2i(at*scale))
				samples+=1
				if maxf(absf(color.r-out.r),maxf(absf(color.g-out.g),absf(color.b-out.b)))<.055: matched+=1
	print("WALK_INK ",label," pad_px=",pads," metal_px=",edges," composite=",matched,"/",samples)
	check(pads.values().max()<=2. and edges.values().max()<=.5+4.*size.y/900.,"opaque fingers reach the actual contour on screen: "+label)
	check(samples>=points.size()*12 and matched>=samples*.80,"the normal-lens photo contains the same fingers at the same pixels: "+label)

# Trace the contiguous opaque run from the wrist to the bottom row.
# A disconnected phone or a dark cabinet cannot supply a missing sleeve.
func check_contour(frame: Dictionary,label: String):
	var image: Image=frame.overlay
	var w=image.get_width()
	var h=image.get_height()
	var wrist=Vector2i(on_layer(frame,frame.wrist.origin))
	var left=wrist.x
	var right=wrist.x
	var end=-1
	var minimum=w
	var incoming=label.begins_with("room-bath-close")
	var spine=PackedVector2Array()
	if Rect2i(0,0,w,h).has_point(wrist):
		for y in range(wrist.y,h):
			var seed=(left+right)>>1
			if image.get_pixel(seed,y).a<.6:
				seed=left
				while seed<=right and image.get_pixel(seed,y).a<.6: seed+=1
				if seed>right: break
			left=seed; right=seed
			while left>0 and image.get_pixel(left-1,y).a>=.6: left-=1
			while right<w-1 and image.get_pixel(right+1,y).a>=.6: right+=1
			minimum=mini(minimum,right-left+1)
			if incoming: spine.append(Vector2((left+right+1)*.5,y+.5))
			end=y
	var fore=frame.wrist.origin.lerp(frame.fore.origin,.57)
	var center=on_layer(frame,fore)
	var across=(on_layer(frame,frame.fore.origin)-Vector2(wrist)).normalized().orthogonal()
	var width=0
	for side in [-1,1]:
		for i in range(0 if side<0 else 1,w):
			var pos=Vector2i(center+across*(side*i))
			if not Rect2i(0,0,w,h).has_point(pos) or image.get_pixelv(pos).a<.6: break
			width+=1
	var diameter=-2000.*width*(frame.eye*fore).z/(h*frame.projection.y.y)
	print("WALK_CONTOUR ",label," wrist_px=",wrist," last_row=",end," narrowest_px=",minimum," fore_px=",width," apparent_mm=",diameter)
	check(end==h-1 and minimum>=.015*h,"unbroken opaque sleeve from the wrist through the frame edge: "+label)
	check(diameter>82.,"actual rendered forearm has cloth volume: "+label)
	if incoming: check_pull_span(spine,Vector2(wrist),h,label)

# Measure the rendered proportions independently of the bone palette and
# the arm lens. The elbow is the largest outward turn of the opaque sleeve
# centreline, excluding the wrist and the bottom crop from the chord.
func check_pull_span(spine: PackedVector2Array,wrist: Vector2,h: int,label: String):
	var inset=roundi(.025*h)
	if not check(spine.size()>2*inset,"visible sleeve span for the return stroke: "+label): return
	var start=spine[inset]
	var axis=start.direction_to(spine[-1-inset])
	var elbow=start
	var offset=0.
	for i in range(inset,spine.size()-inset):
		var distance=axis.cross(spine[i]-start)
		if distance>offset:
			offset=distance
			elbow=spine[i]
	var fore=wrist.distance_to(elbow)
	var upper=elbow.distance_to(spine[-1])
	print("WALK_PULL_SPAN ",label," elbow_px=",elbow," fore_px=",fore," upper_px=",upper," turn_px=",offset)
	check(offset>.025*h and fore>.185*h and upper<2.15*fore,"the visible forearm carries the pull without a long straight upper sleeve: "+label)

# Sample the transparent hand layer at projected points on the real cap
# or sleeve. A well-aligned fist that hides the entire fitting still fails.
func visible_metal(frame: Dictionary,hardware: Dictionary,label: String):
	var image=frame.overlay
	var samples=0
	var clear=0
	for i in range(-12,13):
		for j in range(-4,5):
			var point=hardware.at
			if hardware.knob:
				var offset=Vector2(i*.002,j*.006)
				if offset.length()>.024: continue
				point+=Vector3(offset.x,offset.y,.010)
			elif hardware.get("round",false):
				point+=Vector3(.0044*i-.002,.0014*j,.013*signf(hardware.at.z))
			else:
				point+=Vector3(.005*i-.016,.0014*j,-.011)
			var pixel=on_layer(frame,point)
			if not Rect2(Vector2.ZERO,Vector2(image.get_size())).has_point(pixel): continue
			samples+=1
			if image.get_pixelv(Vector2i(pixel)).a<.2: clear+=1
	print("WALK_METAL ",label," visible=",clear,"/",samples)
	check(samples>80 and clear>=samples*.15,"the working hardware remains legible between the digits: "+label)

extends "res://dev/qa_hallway_hud.gd"
## Capture normal play with the moving fittings. Keep image encoding and
## skin evaluation outside both the short pulse and the cancellation.
const Surface=preload("res://scripts/campaign/five_day_evacuation_hands.gd")
var takes=[]
var latch_reply=""

func drill():
	if c.panel.visible: c.close_panel()
	c.actions.finish()
	var rig=c.wardrobe.cabinets.rig("cabinet_housea_side")
	var inside=c.Layout.home_point(c,"EntryInside","HouseA")
	var arm=p.arm_motion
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
	c.equip_owned_item(p.peer_id,"phone")
	await aim_at(rig.exit_position()+rig.global_basis*Vector3(.50,0,.15),"cabinet_housea_side")
	if not check(c.aim()=="cabinet_housea_side" and p.held_item.shows("phone"),"service door, right hand occupied"): return
	check(c.icon_hints.is_visible_in_tree() and "[ E ] 检修柜" in c.prompt.text,"show the cabinet key before reaching")
	var row=c.field_calm.lanes.feedback
	check(c.notice_kind==c.actions.LATCH_NOTICE+"home_door" and c.notice_time>0. and not latch_reply.is_empty() and row.is_visible_in_tree() and row.signature==latch_reply,"looking away and taking out the phone keep the latch reply readable")
	await inspect(rig.get_node("RightDoor"),"cabinet")
	check(arm.contact.left and arm.hand.visible() and arm.item_models.phone.visible,"left turns the knob while the right still holds the handset")
	c.equip_owned_item(p.peer_id,"none")
	await process_frame
	await process_frame
	check(arm.contact.age<0. and not arm.driver_hand.visible(),"changing equipment cancels the reach, not the cabinet motor")
	check(c.icon_hints.is_visible_in_tree() and "[ E ] 检修柜" in c.prompt.text,"cancellation restores the key before the motor stops")
	await create_timer(.67).timeout
	check(rig.opening>.92,"cabinet completes independently")
	c._door_cue("home_door",c.session_clock_epoch-1,p.peer_id)
	c._door_cue("home_door",c.session_clock_epoch,p.peer_id+1)
	check(arm.contact.age<0.,"a stale cue or a teammate's door cannot take either hand")
	for take in takes: verify(take)

func latch_keys_visible() -> bool:
	var strip=c.icon_hints
	return strip.is_visible_in_tree() and is_instance_valid(strip.door_chip) and strip.door_chip.motion=="bolt" and strip.get_child_count()==2 and strip.get_child(1).get("motion")=="iris"

func inspect(expected: Node3D,label: String):
	var take={"label":label,"part":expected,"frames":{},"base":expected.global_basis}
	takes.append(take)
	var record=observe.bind(take)
	RenderingServer.frame_post_draw.connect(record)
	await tap(KEY_E)
	for i in 90:
		if p.arm_motion.contact.age<0. or take.frames.has("release"): break
		await process_frame
	RenderingServer.frame_post_draw.disconnect(record)
	check(take.frames.has("grip"),"contact window: "+label)

func observe(take: Dictionary):
	var arm=p.arm_motion
	var action=arm.contact
	var t=action.age
	if action.part!=take.part or t<.042: return
	var phase=""
	if t<.084: phase="reach"
	elif t>=.105 and t<.15: phase="grip"
	elif t>=.15 and t<.194: phase="drive"
	elif t>=.26 and t<.34: phase="release"
	if phase.is_empty() or take.frames.has(phase): return
	var label=take.label
	var palm=arm.driver_hand if action.left else arm.hand
	var frame={"age":t,"curl":palm.curl,"pose":take.part.global_transform}
	if label=="cabinet":
		var row=c.field_calm.lanes.feedback
		frame["old_latch"]=c.notice_kind==c.actions.LATCH_NOTICE+"home_door" or c.notice.text==latch_reply or (row.is_visible_in_tree() and row.signature==latch_reply)
	take.frames[phase]=frame
	if DisplayServer.get_name()!="headless": frame["photo"]=root.get_texture().get_image()
	if phase=="reach" or phase=="release": return
	# Undo the two camera projections, not the fitter's stored pose. Freeze
	# all active skin matrices while this exact frame is on screen.
	var mesh=palm.mesh
	var lens=arm.view_camera
	var ratio=lens.get_camera_projection().y.y/p.camera.get_camera_projection().y.y
	var unproject=Transform3D(Basis.from_scale(Vector3(ratio,ratio,1.)),Vector3.ZERO)
	var local=frame.pose.affine_inverse()*p.camera.get_camera_transform()*unproject*lens.get_camera_transform().affine_inverse()*mesh.global_transform
	frame["skin"]=[]
	frame["names"]=[]
	for i in mesh.skin.get_bind_count():
		var bone=mesh.skin.get_bind_bone(i)
		if bone<0: bone=palm.rig.find_bone(mesh.skin.get_bind_name(i))
		frame.skin.append(local*palm.rig.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(i))
		frame.names.append(str(palm.rig.get_bone_name(bone)))
	take["mesh"]=mesh.mesh
	frame["eye"]=p.camera.get_camera_transform().affine_inverse()*frame.pose
	frame["projection"]=p.camera.get_camera_projection()
	if DisplayServer.get_name()!="headless": frame["overlay"]=arm.viewport.get_texture().get_image()
	if phase!="grip": return
	var actual=arm.view_camera.unproject_position(palm.model.global_position)/Vector2(arm.viewport.size)
	var target=p.camera.unproject_position(take.part.to_global(action.center))/p.camera.get_viewport().get_visible_rect().size
	var gap=arm.driver_error if action.left else arm.grip_error
	print("WALK_CONTACT ",label," left=",action.left," wrist_m=",gap," projection=",actual.distance_to(target))
	var grip="Fitting/Lever" if label=="bolt" else "Fitting/Knob"
	check(palm.visible() and palm.clip==grip and palm.curl>.94 and gap<.003,"closed fingers and fitted wrist: "+label)
	check(actual.distance_to(target)<.024,"projected bore follows the moving fitting: "+label)
	check(c.icon_hints.use_chips and not c.icon_hints.visible and not c.prompt.visible and "[ E ]" in c.prompt.text,"only the rendered strip yields to the hand: "+label)
	if label=="bolt":
		var feedback=c.field_calm.lanes.feedback
		check(feedback.is_visible_in_tree() and "周师傅" in feedback.signature,"blocked latch still explains how to arrange the visit")
	else:
		check(action.left and arm.hand.visible() and arm.item_models.phone.visible,"the opposite hand keeps the actual phone during the pull")

# Survey the knob cap or the lever mesh itself. Never take the contact
# centre, dimensions or finger pads from WalkContact.
func geometry(take: Dictionary) -> Dictionary:
	var knob=take.label=="cabinet"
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

func verify(take: Dictionary):
	var label=take.label
	var frames=take.frames
	for phase in frames:
		var name="walk-"+label+("" if phase=="grip" else "-"+phase)
		if frames[phase].has("photo"):
			check(frames[phase].photo.save_png(dir.path_join(name+".png"))==OK,"normal lens: "+name)
	if not check(frames.size()==4,"reach, grip, drive and open before retreat: "+label): return
	if label=="cabinet": check(not frames.values().any(func(frame): return frame.old_latch),"the door refusal is gone from reach through cabinet release")
	var motion=take.base.get_rotation_quaternion().angle_to(frames.grip.pose.basis.get_rotation_quaternion())
	print("WALK_PHASE ",label," times=",frames.values().map(func(f): return f.age)," curl=",frames.values().map(func(f): return f.curl)," rotation=",motion)
	check(frames.reach.curl<.8 and frames.drive.curl>.94 and frames.release.curl<.24 and motion>.03,"pre-open, load the moving part, then release: "+label)
	var hardware=geometry(take)
	if hardware.is_empty(): return
	var data=take.mesh.surface_get_arrays(0)
	for phase in ["grip","drive"]:
		verify_skin(data,frames[phase],hardware,label+" "+phase)

func verify_skin(data: Array,frame: Dictionary,hardware: Dictionary,label: String):
	var vertices=data[Mesh.ARRAY_VERTEX]
	var joints=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var stride=int(joints.size()/vertices.size())
	var pads={"Thumb":INF,"Index":INF,"Middle":INF}
	if not hardware.knob: pads.merge({"Ring":INF,"Little":INF})
	var points={}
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
	for key in pads:
		var v=points[key]-hardware.at
		if key!="Thumb":
			if hardware.knob: opposed=opposed and v.x*thumb.x<0.
			else: opposed=opposed and v.z*thumb.z<0.
		var gap=INF
		var faces=hardware.faces
		for i in range(0,faces.size(),3):
			var near=Surface.closest_triangle(points[key],faces[i],faces[i+1],faces[i+2])
			gap=minf(gap,points[key].distance_to(near))
		pads[key]=gap*1000.
	print("WALK_SKIN ",label," pads_mm=",pads," clearance_mm=",clearance*1000.," panel_mm=",back*1000.," opposed=",opposed)
	check(opposed and pads.values().max()<3.5 and clearance>-.0015 and back>0.,"opposed pads on the metal without penetrating it or the panel: "+label)
	if frame.has("overlay"): visible_metal(frame,hardware,label)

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
			else:
				point+=Vector3(.005*i-.016,.0014*j,-.011)
			var eye=frame.eye*point
			var clip=frame.projection*Vector4(eye.x,eye.y,eye.z,1.)
			var uv=Vector2(clip.x,-clip.y)*(.5/clip.w)+Vector2(.5,.5)
			if not Rect2(0,0,1,1).has_point(uv): continue
			samples+=1
			if image.get_pixelv(Vector2i(uv*Vector2(image.get_size()))).a<.2: clear+=1
	print("WALK_METAL ",label," visible=",clear,"/",samples)
	check(samples>80 and clear>=samples*.15,"the working hardware remains legible between the digits: "+label)

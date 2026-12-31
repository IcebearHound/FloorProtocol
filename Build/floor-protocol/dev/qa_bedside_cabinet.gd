extends "res://dev/qa_five_day_continuous.gd"
## Resume an isolated D5-07 checkpoint, with realtime timing. Capture the
## original patient, the actual moving mirror and both equipment hands.
var samples={}

func route():
	var f=c.public.five_day
	if not check(f.event=="D5-07" and int(f.injury.actor)==p.peer_id,"local patient at the bedside"): return
	var injury=f.injury.duplicate(true)
	var station=c.targets.five_medical_surface
	var cabinet
	for rig in c.map.get_node("Cabinets").get_children():
		if "medicine" not in rig.key: continue
		if not cabinet or station.global_position.distance_to(rig.global_position)<station.global_position.distance_to(cabinet.global_position):
			cabinet=rig
	if not check(is_instance_valid(cabinet) and cabinet.leaves.size()==2,"bathroom mirror doors"): return
	c.equip_owned_item(p.peer_id,"none")
	var at=cabinet.to_global(Vector3(.09,0,.95))
	at.y=point("pipe").y
	p.global_position=at; p.target_pos=at
	await step(36)
	await aim(c.targets[cabinet.key])
	var wound=c.five_day.wound_visuals
	if not check(c.aim()==cabinet.key and wound.patient_arm.is_visible_in_tree(),"injured arm facing the mirror"): return
	var original=wound.patient_arm
	var guard=wrist_in_view(wound)
	await capture_endpoint("mirror-guard")
	key(KEY_E); key(KEY_E,false); await step(48)
	if not check(c.modal_key==cabinet.key and c.panel.visible and cabinet.opening>.95 and not original.visible,"E opens storage and stows the arm"): return
	var observe=read_push.bind(wound,original)
	RenderingServer.frame_post_draw.connect(observe)
	key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	await step(52)
	RenderingServer.frame_post_draw.disconnect(observe)
	if not check(samples.has_all(["contact","drive"]),"two loaded frames during Esc close"): return
	var touch=samples.contact
	var drive=samples.drive
	check(touch.leaf==drive.leaf and touch.leaf.get_parent()==cabinet and touch.angle>drive.angle+.035,"same moving leaf throughout the push")
	check(touch.right.y<guard.y-.18 and drive.right.y<guard.y-.18,"injured wrist withdraws before the left hand takes the load")
	check(touch.error<.02 and drive.error<.02 and touch.left.distance_to(drive.left)>.01,"left palm moves with the mirror face")
	check(not c.panel.visible and cabinet.opening<.01 and p.arm_motion.contact.age<0. and not p.arm_motion.driver_hand.visible() and original.visible and wrist_in_view(wound).distance_to(guard)<.012,"door shut, left hand gone and same arm back in guard")
	check(wound.forearm.get_node("Wound").is_visible_in_tree()!=injury.treated and (not injury.treated or wound.dressing.is_visible_in_tree()),"wound or completed wrap returns with the same wrist")
	check(c.public.five_day.injury==injury and p.inventory.equipped=="none","no treatment or equipment change")
	var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	for phase in samples:
		if samples[phase].has("overlay"): check_palm(samples[phase])
		if not path.is_empty() and samples[phase].has("photo"):
			samples[phase].photo.save_webp(path.get_basename()+"-mirror-"+phase+".webp",true)

func wrist_in_view(wound) -> Vector3:
	var solver=wound.view_solver
	return p.camera.to_local(solver.world_pose(solver.chains.right.hand).origin)

func read_push(wound,original):
	var view=p.arm_motion
	var action=view.contact
	if action.age<=0.: return
	var phase="contact" if action.age>=.125 and action.age<.18 else "drive" if action.age>=.205 and action.age<.255 else ""
	if phase.is_empty() or samples.has(phase) or not is_instance_valid(action.part): return
	var palm=view.driver_hand
	if not check(not view.hand.visible() and wound.patient_arm==original and original.is_visible_in_tree() and action.left and palm.visible() and palm.model.global_basis.determinant()<0.,"protected right and one working left"): return
	check(palm.clip=="Fitting/Panel" and palm.curl>.94 and view.driver_error<.003,"flat press without releasing on the opening angle")
	for dye in [&"skin",&"glove",&"jacket"]:
		check(palm.finish.get_shader_parameter(dye)==view.hand.finish.get_shader_parameter(dye),"current outfit: "+dye)
	var goal=action.part.to_global(action.center)
	var uv=view.view_camera.unproject_position(palm.model.global_position)/Vector2(view.viewport.size)
	var wrist=view.view_camera.unproject_position(palm.bone_pose(palm.wrist).origin)/Vector2(view.viewport.size)
	var gap=uv-p.camera.unproject_position(goal)/p.camera.get_viewport().get_visible_rect().size
	samples[phase]={"leaf":action.part,"angle":absf(action.part.rotation.y),"right":wrist_in_view(wound),"left":uv,"wrist":wrist,"error":gap.length()}
	print("BEDSIDE_CABINET ",phase," ",samples[phase])
	if DisplayServer.get_name()!="headless":
		samples[phase]["photo"]=root.get_texture().get_image()
		samples[phase]["overlay"]=view.viewport.get_texture().get_image()

# Measure opaque pixels between the pad and the wrist, not the bright
# bathroom behind them. Delay the pixel work until the gesture is over.
func check_palm(frame: Dictionary):
	var image: Image=frame.overlay
	var center=Vector2i(frame.left.lerp(frame.wrist,.49)*Vector2(image.get_size()))
	var patch=Rect2i(center-Vector2i(12,12),Vector2i(24,24)).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	var values=[]
	for x in range(patch.position.x,patch.end.x,2):
		for y in range(patch.position.y,patch.end.y,2):
			var pixel=image.get_pixel(x,y)
			if pixel.a>.85: values.append(pixel.get_luminance())
	values.sort()
	check(values.size()>16 and values[values.size()/2]>.13,"lit palm rather than a black silhouette")

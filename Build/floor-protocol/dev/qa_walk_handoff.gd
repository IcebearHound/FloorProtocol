extends "res://dev/qa_parcel_journey.gd"
## Rendered, realtime D1-01 -> D1-03. Keep the ordinary route, camera,
## input and timing. Capture the presented frame, not a later idle pose.
## For a repair-only reshoot pass --pliers-only with FLOOR_PROTOCOL_CONTINUOUS_STOP=D1-02.
var contact_frames={}
var pliers_only="--pliers-only" in OS.get_cmdline_user_args()

func remember_pose(label: String,t: float,seated: bool):
	var pixels=root.get_texture().get_image()
	if pixels==null or pixels.is_empty(): return
	contact_frames[label]=pixels
	print("WALK_HANDOFF ",label," t=",t," fitted=",seated," size=",pixels.get_size())
	check(seated,"visible wrist contact on "+label)

func sleeve_clear(view,palm) -> bool:
	if not palm.visible(): return false
	var cam=view.view_camera
	var bottom=Vector3(0,1,-1./cam.get_camera_projection().y.y).normalized()
	var rim=palm.bone_pose(palm.sleeve)*Vector3(0,-.335,0)
	var clearance=-bottom.dot(rim-cam.global_position)-.060
	print("WALK_SLEEVE margin_mm=",clearance*1000.)
	return clearance>=0.

func hand_uv(view,point: Vector3) -> Vector2:
	return view.view_camera.unproject_position(point)/Vector2(view.viewport.size)

func world_uv(point: Vector3) -> Vector2:
	return p.camera.unproject_position(point)/p.camera.get_viewport().get_visible_rect().size

func pinch_fitted(view,worker,nose: Vector2) -> bool:
	if view.pinch==null or not worker.final_pose.has("right"): return false
	var tip=hand_uv(view,view.pinch.index_pad(view.hand))
	var thumb=hand_uv(view,view.pinch.thumb_pad(view.hand))
	var middle=tip.lerp(thumb,.5)
	var palm=view.hand.bone_pose(view.hand.wrist)
	var facing=(-palm.basis.z).dot((view.view_camera.global_position-palm.origin).normalized())
	var grip=worker.final_pose.right
	var inside=grip.basis.x.dot((p.camera.global_position-grip.origin).normalized())
	print("WALK_PINCH index=",tip," thumb=",thumb," nose=",nose," gap=",middle.distance_to(nose)," palm=",facing," receiver=",inside)
	return absf(facing)<.65 and inside>.25 and tip.y<nose.y-.004 and thumb.y>nose.y+.004 and middle.distance_to(nose)<.009

func watch_contacts():
	var day=c.five_day
	var view=p.arm_motion
	if current_endpoint()=="D1-01" and not contact_frames.has("pliers-release"):
		var worker=day.repair_tool.hands
		if not is_instance_valid(worker) or not worker.working or worker.t<.074 or worker.t>=worker.LET_GO: return
		var label="pliers-offer" if worker.t<worker.CATCH_AT else "pliers-catch" if worker.t<.32 else "pliers-release"
		if contact_frames.has(label) or (label=="pliers-release" and worker.t<.336): return
		var tool=worker.bench.tool
		var gap=INF
		if worker.final_pose.has("right"):
			gap=tool.to_global(worker.Tool.GRIP).distance_to(worker.final_pose.right.origin)
		var seated=tool.is_visible_in_tree() and p.camera.is_position_in_frustum(tool.global_position)
		var fitted=seated and view.exchange==worker and view.hand.visible() and view.hand.clip=="Pliers" and view.grip_error<.003
		if fitted:
			var player_uv=hand_uv(view,view.hand.model.to_global(Vector3(0,0,.032)))
			var nose=world_uv(tool.to_global(worker.OFFER_PAD))
			var handles=world_uv(tool.to_global(worker.Tool.GRIP))
			print("WALK_PLIERS grip_mm=",gap*1000.," curl=",view.hand.curl," phase=",label," pad_gap=",player_uv.distance_to(nose)," separation=",player_uv.x-handles.x)
			fitted=sleeve_clear(view,view.hand)
			if label=="pliers-catch":
				fitted=pinch_fitted(view,worker,nose) and fitted
				fitted=fitted and gap<.003 and player_uv.distance_to(nose)<.024 and player_uv.x-handles.x>.045
			elif label=="pliers-release":
				fitted=fitted and gap<.003 and view.hand.curl<.1 and player_uv.y>nose.y+.055
		remember_pose(label,worker.t,fitted)
	elif not pliers_only and current_endpoint()=="D1-02" and not contact_frames.has("carton-lift"):
		var slide=day.dispatch
		if slide.receiver!=p.peer_id or slide.release<.114 or slide.release>.22: return
		var both=view.hand.visible() and view.driver_hand.visible() and view.hand.clip=="Carry" and view.driver_hand.clip=="Carry"
		var box=day.parcel
		print("WALK_CARTON right_mm=",view.grip_error*1000.," left_mm=",view.driver_error*1000.," curl=",view.hand.curl)
		var seated=both and maxf(view.grip_error,view.driver_error)<.003 and view.hand.curl>.42 and view.driver_hand.curl>.42
		if both:
			for side in [-1.,1.]:
				var palm=view.driver_hand if side<0. else view.hand
				var pad=hand_uv(view,view.carton_pad(palm))
				var rim=world_uv(box.to_global(Vector3(side*day.Grip.RIM,day.Grip.RISE,.007)))
				print("WALK_CARTON_PAD side=",side," uv_gap=",pad.distance_to(rim))
				seated=seated and sleeve_clear(view,palm) and pad.distance_to(rim)<.012
		remember_pose("carton-lift",slide.release,seated and box.is_visible_in_tree() and p.camera.is_position_in_frustum(box.global_position))

func route():
	var output=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if not check(not output.is_empty() and DisplayServer.get_name()!="headless" and qa_timing=="realtime","rendered continuous result at real speed"): return
	if pliers_only and not check(current_endpoint()=="D1-01" and OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D1-02","--pliers-only requires D1-01 to D1-02"): return
	RenderingServer.frame_post_draw.connect(watch_contacts)
	await super.route()
	RenderingServer.frame_post_draw.disconnect(watch_contacts)
	# Encoding outside the two short contact windows also preserves a
	# missed-contact frame for inspection if the fitted check failed.
	var labels=["pliers-offer","pliers-catch","pliers-release"]
	if not pliers_only: labels.append("carton-lift")
	for label in labels:
		if not check(contact_frames.has(label),"captured "+label+" in motion"): continue
		var path=output.get_basename()+"-"+label+"-detail.webp"
		check(contact_frames[label].save_webp(path,true,.92)==OK,"write "+label)
		contact_frames.erase(label)

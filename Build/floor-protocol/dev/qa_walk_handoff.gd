extends "res://dev/qa_five_day_continuous.gd"
## Rendered, realtime D1-01 -> D1-03. Keep the ordinary route, camera,
## input and timing. Capture the presented frame, not a later idle pose.
var contact_frames={}

func remember_pose(label: String,t: float,seated: bool):
	var pixels=root.get_texture().get_image()
	if pixels==null or pixels.is_empty(): return
	contact_frames[label]=pixels
	print("WALK_HANDOFF ",label," t=",t," fitted=",seated," size=",pixels.get_size())
	check(seated,"visible wrist contact on "+label)

func watch_contacts():
	var day=c.five_day
	var view=p.arm_motion
	if current_endpoint()=="D1-01" and not contact_frames.has("pliers-catch"):
		var worker=day.repair_tool.hands
		if not is_instance_valid(worker) or not worker.working or worker.t<worker.CATCH_AT or worker.t>=.32: return
		var tool=worker.bench.tool
		var gap=INF
		if worker.final_pose.has("right"):
			gap=tool.to_global(worker.Tool.GRIP).distance_to(worker.final_pose.right.origin)
		print("WALK_PLIERS grip_mm=",gap*1000.," curl=",view.hand.curl)
		var seated=tool.is_visible_in_tree() and gap<.003 and p.camera.is_position_in_frustum(tool.global_position)
		remember_pose("pliers-catch",worker.t,seated and view.exchange==worker and view.hand.visible() and view.hand.clip=="Pliers" and view.grip_error<.003)
	elif current_endpoint()=="D1-02" and not contact_frames.has("carton-lift"):
		var slide=day.dispatch
		if slide.receiver!=p.peer_id or slide.release<.114 or slide.release>.22: return
		var both=view.hand.visible() and view.driver_hand.visible() and view.hand.clip=="Carry" and view.driver_hand.clip=="Carry"
		var box=day.parcel
		print("WALK_CARTON right_mm=",view.grip_error*1000.," left_mm=",view.driver_error*1000.," curl=",view.hand.curl)
		var seated=both and maxf(view.grip_error,view.driver_error)<.003 and view.hand.curl>.42 and view.driver_hand.curl>.42
		remember_pose("carton-lift",slide.release,seated and box.is_visible_in_tree() and p.camera.is_position_in_frustum(box.global_position))

func route():
	var output=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if not check(not output.is_empty() and DisplayServer.get_name()!="headless" and qa_timing=="realtime","rendered continuous result at real speed"): return
	RenderingServer.frame_post_draw.connect(watch_contacts)
	await super.route()
	RenderingServer.frame_post_draw.disconnect(watch_contacts)
	# Encoding outside the two short contact windows also preserves a
	# missed-contact frame for inspection if the fitted check failed.
	for label in ["pliers-catch","carton-lift"]:
		if not check(contact_frames.has(label),"captured "+label+" in motion"): continue
		var path=output.get_basename()+"-"+label+"-detail.webp"
		check(contact_frames[label].save_webp(path,true,.92)==OK,"write "+label)
		contact_frames.erase(label)

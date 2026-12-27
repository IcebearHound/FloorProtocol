extends "res://dev/qa_five_day_continuous.gd"
## Read only rendered frames. The host clock, hold and gaze tests are the
## ordinary route's; do not pause it to encode the condensation sequence.
const ON_PANE=[1.09,1.78,2.42,3.36]
var exposures=[]
var times=[]

func observe():
	if exposures.size()>=ON_PANE.size(): return
	var event=c.public.five_day.get("world",{}).get("night",{})
	if not event.get("face_started",false) or event.get("face_finished",false): return
	var age=float(event.face_time)
	if age<ON_PANE[exposures.size()] or not c.five_day.night.mist.is_visible_in_tree(): return
	var image=root.get_texture().get_image()
	if not image or image.is_empty(): return
	exposures.append(image); times.append(age)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id!="face" or current_endpoint()!="D3-06": return await super.physical(task_id,move_to_station)
	RenderingServer.frame_post_draw.connect(observe)
	var ok=await super.physical(task_id,move_to_station)
	RenderingServer.frame_post_draw.disconnect(observe)
	if not ok: return false
	var night=c.five_day.night
	print("WEST_EXPOSURES ",times)
	if not check(exposures.size()==ON_PANE.size(),"sample four distinct stages of the four-second encounter"): return false
	var stem=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()
	for i in times.size():
		if not check(absf(times[i]-ON_PANE[i])<.31,"host breath phase "+str(i)): return false
		if not check(exposures[i].save_webp(stem+"-pane-"+str(i)+".webp",false,.97)==OK,"west window frame "+str(i)): return false
	exposures.clear()
	await step(3)
	if not check(night.trace.is_visible_in_tree() and not night.face.visible and not night.mist.visible and not night.street_glow.visible,"only the wiped glass remains at dawn"): return false
	if not check(night.trace.global_transform.is_equal_approx(night.mist.global_transform) and night.trace.mesh==night.mist.mesh,"same exposed glass after the transition"): return false
	await capture_endpoint("pane-morning")
	return true

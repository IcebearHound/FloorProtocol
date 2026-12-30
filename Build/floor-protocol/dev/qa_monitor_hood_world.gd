extends "res://dev/qa_five_day_continuous.gd"
## D4-02 after a successful practice run. Compare the same room/phone with
## only the opaque sleeve changed. No camera, simulation or world overrides.

func tally(view: Viewport,metric: Viewport.RenderInfo) -> int:
	return view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,metric)

func mid(rows: Array) -> float:
	rows.sort()
	return (rows[rows.size()/2]+rows[(rows.size()-1)/2])*.5

func shutter(tag: String,source: SubViewport) -> bool:
	var sleeve=c.handbook.phone.backdrop
	if not check(root.disable_3d and sleeve.enclosed and sleeve.is_visible_in_tree() and sleeve.suspended==root,tag+" opens behind opaque, owned trim"): return false
	if not check(is_instance_valid(source) and not source.disable_3d and source.render_target_update_mode!=SubViewport.UPDATE_DISABLED,tag+" has its own live camera"): return false
	if not check(source.use_occlusion_culling==root.use_occlusion_culling,tag+" inherits street occlusion on its own lens"): return false
	var measure={}
	for on in [false,true,true,false]:
		var counts=[]; var times=[]; var senses=[]
		# The only difference is present(), on the real current panel.
		sleeve.present(on,c.panel,game.campaign_loading)
		var last=0
		for i in 24:
			await process_frame
			if sleeve.enclosed!=on: sleeve.present(on,c.panel,game.campaign_loading)
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			if i>=6:
				if not check_frame(on,source,sleeve): return false
				counts.append(tally(root,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
				senses.append(tally(source,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
				times.append((now-last)*.001)
			last=now
		if not measure.has(on): measure[on]=[[],[],[]]
		var row=[mid(counts),mid(times),mid(senses)]
		print("SLEEVE_ABBA device=",tag," trim=",on," draws=",row[0]," span_ms=",row[1]," sensor=",row[2])
		for i in 3: measure[on][i].append_array([counts,times,senses][i])
	sleeve.present(true,c.panel,game.campaign_loading)
	await capture_endpoint("hood-"+tag)
	var open=measure[false]; var closed=measure[true]
	var saving=mid(open[0])-mid(closed[0])
	print("SLEEVE_TOTAL device=",tag," draws_saved=",saving," old_span_ms=",mid(open[1])," span_ms=",mid(closed[1])," feed_draws=",mid(closed[2]))
	if not check(saving>80,tag+" skips main room, including its meshes"): return false
	return check(mid(closed[2])>8 and mid(closed[2])>.68*mid(open[2]),tag+" keeps world detail in the actual feed")

func check_frame(on: bool,source: SubViewport,sleeve) -> bool:
	var grade=game.display_adjustment
	if grade.film_layer.visible==on or (on and (grade.visible or game.get_node("HorrorPresentation").vhs.visible)):
		return check(false,"the main post stack follows the real 3D view, not the sensor")
	if root.disable_3d==on and sleeve.enclosed==on and is_instance_valid(source) and not source.disable_3d and source.render_target_update_mode!=SubViewport.UPDATE_DISABLED: return true
	return check(false,"unexpected page switch or loss of signal inside measurement: "+c.handbook.page)

func route():
	if not check(current_endpoint()=="D4-02" and c.public.five_day.done.has("lure"),"starts on real completed training save"): return
	if not await phone_monitor(): return
	await step(12)
	var feed=c.camera_view
	if not await shutter("hall",feed): return
	if not await actual_button("机器狗镜头"): return
	await step(12)
	if not await shutter("carrier",c.spiderbot.viewport): return
	if not await opening_click(c.panel_body.find_child("PhoneBack",true,false),"return from camera surround to phone"): return
	if not check(not root.disable_3d and c.handbook.phone.backdrop.color.a<.25,"back switches to live transparent desktop"): return
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	check(not root.disable_3d and not c.panel.visible,"Escape returns to an actual 3D room")

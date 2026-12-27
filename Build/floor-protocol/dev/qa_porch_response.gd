extends "res://dev/qa_five_day_continuous.gd"
## Real D5-01 programme, including exit, return and focus through the timber.
## Observe only; never write the shared broadcast clock or substitute a camera.
var watching=false
var observed={}
var response_times={}
var mismatch=0
var gaps=0.
var showed=false
var framed=false

const PORCH_BEATS=[["siege_9",.88],["siege_1",1.71],["siege_2",2.43]]
var frames=[]
var fits={}

func neighbours(gap,t: float):
	if not c.five_day.tv.cinema.at_window or not is_instance_valid(gap.neighbours.lens): return
	for role in PORCH_BEATS:
		var pose=gap.neighbours.poses.get(role[0])
		if is_instance_valid(pose) and pose.active and not pose.joints.is_empty() and pose.bend[0].get_angle()>.05:
			fits[role[0]]=true
	if frames.size()>=PORCH_BEATS.size() or t<PORCH_BEATS[frames.size()][1]: return
	# Keep three snapshots uncompressed until the real-time key sequence ends.
	await RenderingServer.frame_post_draw
	frames.append(root.get_texture().get_image())
	print("STREET_HANDS ",t," fits=",fits.keys())

func review_neighbours():
	var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if not check(fits.size()==3 and frames.size()==3,"same live broadcast reached three stationary, distinct neighbours"): return
	for i in frames.size():
		var img=frames[i]
		if not check(img and not img.is_empty(),"north-window frame "+str(i)): continue
		if not path.is_empty():
			check(img.save_webp(path.get_basename()+"-hesitate-"+PORCH_BEATS[i][0]+".webp",false,.93)==OK,"write north-window frame")
	frames.clear()
	check(c.five_day.siege.neighbours.poses.is_empty(),"no arm tracks survive returning indoors")

func receiver_fixture():
	var tv=c.five_day.tv
	if not check(tv.screens.size()==4 and tv.bindings.size()==4,"four original glass surfaces remain connected after fitting the bezels"):return
	var layer_ok=true
	var out=0.
	var coverage=INF
	for i in tv.bindings.size():
		var row=tv.bindings[i]
		var screen=tv.screens[i]
		var rim=row.bezel
		var aperture=screen.node.to_global(screen.point)
		var bounds=rim.get_aabb()
		out=maxf(out,aperture.distance_to(rim.global_position))
		coverage=minf(coverage,rim.global_basis.z.dot(screen.front))
		print("RECEIVER ",screen.name," frame=",bounds," z=",rim.global_basis.z," layers=",rim.layers," id=",row.surface)
		if row.node.get_active_material(row.surface)!=row.material or rim.layers!=screen.node.layers or not rim.is_visible_in_tree(): layer_ok=false
		if absf(bounds.size.x-1.248)>.06 or absf(bounds.size.y-.769)>.06: layer_ok=false
	check(layer_ok and out<.001 and coverage>.9999,"every casing faces the existing picture, with a millimetre of center clearance")
	var home=c.map.get_node("Buildings/HouseA")
	var keys=home.get_node_or_null("Handset_Control_02")
	check(keys and keys.is_visible_in_tree() and absf(keys.position.y-4.483)<.0001 and not c.map.get_node("Buildings/A02/Control_02").visible,"west remote re-seated on the actual printed cover")

func pilot_check(tuned: bool):
	var tv=c.five_day.tv
	var ok=true
	for row in tv.bindings:
		if row.bezel.get_node("StatusWindow").visible!=tuned or row.material.get_shader_parameter("powered")!=tuned: ok=false
		if tuned and row.material.get_shader_parameter("programme")!=tv.viewport.get_texture():ok=false
	check(ok,"all signal windows agree with the shared decoder")

func route():
	receiver_fixture()
	await step(2)
	pilot_check(true)
	watching=true
	await fifth_day_blueprint_route()
	watching=false
	if c.public.five_day.event!="D5-02": return
	await step(6)
	var home=c.map.get_node("Buildings/HouseA")
	var glass=home.get_node("Frosted/Shower_Door").material_override
	var visit=c.public.five_day.world.intrusion.activated
	if not check("room0" in visit and glass.get_shader_parameter("pressed") and not home.get_node("Frosted/Glass_Shower").material_override.get_shader_parameter("pressed"),"one inside print follows the west visitor after resume"):return
	var lens=p.camera
	var saved=lens.global_transform
	var mode=game.process_mode
	game.process_mode=Node.PROCESS_MODE_DISABLED
	lens.global_position=home.to_global(Vector3(-1.94,5.523,-3.208))
	lens.look_at(home.to_global(Vector3(-2.804,5.362,-2.925)))
	for i in 6: await process_frame
	await capture_endpoint("inside")
	lens.global_transform=saved; game.process_mode=mode
	var retired=true
	for actor in observed.values():
		if is_instance_valid(actor) and (actor.show_key or actor.pendant.visible or actor.influence>.001): retired=false
	print("PORCH_101 copies=",observed.size()," replies=",response_times," mismatch=",mismatch," max_error_mm=",gaps*1000.)
	check(observed.size()>=4 and showed,"several matching residents present the actual red cord through the window")
	check(response_times.size()==3 and response_times[2]-response_times[0]>.95,"three answers follow three knocks on the same programme")
	check(mismatch==0 and gaps<.009,"no early offer and physically reachable hand pose")
	check(retired,"no extra grips or brass when play returns to the survey")
	review_neighbours()

func step(count: int=1):
	await super.step(count)
	if not watching or c.public.five_day.event!="D5-01": return
	var gap=c.five_day.siege
	var t=gap.last_time
	if not is_finite(t) or t< -2. or t>6.: return
	for key in c.five_day.actors:
		if not gap.owns(key): continue
		var resident=c.five_day.actors[key]
		var answer=resident.avatar.skeleton.get_node_or_null("Answer101")
		if not answer or resident.moving: continue
		observed[key]=answer
		if answer.reach>.03 and t<gap.REPLIES[answer.chorus]: mismatch+=1
		if not answer.answered: continue
		if answer.pendant.is_visible_in_tree() and answer.shoulder_height>.035:
			if not response_times.has(answer.chorus): response_times[answer.chorus]=t
			gaps=maxf(gaps,answer.hand_error)
			if c.five_day.tv.cinema.at_window and c.five_day.tv.cinema.camera.is_position_in_frustum(answer.pendant.global_position): showed=true
	await neighbours(gap,t)
	if not framed and showed and t>5. and c.five_day.tv.cinema.focused:
		framed=true
		await capture_endpoint("street-keys")

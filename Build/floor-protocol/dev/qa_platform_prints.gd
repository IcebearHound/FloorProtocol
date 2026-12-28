extends "res://dev/qa_five_day_continuous.gd"
## Run on a real E-02 checkpoint before the first conversation. This is an
## art and registration check. The ordinary route tests the working line.
func route():
	var host=c.map.get_node_or_null("B10Concourse")
	if not check(is_instance_valid(host) and host.is_visible_in_tree(),"native station furniture installed"): return
	var station=c.map.get_node("Underground/B10")
	var machine=host.get_node("Vendor")
	var original=station.get_node("Vending_machine")
	var before=original.global_transform*original.mesh.get_aabb()
	var after=machine.global_transform*machine.mesh.get_aabb()
	var total=0
	for flavour in ["Water","Citrus","Plum"]:
		var batch=machine.get_node(flavour)
		for i in batch.multimesh.instance_count:
			var drink=batch.global_transform*batch.multimesh.get_instance_transform(i)*batch.multimesh.mesh.get_aabb()
			if not check(before.grow(.001).encloses(drink),"bottle clears the passage %s %d"%[flavour,i]): return
			total+=1
	print("MACHINE ",before," rebuilt ",after," stock=",total)
	if not check(total>23 and before.grow(.0015).encloses(after) and absf(after.position.y-before.position.y)<.002,"steel fits the original dispenser down to its feet"): return
	if not check(not original.visible and host.find_children("*","CollisionObject3D",true,false).is_empty(),"no extra collision or prompt across the handover bypass"): return
	var local=c.five_day.evacuation
	var tracks=local.transfer.tracks
	var phone=host.get_node("Handset")
	var event=c.public.five_day
	if not check(not phone.visible and not event.world.evacuation.get("line",{}).get("invited",false),"the landing first shows the empty reed bed"): return
	for invite in [true,false]:
		var detail=event.world.evacuation.duplicate(true)
		if invite: detail.line={"invited":true,"dial_at":-1.}
		tracks.sync(local,event,detail,c.public.total_time)
		if not check(phone.visible==invite,"print reflects the replicated invitation: "+str(invite)): return
	var prior=p.camera.global_transform
	p.set_physics_process(false); p.set_process(false)
	if DisplayServer.get_name()!="headless": await moving_inks(c.five_day.false_platform.architecture)
	for shot in [["kiosk","Vending_machine",-.63,2.4],["map","metro_map",0.,1.56],["orange","Poster_08",-.62,2.18],["pair","Poster_05",1.14,3.74],["silence","Poster_03",.39,2.38],["kettle","Poster_02",.17,1.96]]:
		var source=station.get_node(shot[1])
		var target=(source.global_transform*source.mesh.get_aabb()).get_center()
		p.camera.global_position=Vector3(target.x+shot[2],c.ORIGIN.y-8.49,target.z-shot[3])
		p.camera.look_at(target)
		await step(16); await capture_endpoint(shot[0])
	p.camera.global_transform=prior
	p.set_process(true); p.set_physics_process(true)

func moving_inks(station):
	var cases=station.get_node("ConcourseLightboxes")
	var reel=station.adverts
	var camera=p.camera
	var fov=camera.fov
	for key in ["WeekendFerry","OrangeSoda","ComingHome","Kettle"]:
		var art=cases.get_node(key)
		var center=station.to_local(art.global_position)
		if not check(art.is_visible_in_tree() and center.z> -71. and center.z< -70.18 and art.global_basis.z.dot(Vector3.FORWARD)>.99,"commercial print faces the concourse from the tiled wall: "+key): return
	camera.fov=45.
	for board in [reel.pier,reel.flat]:
		camera.global_position=board.global_position+Vector3.FORWARD*board.mesh.size.x*.86
		camera.look_at(board.global_position)
		# Retire the previous shot's temporal history in render frames, not
		# the accelerated route's multiple physics steps per render.
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		var before=root.get_texture().get_image()
		await capture_endpoint(str(board.name)+"-before")
		var middle: Image
		for i in 1200:
			var elapsed=reel.crossing if board==reel.pier else reel.steps
			if elapsed>=6.94: break
			if elapsed>=3.92 and not middle:
				await RenderingServer.frame_post_draw
				middle=root.get_texture().get_image()
			await step()
		if not check(middle!=null,"the resident's own gaze advances the artwork"): return
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		var after=root.get_texture().get_image()
		var patch=Rect2(.534,.338,.166,.514) if board==reel.pier else Rect2(.633,.625,.174,.341)
		var early=ink_changes(board,patch,before,middle)
		var late=ink_changes(board,patch,middle,after)
		var letters=ink_changes(board,Rect2(.07,.189,.28,.172),before,after)
		print("STATION_AD_MOTION ",board.name," early=",early," late=",late," type=",letters)
		check(mini(early,late)>letters+12 and letters<20,"only the pictured subject moves, not the headline: "+str(board.name))
		await capture_endpoint(str(board.name)+"-after")
		if board==reel.pier: check(reel.steps==0.,"unseen flat stays dry")
	check(not reel.indoors,"folded umbrella stays on the balcony while the illustration is in view")
	camera.global_position=reel.flat.global_position+Vector3.FORWARD*1.05
	camera.rotate_y(PI*.6)
	await step(16)
	check(not reel.indoors,"no art swap while glancing past a visible edge")
	camera.rotate_y(PI*.4)
	await step(16)
	camera.global_position=reel.flat.global_position+Vector3.FORWARD*reel.flat.mesh.size.x*.86
	camera.look_at(reel.flat.global_position)
	for i in 8: await process_frame
	check(reel.indoors,"only a full turn brings the umbrella indoors")
	await capture_endpoint("ComingHome-return")
	camera.fov=fov

func ink_changes(board: MeshInstance3D,patch: Rect2,before: Image,after: Image) -> int:
	var changed=0
	var pixel_scale=Vector2(before.get_size())/p.camera.get_viewport().get_visible_rect().size
	var bounds=Rect2i(Vector2i.ZERO,before.get_size()).grow(-2)
	for y in 40:
		for x in 40:
			var uv=patch.position+patch.size*(Vector2(x,y)+Vector2(.5,.5))/40.
			var local=board.mesh.size*(uv-Vector2(.5,.5))
			var at=Vector2i(p.camera.unproject_position(board.to_global(Vector3(local.x,-local.y,0.)))*pixel_scale)
			if not bounds.has_point(at):
				check(false,"print sample outside camera: "+str(at))
				return 0
			# Resolve a small patch of ink, not the subpixel jitter along
			# a single antialiased stroke of the stationary headline.
			var diff=Color(0,0,0,0)
			for j in range(-2,3):
				for i in range(-2,3):
					var px=at+Vector2i(i,j)
					diff+=before.get_pixelv(px)-after.get_pixelv(px)
			diff/=25.
			if maxf(absf(diff.r),maxf(absf(diff.g),absf(diff.b)))>.10: changed+=1
	return changed

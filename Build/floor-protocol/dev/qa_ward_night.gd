extends "res://dev/qa_maintenance.gd"
## Bound shutter/fixture audit and controlled lighting comparison, not a
## campaign speedrun. The walk tests exercise both exits with these meshes.
const Slide=preload("res://scripts/sliding_door.gd")
const Finish=preload("res://scripts/campaign/section_sheet.gd")
const LOCKS=preload("res://scripts/campaign/safe07_airlock.gd")

func doors():
	var w=game.world
	var apertures=[0,0,0,0]
	var motions={"pneumatic":0,"fold":0,"slide":0,"swing":0}
	var glazing=0
	var strokes=0
	for portal in w.layout.portals:
		var door=w.doors[portal.key]
		apertures[portal.level-1]+=1
		motions[door.mechanism]+=1
		var n=door.root.global_basis.z
		var center=door.root.global_position
		check(w.layout.at(center-n*.38).id==portal.negative.id and w.layout.at(center+n*.38).id==portal.positive.id,
			"door schedule and two physical neighbours "+portal.key)
		var old=door.amount
		var prior=door.opened
		door.opened=false
		Slide.tick(door,1.)
		var closed=[]
		for leaf in door.leaves:
			var part=leaf.get_node("Contact")
			var panel=leaf.get_node("Panel")
			var trim=panel.find_child("LS_*",true,false)
			check(leaf.collision_layer==8 and not part.disabled and part.shape is BoxShape3D and trim is MeshInstance3D and trim.material_override is ShaderMaterial,
				"treated leaf with rigid contact "+portal.key)
			if portal.key in [LOCKS.A,LOCKS.B,LOCKS.C,LOCKS.D]:
				var glass=panel.find_child("LS_Glass",true,false)
				if is_instance_valid(glass) and glass.material_override.shader==Finish.Clear: glazing+=1
			closed.append(leaf.transform)
		check(Slide.intersects(door,center,0.) and not Slide.intersects(door,center,1.),"complete clear opening "+portal.key)
		door.opened=true
		Slide.tick(door,door.duration*.5)
		var moves=[]
		for i in door.leaves.size():
			moves.append(not door.leaves[i].transform.is_equal_approx(closed[i]) and door.moving)
		Slide.tick(door,1.)
		for i in door.leaves.size():
			var leaf=door.leaves[i]
			moves[i]=moves[i] and not door.moving and leaf.transform.is_equal_approx(Slide.pose(door,leaf,i,1.))
		door.opened=false
		Slide.tick(door,1.)
		for i in door.leaves.size():
			if moves[i] and door.leaves[i].transform.is_equal_approx(closed[i]): strokes+=1
		door.opened=prior; door.amount=old
		Slide.tick(door,0.)
	check(apertures==[44,55,33,17] and glazing==8,"149 leaf sets plus three F1 and a dispatch landing, eight glazed pneumatic leaves")
	check(strokes==280 and motions=={"swing":89,"slide":36,"fold":20,"pneumatic":4},"280 contacts travel out and home "+str(motions))

func surfaces():
	var counts={"slab":0,"soffit":0,"wall":0,"jamb":0}
	var cells=[]
	for sheet in game.world.layout.floors:
		var fabric=sheet.get_node("Fabric")
		cells.append(fabric.get_child_count())
		for bay in fabric.get_children():
			var printed=0
			for part in bay.find_children("*","MeshInstance3D",true,false):
				var mat=part.material_override
				# Service returns in the last cell can be bare stainless steel.
				if mat is ShaderMaterial and mat.shader==Finish.Surface and (mat.get_shader_parameter("stock")!=null or part.name=="LS_Alloy"):
					printed+=1
			check(printed>0,"finished structural bay "+str(bay.name))
		for cluster in sheet.get_node("Bodies").get_children():
			var family=String(cluster.name).get_slice("_",0)
			if not counts.has(family): continue
			for part in cluster.get_children():
				if part is CollisionShape3D and part.shape is BoxShape3D and not part.disabled:
					counts[family]+=1
	check(cells==[11,11,12,6],"forty fabric cells on four registered levels")
	check(counts=={"slab":143,"soffit":153,"wall":414,"jamb":368},"separate wall returns, jambs and floor plates "+str(counts))

func wall_units():
	var space=game.world.get_world_3d().direct_space_state
	check(game.world.terminals.size()==preload("res://scripts/campaign/wall_terminal.gd").TYPES.size(),"both sets of wall stations installed")
	for key in game.world.terminals:
		var device=game.world.terminals[key]
		var target=game.world.targets[key]
		check(device.get_parent()==target.area and target.area.global_position.is_equal_approx(target.position),"one mount and aim "+key)
		if key=="exit" and game.state.get("campaign_mode",false):
			check(not device.visible,"only the dispatch intake faces the campaign lobby")
			continue
		var rim=device.get_node("Recess").get_aabb()
		check(rim.position.z<0. and rim.end.z<.05 and device.get_node("Glass").position.z<.05,"recessed edge and glass "+key)
		for side in [-1.,1.]:
			var at=device.to_global(Vector3(side*(rim.size.x*.5-.04),0.,0.))
			var step=device.global_basis.z*.13
			var contact=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+step,at-step,1))
			check(not contact.is_empty() and at.distance_to(contact.position)<.045,"backed by wall on both edges "+key)

func circuit(bank):
	var tubes=[]
	for record in bank.lamps:
		if record.tube: tubes.append(record.diffuser)
	check(tubes.size()==348 and not tubes.has(null),"all three distribution boards map to real lens materials")
	var on=0
	var affected=0
	for trial in [true,false]:
		game.state.blackout=trial
		for i in 5: await process_frame
		var correct=0
		var count=0
		for unit in bank.active:
			var lamp=unit.light
			if not trial and lamp.shadow_enabled: on+=1
			if not unit.tube: continue
			var red=trial and (unit.hall or unit.room=="elevator")
			if red: affected+=1
			var colour=lamp.light_color
			var power=lamp.light_energy/unit.base
			var seen=unit.diffuser.get_shader_parameter("exposure")
			count+=1
			if seen.is_equal_approx(Vector3(colour.r,colour.g,colour.b)*power):
				if not red or is_equal_approx(power,.14): correct+=1
		check(count>0 and correct==count,"every visible lens follows its own ballast %d / %d emergency=%s"%[correct,count,trial])
	check(affected>0,"blackout reaches corridors and public hall")
	check(on<=(2 if bank.compatibility else 4),"shadow budget (%d)"%on)

func take(eye: Camera3D,at: Vector3,target: Vector3,title: String):
	eye.position=at
	eye.look_at(target,Vector3.UP)
	await floor_test.wait(.67)
	await RenderingServer.frame_post_draw
	var photo=root.get_texture().get_image()
	check(eye.current and photo and not photo.is_empty() and photo.save_webp(dir.path_join(title+".webp"),true,.94)==OK,title)
	return photo

func exposure(frame: Image) -> float:
	# Exclude the compass, clock, hand strip and status fields.
	var sum=0.; var count=0; var clipped=0
	for y in range(frame.get_height()/5,frame.get_height()*4/5,13):
		for x in range(frame.get_width()/8,frame.get_width()*7/8,13):
			var level=frame.get_pixel(x,y).get_luminance()
			sum+=level; count+=1
			if level>.957: clipped+=1
	print("WARD_CLIP ",float(clipped)/maxi(1,count))
	check(clipped<count*.014,"whitewash detail next to the shutter")
	return sum/maxi(1,count)

func drill():
	p=game.local_player
	await floor_test.wait(.55)
	var bank=game.world.display
	if not check(is_instance_valid(bank),"bound night circuit"): return
	doors()
	surfaces()
	wall_units()
	var faded=game.state.get("blackout",false)
	await circuit(bank)
	if DisplayServer.get_name()!="headless":
		var eye=Camera3D.new()
		eye.environment=p.camera.environment
		eye.fov=71.
		eye.cull_mask=p.camera.cull_mask
		root.add_child(eye); eye.make_current()
		await take(eye,Vector3(-5.537,1.563,-8.058),Vector3(-5.54,1.423,-9.634),"identity-reader")
		await take(eye,Vector3(-6.675,1.54,-8.177),Vector3(-5.3,1.353,-9.69),"identity-return")
		await take(eye,Vector3(-6.674,0.54,-8.177),Vector3(-7.427,0.26,-9.82),"custody-plinth")
		await take(eye,Vector3(26.281,1.56,-6.323),Vector3(26.254,1.235,-8.203),"canteen-controls")
		await take(eye,Vector3(1.91,1.64,14.518),Vector3(4.112,1.687,10.764),"jamb")
		await take(eye,Vector3(-4.4,1.67,9.55),Vector3(-3.2,1.47,4),"crossing")
		await take(eye,Vector3(-6.586,1.646,-20.841),Vector3(-5.978,1.5,-26.215),"security")
		await take(eye,Vector3(23.215,-6.754,-13.918),Vector3(20.868,-7,-11.693),"pressure")
		await take(eye,Vector3(-0.14,1.633,17),Vector3(-5.2,1.557,10.76),"air-intake")
		await take(eye,Vector3(-28.389,1.547,1.503),Vector3(-27.055,1.412,-0.74),"archive-review")
		await take(eye,Vector3(28.153,-2.602,-14.046),Vector3(37.511,-2.785,-14.246),"ward-window")
		await take(eye,Vector3(28.081,-2.62,-12.394),Vector3(31.97,-2.7,-11.876),"ward-seal")
		await take(eye,Vector3(36.785,-6.733,-11.627),Vector3(39.117,-6.988,-12.86),"backflow")
		await take(eye,Vector3(-27.705,-6.726,-16.71),Vector3(-28.281,-6.673,-18.847),"west-end")
		await take(eye,Vector3(-25.553,-10.961,-4.416),Vector3(-23.79,-11.121,-7.31),"proof")
		await take(eye,Vector3(-41.858,NaN,-29.483),Vector3(-42.442,NaN,-34.422),"depression")
		var from=Vector3(.21,1.624,16.8)
		var to=Vector3(0,1.42,10.9)
		var ordinary=exposure(await take(eye,from,to,"day"))
		game.state.blackout=true
		var dark=exposure(await take(eye,from,to,"outage"))
		print("WARD_METER ",ordinary," emergency ",dark)
		check(dark>.025 and ordinary>.245 and ordinary<.48 and dark<ordinary*.81,"emergency lighting retains silhouettes, not normal exposure")
		p.camera.make_current()
		eye.queue_free()
	game.state.blackout=faded

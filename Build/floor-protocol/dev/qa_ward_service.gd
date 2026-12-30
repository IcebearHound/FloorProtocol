extends "res://dev/qa_ward_night.gd"
## Read a real F07 handoff. Check registration from a physical aim point
## before isolating the warning windows and the 30-minute clock on the rig.

func reception(unit):
	var target=game.world.targets.reception
	var pos=Vector3(-9.,0,12.54)
	floor_test.pose(pos,target.position)
	await floor_test.wait(.18)
	if not check(p.aim_target()=="reception" and game.reception.reachable(p),"unobstructed brass bell"): return
	await floor_test.shot("register")
	await key_event(KEY_E,true)
	check(game.reception.talking and unit.engaged and unit.button.position.y<0.,"E depresses bell as interview begins")
	await key_event(KEY_E,false)
	await floor_test.wait(.45)
	check(unit.button.position.is_equal_approx(Vector3.ZERO),"spring returns without repeating")
	await floor_test.shot("interview")
	await tap(KEY_ESCAPE)
	check(not game.reception.talking and not unit.engaged,"interview returns to counter")

func clock(unit):
	for seconds in [1817,1800,702,15,0]:
		game.state.remaining=float(seconds)
		await process_frame
		await process_frame
		var probe=Vector2.UP.rotated(TAU*(seconds%1800)/1800.)
		var tip=unit.minutes.basis.y
		var small=unit.seconds.basis.y
		var right=probe.is_equal_approx(Vector2(tip.x,-tip.y))
		right=right and Vector2.UP.rotated(TAU*(seconds%60)/60.).is_equal_approx(Vector2(small.x,-small.y))
		check(right and unit.carry.visible==(seconds>1800),"two pointers and bonus carry %d"%seconds)

func repeaters(board,eye):
	check(board.get_child_count()==14,"five upstairs, five in the ward, four on the dry and wet mains")
	var last=board.get_child(-1)
	var first=board.get_node("pilot_B1_00")
	var s=game.state
	for sample in [[29.81,0],[30.,1],[36.,3],[39.,2],[40.,4],[44.,0],[85.9,3],[89.,4],[93.,0]]:
		s.rules=["light","bell"]; s.blackout=false; s.elapsed=sample[0]
		await process_frame
		await process_frame
		var observed=0
		for i in 3:
			var node=first.get_node(["Blackout","Standby","Stop"][i])
			if node.material_override!=last.get_node(NodePath(node.name)).material_override: observed=-1; break
			if node.material_override.emission_energy_multiplier>0.: observed|=1<<i
		check(observed==sample[1],"repeaters share warning at %.2f: %d"%[sample[0],observed])
		if is_instance_valid(eye) and sample[0] in [36.,40.]:
			await take(eye,first.to_global(Vector3(0,-1.38,3.67)),first.global_position,"standby" if observed==3 else "red")
	s.elapsed=37.; s.blackout=true
	await process_frame; await process_frame
	check(board.mask==2,"blackout suppresses yellow only")
	s.blackout=false; s.rules=[]
	await process_frame; await process_frame
	check(board.mask==0,"both rules absent")

func pupil(eye: Camera3D,ref: Node3D,side: float):
	# Sample in print coordinates. Project each texel back through the
	# camera rather than comparing an edge which moves in perspective.
	var factor=.902/1024.
	var at=ref.to_global(Vector3(146.,30.,0.)*factor)
	eye.fov=32.
	var from=ref.to_global(Vector3(side*.704,-.033,1.06))
	floor_test.pose(Vector3(from.x,0,from.z),at)
	var shot=await take(eye,from,at-Vector3.UP*.037,"left" if side<0 else "right")
	var raster=Vector2(shot.get_size())/root.get_visible_rect().size
	var stripe: Array[float]=[]
	for i in range(-33,34):
		var color=0.
		for dy in [-2.,0.,2.]:
			var xy=Vector2i(raster*eye.unproject_position(at+ref.global_basis*Vector3(i,dy,0)*factor))
			color+=shot.get_pixelv(xy).get_luminance()/3.
		stripe.append(color)
	var threshold=lerpf(stripe.min(),stripe.max(),.46)
	var weight=0.
	var center=0.
	for i in stripe.size():
		var ink=maxf(0.,threshold-stripe[i])
		center+=(i-33)*ink
		weight+=ink
	return center/maxf(.01,weight)

func drill():
	p=game.local_player
	game.pointer=TestPointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	game.pointer.engaged=true
	await floor_test.wait(.66)
	var desk=game.world.find_child("WardService",true,false)
	if not check(is_instance_valid(desk),"fixed service plant"): return
	var unit=desk.get_node("Countdown")
	await reception(unit)
	game.set_physics_process(false)
	p.set_physics_process(false)
	var saved=game.state.duplicate(true)
	await clock(unit)
	game.state.remaining=saved.remaining
	var eye: Camera3D
	if DisplayServer.get_name()!="headless":
		eye=Camera3D.new()
		eye.environment=p.camera.environment
		eye.cull_mask=p.camera.cull_mask
		root.add_child(eye); eye.make_current()
		var paper=desk.get_node("Roster/Bulletin")
		var left=await pupil(eye,paper,-1.)
		var right=await pupil(eye,paper,1.)
		print("WARD_OFFSET ",left," -> ",right)
		check(left< -3. and right>3. and right-left>11.,"unregistered face watches both sides")
		eye.fov=65.
		floor_test.pose(Vector3(-7.73,0,12.77),game.world.targets.reception.position)
		await take(eye,Vector3(-7.73,1.58,12.77),Vector3(-9.265,1.505,10.5),"desk")
	floor_test.pose(Vector3(0,0,15.),desk.get_node("Telegraph/pilot_B1_00").global_position)
	await repeaters(desk.get_node("Telegraph"),eye)
	if is_instance_valid(eye):
		p.camera.make_current()
		eye.queue_free()
	game.state=saved

extends "res://dev/qa_maintenance.gd"
## Bound shutter/fixture audit and controlled lighting comparison, not a
## campaign speedrun. The walk tests exercise both exits with these meshes.
const Slide=preload("res://scripts/sliding_door.gd")
const Tags=preload("res://scripts/ward_routes.gd")
const Ward=preload("res://scripts/ward_finish.gd")

func doors():
	var w=game.world
	var plates=0
	var glazing=0
	var strokes=0
	for portal in w.layout.portals:
		var key=portal.key
		var pair=Tags.faces(portal)
		var door=w.doors[key]
		for leaf in door.leaves:
			var grip=leaf.get_node_or_null("PlatedPull")
			var mat=leaf.material_override
			var move=leaf.get_meta("slide_offset")
			var closed=leaf.get_meta("closed_position")
			var clear=is_instance_valid(grip) and grip.get_aabb().size.x<=.312 and grip.get_aabb().size.z<=leaf.get_aabb().size.z
			var ink=mat is ShaderMaterial and mat.get_shader_parameter("route")==pair and minf(pair.x,pair.y)>=0.
			if clear and ink and mat.get_shader_parameter("travel")==signf(move.z): plates+=1
			if key in preload("res://scripts/campaign/safe07_airlock.gd").RAIL:
				var pane=leaf.find_child("LS_Glass",true,false)
				if is_instance_valid(pane) and pane.material_override.shader==preload("res://shaders/checkpoint_glass.gdshader") and leaf.layers==0 and leaf.get_child(0).collision_layer==8:
					glazing+=1
			var run={"opened":true,"amount":0.,"leaves":[leaf]}
			var before=leaf.position
			Slide.tick(run,.8)
			var at_end=leaf.position.is_equal_approx(closed+move)
			run.opened=false
			Slide.tick(run,.8)
			if at_end and leaf.position.is_equal_approx(closed): strokes+=1
			leaf.position=before
	check(plates==37 and glazing==4 and w.layout.portals.size()==38,"37 signed leaves and four glazed pressure leaves (%d / %d)"%[plates,glazing])
	check(strokes==41,"all rigid leaves travel and return")
	var facing={"entry":"reception","screening":"hub","reception":"hub","supply_link":"supply","hub_north":"medical","medical_north":"pump","pump_south":"medical",
		"staff":"lounge","custody":"holding","sterile":"medical","dispatch":"pump"}
	for k in facing:
		var faces=Tags.faces(w.layout.portals.filter(func(d): return d.key=="door_"+k).front())
		check(Tags.PLATES.keys()[int(faces.y)]==facing[k],"direction of travel: "+k)

func surfaces():
	var floors=0; var walls=0; var roofs=0
	for part in game.world.find_children("*","MeshInstance3D",true,false):
		var m=part.material_override
		if not m is ShaderMaterial: continue
		if m.shader==Ward.Terrazzo: floors+=1
		if m.shader==Ward.Wash:
			if m.get_shader_parameter("finish")==4: roofs+=1
			elif part.has_meta("wall_segment"): walls+=1
	# Replace the west link and waterway with stair and car thresholds.
	# Four folded decks split in two; three cargo sheets become four.
	# Ten cuts produce twenty wall returns. Two W walls move into its
	# stair casing; the water lift splits each side wall in two.
	# The public telephone lobby cuts wall 214 into two live returns.
	check(floors==80 and roofs==80 and walls==279 and walls==game.world.layout.wall_segments.size(),"bound floor plate / roof / walls (%d,%d,%d)"%[floors,roofs,walls])

func wall_units():
	var walls=game.world.get_node("Floor07/Areas/corridor/Walls")
	for pair in [[131,134],[130,135],[129,133],[129,125]]:
		for layer in ["Wall","Skirting"]:
			var pieces=[]
			for id in pair:
				var part=walls.get_node("%s_%03d"%[layer,id])
				pieces.append(part.global_transform*part.get_aabb())
				if layer=="Wall":
					check(part.get_child(0).get_child(0).shape.size.is_equal_approx(part.mesh.size),"collision follows return %d"%id)
			var joint=pieces[0].end.min(pieces[1].end)-pieces[0].position.max(pieces[1].position)
			var width=.18 if layer=="Wall" else .22
			check(absf(minf(joint.x,joint.z))<.001 and absf(maxf(joint.x,joint.z)-width)<.001,
				"%s full-width butt joint %d / %d"%[layer,pair[0],pair[1]])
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
			check(not contact.is_empty() and at.distance_to(contact.position)<.002,"backed by wall on both edges "+key)

func circuit(bank):
	var on=0
	var affected=0
	for trial in [true,false]:
		game.state.blackout=trial
		for i in 5: await process_frame
		var correct=0
		for unit in bank.circuits:
			var fixture=unit.fixture
			var lamp=fixture.light
			var red=game.world.layout.at(fixture.pos).ch==0 and trial
			if red: affected+=1
			if not trial and lamp.shadow_enabled: on+=1
			var seen=unit.bulb.emission_energy_multiplier/(1.02 if bank.gl else 2.21)
			if unit.bulb.emission.is_equal_approx(lamp.light_color) and is_equal_approx(seen,lamp.light_energy/fixture.base):
				if not red or is_equal_approx(seen,.14): correct+=1
		check(correct==68 and bank.circuits.size()==68,"all tubes follow their actual ballast %d / emergency=%s"%[correct,trial])
	check(affected==43,"blackout follows sector circuit including eighteen annex lamps (%d)"%affected)
	check(on<=bank.maximum,"shadow budget (%d)"%on)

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
	var bank=game.world.find_child("WardBallasts",true,false)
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
		await take(eye,Vector3(-25.86,1.55,-5.05),Vector3(-27.31,1.44,-5.14),"identity-reader")
		await take(eye,Vector3(-26.31,1.55,-3.61),Vector3(-27.13,1.33,-5.45),"identity-return")
		await take(eye,Vector3(-26.49,.51,-3.28),Vector3(-27.4,.21,-4.4),"custody-plinth")
		await take(eye,Vector3(8.91,1.56,18.96),Vector3(8.91,1.37,20.91),"canteen-controls")
		await take(eye,Vector3(.617,1.58,12.14),Vector3(.786,1.346,10.78),"jamb")
		await take(eye,Vector3(.74,1.59,7.4),Vector3(3.1,1.34,4.1),"crossing")
		await take(eye,Vector3(8.43,1.55,6.33),Vector3(11.12,1.3,.25),"security")
		await take(eye,Vector3(3.5,-6.85,-50.75),Vector3(7.1,-7.1,-55.23),"pressure")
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

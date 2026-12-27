extends "res://dev/qa_field_instruments.gd"
## Re-use the D1 walk, F, Z and low-power rejection. The following extra
## views use isolated facility fixtures: real assets, wrist, inputs and lamp;
## known signal ranges, stopped game clock and optical bench camera positions.
var optics_checks={}

func save_frame(label: String,frame: Image):
	check(frame.save_webp(dir.path_join(label+".webp"),false,.95)==OK,"optical view: "+label)

func photograph(key: String):
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	save_frame(key,frame)
	var total=0.; var peak=0.; var count=0; var clipped=0
	# Sample only the room, without the held prop or the captions.
	for y in range(205,635,4):
		for x in range(250,965,4):
			var pixel=frame.get_pixel(x,y)
			total+=pixel.get_luminance(); count+=1
			peak=maxf(peak,pixel.get_luminance())
			if minf(minf(pixel.r,pixel.g),pixel.b)>.97: clipped+=1
	var lamp=p.lamp
	optics_checks[key]={"reach":p.arm_motion.optics.reach,"energy":lamp.light_energy,"focus":p.held_light.get_node("Focus").rotation.z,"on":lamp.visible,"mean":total/count,"peak":peak,"clipped":float(clipped)/count}
	print("THROW ",key," ",JSON.stringify(optics_checks[key]))

func detail(model,key: String,eye: Vector3):
	var camera=p.arm_motion.view_camera
	var normal=camera.transform
	var fov=camera.fov
	camera.global_position=model.to_global(eye)
	camera.look_at(model.global_position,model.global_basis.y if key!="needle" else -model.global_basis.z)
	camera.fov=38
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	save_frame(key,p.arm_motion.viewport.get_texture().get_image())
	camera.transform=normal; camera.fov=fov

# Literal contact, not a distance between two transforms. As in the supply
# drill, use the actual rendered pose, millimetres and individual digits.
func contact(model,key: String):
	var hand=p.arm_motion.hand
	var skin_node=hand.mesh
	var mm=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1000.),Vector3.ZERO)*model.global_transform.affine_inverse()
	var baked=bake_hand(skin_node)
	if not check(baked!=null,key+" posed skin available"): return
	var skin=baked.surface_get_arrays(0)
	var points=mm*skin_node.global_transform*skin[Mesh.ARRAY_VERTEX]
	var normals=skin[Mesh.ARRAY_NORMAL]
	var bones=skin_node.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES]
	var stride=int(bones.size()/points.size())
	var faces=PackedVector3Array()
	for part in model.find_children("*","MeshInstance3D",true,false):
		if part.mesh and part.is_visible_in_tree(): faces.append_array(mm*part.global_transform*part.mesh.get_faces())
	var prop=TriangleMesh.new()
	if not check(not faces.is_empty() and prop.create_from_faces(faces),key+" grip hull"): return
	var hits={}
	var intrusions=0
	for i in points.size():
		var bind=skin_node.skin.get_bind_name(bones[i*stride])
		var digit=String(bind).trim_suffix("Roll").trim_suffix("Base").trim_suffix("Mid").trim_suffix("Tip")
		if digit in ["Forearm","UpperSleeve"]: continue
		if key=="reader" and Rect2(-34,-100,68,66).has_point(Vector2(points[i].x,points[i].z)) and points[i].y>0.: intrusions+=1
		if hits.has(digit): continue
		var step=mm.basis*skin_node.global_basis*normals[i]*.0025
		if not prop.intersect_segment(points[i]-step,points[i]+step).is_empty(): hits[digit]=true
	var count=0
	for digit in ["Index","Middle","Ring","Little"]:
		if hits.has(digit): count+=1
	optics_checks[key+"_hand"]={"error":p.arm_motion.grip_error,"contacts":hits.keys(),"through_scale":intrusions,"triangles":faces.size()/3}
	print("TOUCH ",key," ",JSON.stringify(optics_checks[key+"_hand"]))
	check(p.arm_motion.grip_error<.003 and hits.has("Thumb") and count>=3,key+" thumb and three fingers meet the housing")
	check(intrusions==0,key+" scale is clear of all fingers")
	if model==p.held_light:
		check(count==4 and hits.has("Wrist"),key+" all four fingers and palm support the barrel")
		power_grip(model,key,points,bones,stride)

func power_grip(model: Node3D,key: String,points: PackedVector3Array,bones: PackedInt32Array,stride: int):
	var hand=p.arm_motion.hand
	var slider=model.get_node("Slider")
	var button=model.to_local(slider.to_global(Vector3.UP*slider.get_aabb().end.y))*1000.
	var wrist=model.global_transform.affine_inverse()*hand.bone_pose(hand.wrist)
	var pad_gap=INF
	var high=-INF; var low=INF
	for i in points.size():
		var bind=hand.mesh.skin.get_bind_name(bones[i*stride])
		if bind=="ThumbTip":
			pad_gap=minf(pad_gap,points[i].distance_to(button))
		elif bind=="Wrist":
			# Measure through the middle of the actual cupped palm, not
			# across the fan of separated fingers or the sleeve.
			var local=wrist.basis.inverse()*(points[i]-wrist.origin*1000.)
			if absf(local.x)<12. and absf(local.y-35.)<5.:
				low=minf(low,local.z); high=maxf(high,local.z)
	var last_z=-INF
	for digit in ["Index","Middle","Ring","Little"]:
		var joint=model.to_local(hand.bone_pose(hand.rig.find_bone(digit+"Base")).origin)
		check(joint.y<-.020 and joint.z>last_z,key+" "+digit+" curls up from beneath, index toward lens")
		last_z=joint.z
	var arm=hand.bone_pose(hand.wrist).origin-hand.bone_pose(hand.forearm).origin
	var bend=rad_to_deg(arm.angle_to(hand.bone_pose(hand.wrist).basis.y))
	check(bend<30. and wrist.origin.x>0.,key+" right wrist follows forearm")
	check(pad_gap<1.5,key+" thumb pad meets centre ridge of switch")
	check(high-low>32.,key+" palm retains depth in the closed grip")
	optics_checks[key+"_hand"].merge({"pad_mm":pad_gap,"depth_mm":high-low,"bend_deg":bend})

func room_detail(item: Node3D,label: String,offset: Vector3):
	# A test observer is not the player. Don't superimpose the player's
	# frozen door prompt, damage or compass over a colleague's wrist.
	var observer=Camera3D.new()
	game.add_child(observer)
	observer.cull_mask=1048573
	observer.fov=44.
	observer.near=.015
	observer.current=true
	var before=p.avatar.visible
	var field_visible=c.ui.visible
	var hud_visible=game.hud.visible
	c.ui.hide(); game.hud.hide()
	p.avatar.show()
	for i in 6:
		observer.global_position=item.to_global(offset)
		observer.look_at(item.global_position,-item.global_basis.z if label=="world-reader" else item.global_basis.y)
		await process_frame
	await RenderingServer.frame_post_draw
	check(item.is_visible_in_tree() and observer.current,"actual room model visible: "+label)
	save_frame(label,root.get_texture().get_image())
	p.avatar.visible=before
	c.ui.visible=field_visible; game.hud.visible=hud_visible
	p.camera.current=true
	observer.queue_free()
	for i in 3: await process_frame

func pulse_cases():
	var pulse=preload("res://scripts/pulse_readout.gd")
	var s=game.state
	var id=p.peer_id
	if not check(not s.mimic_active and pulse.windows(s,id).x==12.,"Z bought twelve seconds, independent of the six-second sample"): return
	check(pulse.windows(s,id+12)==Vector2.ZERO,"another player's receiver is not ours")
	# Replay one network state with the real timestamps, without stepping
	# the live story clock or manufacturing a second use of the meter.
	var copy=bytes_to_var(var_to_bytes(s))
	copy.elapsed+=6.25
	check(is_equal_approx(pulse.windows(copy,id).x,5.75),"room still clear after detector cooldown")
	copy.elapsed+=5.75
	check(pulse.windows(copy,id).x==0.,"display ends at the authoritative deadline")
	copy.elapsed=s.elapsed
	copy.mimic_repel_until=s.elapsed+10.
	check(pulse.windows(copy,id).x==0.,"a kill timer is not a successful repulse")
	var prior=s.get("monsters",[])
	if not check(not prior.is_empty(),"an actual encounter slot is populated"): return
	var near_body=prior.front().duplicate(true)
	near_body.mode="idle"; near_body.target=id; near_body.pos=p.position+Vector3.RIGHT*1.9
	var immunity=p.safe_until
	p.safe_until=0.
	s.monsters=[near_body]
	var effect=game.monsters.repel(p)
	check(effect and pulse.windows(s,id)==Vector2(12,4),"two actual effects, no overwritten duration")
	await photograph("double")
	near_body.mode="idle"
	check(pulse.windows(s,id).y==0.,"no residual stun display")
	p.safe_until=immunity
	s.monsters=prior

func read_meter():
	var reader=p.held_detector
	p.battery=75.
	await create_timer(.43).timeout
	contact(reader,"reader")
	check(reader.global_basis.y.normalized().dot((-reader.global_position).normalized())>.6,"range scale faces the user")
	var start=reader.get_node("Needle").rotation.y
	var supply=p.battery
	for level in [1,2,3]:
		# Apply a known return at each of the three ranges. Force expiry
		# only between shots; actual Z decides acceptance, charge and result.
		p.emf_until=0.; p.inventory.action_until=0.
		game.state.mimic_active=true
		game.state.mimic=p.position+Vector3.RIGHT*[0.,12.,8.,3.][level]
		await tap(KEY_Z)
		check(p.emf_signal==level and p.emf_until==6. and p.battery==supply-5.*level,"pulse %d is a confirmed Z scan"%level)
		p.emf_until=5.25; p.inventory.action_until=0.
		for i in 4: await process_frame
		var disk=reader.get_node("Needle").rotation.y
		var remote=p.equipment.items.detector
		check(disk<start and reader.get_node("Signal").visible and remote.get_node("Signal").visible and is_equal_approx(disk,remote.get_node("Needle").rotation.y),"world and eye dial agree on range "+str(level))
		optics_checks["pulse"+str(level)]={"needle":disk,"level":p.emf_signal,"charge":p.battery}
		start=disk
		if level==3:
			await photograph("strong")
			await pulse_cases()
			await detail(reader,"needle",Vector3(-.065,.326,.124))
			await room_detail(remote,"world-reader",Vector3(-.18,.277,.073))
	p.emf_until=0.; game.state.mimic_active=false
	for i in 4: await process_frame
	check(not reader.get_node("Signal").visible and reader.get_node("Needle").rotation.y>0.,"expired sample returns to the stop")

func lamp_bench():
	p.inventory.counts.flashlight=1; p.inventory.equipped="flashlight"
	p.inventory.action_until=0.; p.flashlight=false
	await create_timer(.7).timeout
	# Pick a real wall on the current floor. Slide the camera down the
	# same unobstructed ray, without spreading the lamp through it.
	var start=p.camera.global_position
	var wall=Vector3.ZERO
	var axis=Vector3.ZERO; var best=INF
	for dir3 in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
		var ray=PhysicsRayQueryParameters3D.create(start,start+dir3*16.,9)
		var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.dot(-dir3)<.94: continue
		var distance=start.distance_to(hit.position)
		if distance>2. and absf(distance-5.)<best:
			best=absf(distance-5.)
			wall=hit.position; axis=dir3
	if not check(axis!=Vector3.ZERO,"flat wall in the actual facility"): return
	p.camera.look_at(wall)
	await photograph("dark")
	contact(p.held_light,"torch_off")
	await tap(KEY_F)
	await create_timer(.42).timeout
	await photograph("beam")
	check(p.effective_flashlight() and p.lamp.visible and p.held_light.get_node("Power").visible and p.equipment.items.flashlight.get_node("Power").visible,"both lamps answer F")
	check(p.lamp.shadow_enabled and (p.lamp.light_projector!=null)==(RenderingServer.get_current_rendering_method()=="forward_plus"),"one real shadow cone, projector on Forward+")
	check(optics_checks.beam.mean>optics_checks.dark.mean,"beam reveals the room")
	contact(p.held_light,"torch")
	var previous=optics_checks.beam.energy
	var length=start.distance_to(wall)
	for pair in [["mid",length*.57],["near",1.04],["flush",.315]]:
		for i in 6:
			p.camera.global_position=wall-axis*lerpf(p.camera.global_position.distance_to(wall),pair[1],(i+1.)/6.)
			await process_frame
		await photograph(pair[0])
		check(optics_checks[pair[0]].energy<=previous+.02,pair[0]+" maintains close-range compensation")
		previous=optics_checks[pair[0]].energy
	check(optics_checks.near.clipped<.015 and optics_checks.flush.clipped<.015,"near wall texture survives")
	p.camera.global_position=start
	await create_timer(.55).timeout
	await tap(KEY_F)
	await create_timer(.21).timeout
	check(not p.lamp.visible and not p.held_light.get_node("Power").visible and not p.equipment.items.flashlight.get_node("Power").visible,"F releases both tail switches")
	await detail(p.held_light,"reflector",Vector3(.088,.068,-.319))
	await tap(KEY_F)
	await create_timer(.3).timeout
	await detail(p.held_light,"heel",Vector3(-.187,.12,.245))
	await detail(p.held_light,"grip",Vector3(-.30,.04,.035))
	await room_detail(p.equipment.items.flashlight,"world-lamp",Vector3(-.24,.18,-.23))
	var fixture=game.world.find_child("exploration_EMF_Detector",true,false)
	if check(is_instance_valid(fixture) and fixture.has_node("BenchGauge/Needle") and fixture.has_node("BenchCradle"),"security desk includes a rested meter on original source"):
		await room_detail(fixture,"desk",Vector3(.24,.48,.55))

func drill():
	await super.drill()
	if floor_test.failed>0: return
	await read_meter()
	# The bench displaces the camera without moving the player. Retain
	# the real first-person hand and cone, omit the stationary player's UI.
	var field_visible=c.ui.visible
	var hud_visible=game.hud.visible
	c.ui.hide(); game.hud.hide()
	await lamp_bench()
	c.ui.visible=field_visible; game.hud.visible=hud_visible
	var report={"renderer":RenderingServer.get_current_rendering_method(),"checks":floor_test.checks,"optics":optics_checks}
	FileAccess.open(dir.path_join("portable.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))

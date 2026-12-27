extends SceneTree
## Isolated A02 fittings and watch clock. For close frames run with
## FLOOR_PROTOCOL_QA_DIR set. The full route records watch-crack / shadow.
const Leaf=preload("res://scripts/campaign/indoor_leaf.gd")
const Threshold=preload("res://scripts/campaign/bath_threshold.gd")
const ROOM=1<<19
const SIZE=Vector3(.93927,2.507,.06772)
const STOP=Threshold.TOUCH
var checks=0
var failed=0
var port=SubViewport.new()
var lens=Camera3D.new()
var watch=Threshold.new()

func _initialize():
	run.call_deferred()

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func fixture(offset: Vector3) -> Node3D:
	var home=Node3D.new()
	home.position=offset; port.add_child(home)
	var door=Node3D.new()
	door.name="Door_bath_door"; home.add_child(door)
	door.set_meta("hinge",true); door.set_meta("door_key","bath_door")
	var leaf=MeshInstance3D.new()
	leaf.name="BathroomDoor"; leaf.layers=ROOM
	leaf.mesh=BoxMesh.new(); leaf.mesh.size=SIZE
	leaf.position=SIZE*Vector3(.5,.5,0)
	door.add_child(leaf)
	var body=StaticBody3D.new()
	leaf.add_child(body)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new(); shape.shape.size=SIZE
	body.add_child(shape)
	Leaf.fit(home,ROOM)
	return door

func view(door: Node3D,peer: bool):
	lens.global_position=door.to_global(Vector3(.13,1.64,-1.45) if peer else Vector3(.47,1.04,-2.08))
	lens.look_at(door.to_global(Leaf.SPINDLE if peer else Vector3(.47,.075,-.064)))

func frames(door: Node3D):
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty() or DisplayServer.get_name()=="headless": return
	# Keep GPU readback time outside the audio assertions.
	for frame in [["rest",3.16],["stop",STOP],["peer",STOP],["return",4.65]]:
		view(door,frame[0]=="peer")
		watch.sync(door,frame[1],false)
		port.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var path=out.path_join("spindle-"+frame[0]+".webp")
		check(port.get_texture().get_image().save_webp(path,false)==OK,"capture "+frame[0])
	watch.finish()

func run():
	port.size=Vector2i(1440,900); port.own_world_3d=true
	port.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(port); port.add_child(lens); port.add_child(watch)
	lens.current=true; lens.cull_mask=1048571; lens.fov=79.
	lens.environment=Environment.new()
	lens.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	lens.environment.ambient_light_color=Color("acc7d1")
	lens.environment.ambient_light_energy=.07
	var door=fixture(Vector3(3000,.5,-2441))
	var other=fixture(door.global_position+Vector3(6,0,0))
	var grip=door.get_node("ReturnSpring")
	var twin=other.get_node("ReturnSpring")
	var shape=door.find_children("*","CollisionShape3D",true,false)[0]
	var rose=door.get_node("Muntins")
	var fixed=[door.transform,rose.transform,shape.global_transform,shape.shape.size,grip.position]
	var original=grip.transform
	check(grip.mesh==twin.mesh and grip.layers==ROOM and not grip.material_overlay,"shared two-sided die")
	var tip=Vector3(-.143,0,-.08486)
	var outside=Vector3(-.143,0,.08486)
	var found=[]
	for i in grip.mesh.get_surface_count():
		for v in grip.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			for end in [tip,outside]:
				if v.distance_to(end)<.0002 and not end in found: found.append(end)
	check(found.size()==2,"probe actual end vertices on the room and hall faces")
	var rest=grip.to_global(tip)
	view(door,true)
	var stand=lens.unproject_position(rest)
	view(door,false)
	var seat=lens.unproject_position(rest)
	watch.sync(door,3.16,false)
	check(grip.transform==original and not watch.handle.playing,"no early movement or knock")
	check(grip.material_overlay==watch.reflection and not twin.material_overlay,"reflect on this grip only")
	check(grip.layers==ROOM and watch.spill.light_cull_mask==1 and watch.spill.light_energy<.34,"keep both original masks and light")
	check(watch.reflection.shader.get_shader_uniform_list().size()==3,"reflection shader parsed")
	watch.sync(door,3.39,false)
	check(grip.level>.05 and grip.level<.07 and not watch.handle.playing,"take up play")
	watch.sync(door,STOP-1./60.,false)
	check(grip.level>.24 and grip.level<.28 and not watch.handle.playing,"last frame before stop")
	watch.sync(door,STOP,false)
	# The first physics tick queues spatial audio; pause once it is live.
	await physics_frame
	await physics_frame
	check(watch.handle.playing and watch.handle.stream==Threshold.TAP and is_equal_approx(watch.handle.pitch_scale,.78),"single original tap at 3.55")
	var drop=rest.y-grip.to_global(tip).y
	var stop_pose=grip.transform
	var seated=lens.unproject_position(grip.to_global(tip))-seat
	check(is_equal_approx(grip.level,.303) and drop>.042 and drop<.043 and absf(grip.to_global(outside).y-grip.to_global(tip).y)<.0003,"both ends stop together")
	check(seated.y>10 and seat.y>100,"seated end visibly clears horizontal rest")
	var source=watch.reflection.get_shader_parameter("source")
	check(grip.to_global(source).distance_to(watch.spill.global_position)<.0005 and is_equal_approx(watch.reflection.get_shader_parameter("energy"),watch.spill.light_energy),"highlight tracks the actual sill light")
	check(fixed==[door.transform,rose.transform,shape.global_transform,shape.shape.size,grip.position] and not shape.disabled and door.get_meta("hinge") and door.get_meta("door_key")=="bath_door","same hinge, mortise, axis and collision")
	view(door,true)
	var peer=lens.unproject_position(grip.to_global(tip))-stand
	check(peer.y>10,"standing companion sees the same pressure")
	print("SPINDLE tip_mm=",drop*1000," seated_px=",seated," peer_px=",peer," tap_end=",STOP+watch.handle.stream.get_length()/watch.handle.pitch_scale)
	watch.pause(true)
	await process_frame
	check(grip.transform==stop_pose and watch.handle.stream_paused,"pause freezes at the strike")
	watch.sync(door,3.6,false)
	check(grip.level>.27 and grip.level<.28 and not watch.handle.stream_paused,"small hard-stop recoil")
	watch.sync(door,3.999,false)
	var prior=grip.level
	watch.sync(door,4.001,false)
	check(absf(grip.level-prior)<.001 and grip.level>.28,"watch change does not restart the motion")
	watch.sync(door,4.4,true)
	var delay_pose=grip.transform
	await process_frame
	watch.sync(door,4.4,true)
	check(grip.transform==delay_pose and grip.level>.3 and watch.handle.stream_paused,"missing companion holds the clock")
	view(door,false)
	watch.sync(door,4.55,false)
	check(grip.level>.28,"shadow frame retains pressure")
	watch.sync(door,4.65,false)
	check(grip.level>.06 and grip.level<.16,"spring lifts after the sound decays")
	watch.sync(door,4.78,false)
	check(grip.level>.022 and grip.level<.027,"small rebound")
	watch.sync(door,4.91,false)
	check(grip.transform==original and grip.level==0.,"lands on the original basis")
	watch.finish()
	check(not grip.material_overlay and not watch.visible and not watch.handle.playing,"dawn clears the reflection")
	await frames(door)
	watch.sync(door,4.4,false)
	check(grip.transform==delay_pose and not watch.handle.playing,"restore pressure without replaying an old strike")
	watch.sync(door,1.1,false)
	check(grip.transform==original and not watch.handle.playing,"rewound clock")
	watch.sync(door,STOP,false)
	watch.sync(other,STOP,false)
	check(grip.transform==original and not grip.material_overlay and twin.transform==stop_pose,"replaced pivot releases original")
	watch.sync(null,STOP,false)
	check(twin.transform==original and not twin.material_overlay,"missing pivot restores replacement")
	grip.hide()
	watch.sync(door,STOP,false)
	check(not grip.visible and not grip.material_overlay and grip.transform==original,"hidden fitting stays hidden")
	grip.show()
	grip.layers=1<<17
	var prior_material=StandardMaterial3D.new()
	grip.material_overlay=prior_material
	grip.press(.04)
	watch.sync(door,STOP,false)
	check(grip.layers==1<<17 and (grip.layers & 5)==0 and grip.material_overlay==prior_material,"no new camera visibility or overwritten finish")
	grip.layers|=1<<4; watch.spill.light_cull_mask|=1<<3
	watch.finish()
	check(grip.layers==(1<<17|1<<4) and watch.spill.light_cull_mask==9 and grip.material_overlay==prior_material and is_equal_approx(grip.level,.04),"cancel restores prior load without erasing other systems")
	grip.layers=ROOM; grip.material_overlay=null; grip.press(0.)
	watch.sync(door,STOP,false)
	grip.material_overlay=prior_material
	watch.finish()
	check(grip.material_overlay==prior_material and grip.transform==original,"respect another finish installed mid-watch")
	grip.material_overlay=null
	watch.sync(door,STOP,false)
	door.rotation.y=.12; grip._process(.08)
	watch.sync(door,STOP,false)
	check(grip.down>.3 and grip.level==grip.down and grip.held==0. and not grip.material_overlay,"ordinary hinge return stays independent")
	watch.sync(other,STOP,false)
	watch.free()
	check(not twin.material_overlay and twin.transform==original,"teardown while pressed")
	port.free()
	await process_frame
	print("BATH_SPINDLE ",checks," checks ",failed," failures")
	quit(1 if failed else 0)

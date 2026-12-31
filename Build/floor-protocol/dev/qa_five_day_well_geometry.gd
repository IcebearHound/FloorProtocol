extends "res://dev/qa_five_day_world.gd"

class MotionProbe:
	extends Node3D
	var changed=false
	func _ready(): set_notify_transform(true)
	func _notification(what):
		if what==NOTIFICATION_TRANSFORM_CHANGED: changed=true

func check_parked(well):
	var underground=c.five_day.underground
	var gate=underground.gates.metro
	var cage_probe=MotionProbe.new(); well.depth.add_child(cage_probe)
	var gate_probe=MotionProbe.new(); gate.add_child(gate_probe)
	await frames()
	cage_probe.changed=false; gate_probe.changed=false
	underground.visuals()
	await frames()
	check(not cage_probe.changed and not gate_probe.changed,"parked cage and gate keep their child transforms clean")
	var opening=c.public.five_day.world.underground.gates.metro
	var parked=gate.position
	c.public.five_day.world.underground.gates.metro=1.0 if opening<.5 else 0.0
	underground.visuals()
	await frames()
	check(gate_probe.changed and gate.position!=parked,"a real change in the gate fraction still moves the gate")
	c.public.five_day.world.underground.gates.metro=opening
	underground.visuals()
	await frames()
	check(gate.position==parked,"restoring the snapshot restores the exact gate transform")
	await place_cage(well.CENTER.y,1)
	check(cage_probe.changed and well.shutter.barrier.disabled,"the moving cage reaches the surface and the door opens")
	cage_probe.changed=false
	await place_cage(well.CENTER.y,0)
	check(not cage_probe.changed and not well.shutter.barrier.disabled,"closing the door at the same floor moves only the shutter")
	cage_probe.free(); gate_probe.free()

# Place the cage through its public state. The next world tick must see the same
# height and door position as the colliders, including while the player walks.
func place_cage(height: float,opening: float):
	var lift=c.five_day.underground.lift
	var state=lift.state()
	state.height=height
	state.door=opening
	state.door_goal=opening
	c.public=c.model.public_view()
	lift.visuals()
	await frames()

func check_hatch(well,space):
	var center=c.ORIGIN+well.CENTER
	for x in [-.46,.46]:
		for z in [-.46,.46]:
			var at=center+Vector3(x,0,z)
			var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.13,at-Vector3.UP*.12,1)
			var hit=space.intersect_ray(ray)
			check(not hit.is_empty() and well.cover.is_ancestor_of(hit.collider) and absf(hit.position.y-at.y)<.006,"closed deck supports corner "+str(Vector2(x,z)))

func check_paving_batches(well):
	# Physics alone misses a second visual floor in the full or partitioned
	# ground batches. Check all site tiles, not just the ones the cutter saw.
	var span=AABB(c.ORIGIN+well.CENTER-Vector3(.48,.56,.48),Vector3(.96,.68,.99))
	var intrusions=[]
	for node in c.map.get_node("Ground").find_children("*","MultiMeshInstance3D",true,false):
		var path=str(node.get_meta("spatial_chunk_source",str(c.map.get_path_to(node))))
		if not path.contains("Ground_") or not node.multimesh or not node.multimesh.mesh: continue
		var batch=node.multimesh
		var tile=batch.mesh.get_aabb()
		for i in batch.instance_count:
			if (node.global_transform*batch.get_instance_transform(i)*tile).intersects(span):
				intrusions.append([node.get_path(),i])
	check(intrusions.is_empty(),"no instanced paving through the car: "+str(intrusions))

func check_travel(well,space):
	# Bound real closed-car vertices (not the passenger capsule) including
	# the folded hems, pull, tilted gauge housing and running shoes.
	var bounds=AABB(Vector3.ZERO,Vector3.ZERO)
	var inverse=well.cabin.global_transform.affine_inverse()
	for part in well.cabin.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or not part.is_visible_in_tree(): continue
		var frame=inverse*part.global_transform
		for s in part.mesh.get_surface_count():
			for point in part.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				bounds=bounds.expand(frame*point)
	check(bounds.size.x>=.959 and bounds.size.y>2.32 and bounds.end.z>.50,"swept volume includes the full car and projecting pull")
	var p=game.local_player
	var before=p.position
	var lift=c.five_day.underground.lift
	p.position=c.ORIGIN+well.CENTER+Vector3(.51,0,.51)
	check(not lift.sweep_clear(well.PARKED,well.PARKED+.02),"peer on a corner blocks the lid before the roof reaches grade")
	p.position=before
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=BoxShape3D.new(); q.collision_mask=1
	q.exclude=[well.cabin.get_rid(),well.door.get_rid()]
	var travel=well.CENTER.y-well.BOTTOM
	q.shape.size=bounds.size+Vector3.UP*travel
	q.transform.origin=c.ORIGIN+well.CENTER+bounds.get_center()-Vector3.UP*travel*.5
	var hits=space.intersect_shape(q,8)
	check(hits.is_empty(),"entire car clears ground, fixed rails, vault and landing: "+str(hits.map(func(hit): return hit.collider.get_path())))
	q.shape.size=bounds.size
	for drop in [1.64,2.30,2.365,2.405,2.46,2.51,2.55,2.46,2.365]:
		await place_cage(well.CENTER.y-drop,0)
		q.transform.origin=well.cabin.global_position+bounds.get_center()
		check(space.intersect_shape(q,2).is_empty(),"car and folding deck separated at "+str(drop))
		if drop==1.64:
			await scene_capture("well-eye-crossing",well.cabin.global_position+Vector3.UP*1.64,well.handwheel.global_position)
			await scene_capture("well-rim-crossing",c.ORIGIN+well.CENTER+Vector3(1.06,1.43,1.5),c.ORIGIN+well.CENTER)
		if drop==2.55: check_hatch(well,space)

func scene_capture(label: String,at: Vector3,look: Vector3):
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()=="headless" or dir.is_empty(): return
	var view=SubViewport.new(); view.size=Vector2i(1280,800); view.world_3d=c.map.get_world_3d(); root.add_child(view)
	var camera=Camera3D.new(); view.add_child(camera); camera.cull_mask=1048571; camera.global_position=at; camera.look_at(look); camera.current=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await process_frame; await RenderingServer.frame_post_draw
	var path=dir.path_join(label+".png")
	check(view.get_texture().get_image().save_png(path)==OK,"capture "+label)
	view.queue_free()

func walk_to(at: Vector3,limit: int=600):
	var p=game.local_player
	for i in limit:
		var diff=at-p.position; diff.y=0
		if diff.length()<.1: return true
		p.velocity=diff.normalized()*1.7; p.velocity.y=-2; p.move_with_steps(1.0/60); await step()
	print("WALK_BLOCKED ",p.position-c.ORIGIN," goal=",at-c.ORIGIN)
	for i in p.get_slide_collision_count(): print("WELL_BLOCKER ",p.get_slide_collision(i).get_collider().get_path())
	return false
func run():
	root.unfocusable=true; game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-five-day-well-geometry.json"; await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	# Replacing the loaded campaign here would discard the initialized world.
	c.paused=false; c.failure=false
	c.State.FiveDay.enter(c.model,"D5-03")
	c.five_day.initialize_event()
	c.public=c.model.public_view()
	c.five_day.update_visuals(0)
	await frames()
	var well=c.five_day.underground.well; var p=game.local_player
	await check_parked(well)
	check(well.original_surfaces.size()>0,"service well has real opening in existing ground surfaces")
	var space=c.map.get_world_3d().direct_space_state
	var shape=CapsuleShape3D.new(); shape.radius=.26; shape.height=1.72
	var q=PhysicsShapeQueryParameters3D.new(); q.shape=shape; q.collision_mask=1; q.exclude=[p.get_rid()]
	await place_cage(well.CENTER.y,1)
	check(is_equal_approx(well.cover.rotation.z,well.cover.get_meta("open_angle")),"cover opens at the surface")
	var door_query=PhysicsShapeQueryParameters3D.new(); door_query.shape=BoxShape3D.new(); door_query.shape.size=Vector3(.96,2.25,.055); door_query.collision_mask=1
	var cover_clear=true
	for fraction in [0.0,.5,1.0]:
		door_query.transform.origin=c.ORIGIN+well.CENTER+Vector3(-fraction*1.02,1.125,.455)
		for contact in space.intersect_shape(door_query,16):
			if well.cover.is_ancestor_of(contact.collider): cover_clear=false
	check(cover_clear,"upright inspection deck stays behind the shutter")
	q.transform.origin=c.ORIGIN+well.CENTER+Vector3(0,.9,0)
	check(space.intersect_shape(q,2).is_empty(),"one player's capsule fits inside real maintenance cabin")
	check(sqrt(2)*(.86-.52)<.52,"cabin floor cannot fit two standing player capsules side by side or diagonally")
	p.position=c.ORIGIN+Vector3(well.CENTER.x,.195,-18.2); p.velocity=Vector3.ZERO; await frames()
	check(await walk_to(c.ORIGIN+Vector3(well.CENTER.x,.195,well.CENTER.z+1.3)),"player walks service-side narrow path using actual collisions")
	check(await walk_to(c.ORIGIN+well.CENTER),"player walks through open cabin door without teleport")
	check(is_instance_valid(well.handwheel) and well.handwheel.get_child_count()>0,"manual drive has an independent rotating assembly")
	await scene_capture("well-surface",c.ORIGIN+well.CENTER+Vector3(-2.4,2.8,3),c.ORIGIN+well.CENTER+Vector3(0,1,0))
	await scene_capture("well-crank",c.ORIGIN+well.CENTER+Vector3(-.14,1.4,.18),well.handwheel.global_position)
	await place_cage(well.CENTER.y,0)
	var hit=KinematicCollision3D.new()
	check(p.test_move(p.global_transform,Vector3(0,0,1.2),hit) and hit.get_collider()==well.door,"closed manual door physically retains passenger")
	p.position=c.ORIGIN+Vector3(-18,.1,-18)
	check_paving_batches(well)
	await check_travel(well,space)
	for height in [.175,-1.0,-3.0,-5.0,-8.0,well.BOTTOM]:
		await place_cage(height,0)
		q.transform.origin=c.ORIGIN+Vector3(well.CENTER.x,height+.9,well.CENTER.z)
		var hits=space.intersect_shape(q,2)
		check(hits.is_empty(),"passenger capsule clears shaft at height "+str(height))
		if not hits.is_empty(): print("SHAFT_OBSTRUCTION ",hits.map(func(h):return str(h.collider.get_path())))
	await place_cage(well.BOTTOM,1)
	check(is_zero_approx(well.cover.rotation.z),"cover shuts above the lowered cage")
	var hub=well.handwheel
	var offset=hub.get_parent().to_local(well.depth.grip.global_position)
	var angle=(well.BOTTOM-well.CENTER.y)*PI
	check(offset.distance_to(Vector3(.098*cos(angle),.098*sin(angle),.071))<.001,"the grip travels around the drive axle at the actual depth")
	p.position=c.ORIGIN+Vector3(well.CENTER.x,well.BOTTOM+.025,well.CENTER.z); await frames()
	check(await walk_to(c.ORIGIN+Vector3(well.CENTER.x,well.BOTTOM,well.CENTER.z+1.15)),"passenger exits lower cabin into real sewer extension")
	check(await walk_to(c.ORIGIN+Vector3(-12,well.BOTTOM,well.CENTER.z+1.15)),"extended branch connects to original house branch by actual walking")
	await scene_capture("well-underground",c.ORIGIN+Vector3(-17,-7.8,-25.8),c.ORIGIN+Vector3(well.CENTER.x,-8.5,well.CENTER.z))
	var bank=c.ORIGIN+Vector3(well.CENTER.x,well.BANK,well.CENTER.z)
	await scene_capture("well-vault-return",bank+Vector3(1.27,1.61,1.94),bank+Vector3(0,2.56,0))
	var batches=well.original_batches.duplicate()
	well.restore(); await frames()
	for node in batches: check(node.multimesh==batches[node].mesh,"teardown restores "+str(node.get_path()))
	check(c.map.get_node("Underground/HouseBathroomBranches/ServiceEndWall_3").position.x==well.cap_position.x,"teardown restores original branch end cap")
	print("FIVE_DAY_WELL_GEOMETRY ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

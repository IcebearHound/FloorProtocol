extends "res://dev/qa_five_day_continuous.gd"
## D1-01, live campaign physics. Use the actual door plane and the building's
## hallway direction, not the same rig's approach/pocket as the test oracle.
func shot(tag: String):
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()=="headless" or folder.is_empty(): return
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(tag+".png"))

func route():
	game.set_process(true)
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	game.pointer.engaged=true
	for room in ["foyer","upper"]:
		var rig=c.wardrobe.cabinets.rig("cabinet_housea_"+room)
		var outward=Vector3.BACK if room=="foyer" else Vector3.FORWARD
		var door=rig.leaves[0].node.get_node("DoorCollision").get_child(0)
		var sill=Vector3(rig.global_position.x,rig.global_position.y,door.global_position.z)
		var eye=sill+Vector3.UP*1.4
		var ray=PhysicsRayQueryParameters3D.create(eye-outward*.2,eye-outward*1.4,9,[p.get_rid()])
		var back=p.get_world_3d().direct_space_state.intersect_ray(ray)
		if not check(not back.is_empty(),room+": find the physical rear wall"): return
		var depth=(eye-back.position).dot(outward)
		for offset in [Vector3(0,.04,.82),Vector3(.16,.04,.38)]:
			var label=room+("-near" if offset.x else "-hall")
			p.global_position=sill+outward*offset.z+Vector3(offset.x,offset.y,0)
			p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
			p.yaw=atan2(offset.x,outward.z*offset.z); p.pitch=0.; p.face_yaw(p.yaw); p.camera.rotation=Vector3.ZERO
			await step(12)
			if not check(c.aim()==rig.key and (p.global_position-sill).dot(outward)>.25,label+": face the closed door from the hall"): return
			if not offset.x: await shot(label+"-before")
			key(KEY_E); key(KEY_E,false)
			if not check(p.hidden,label+": E starts entry"): return
			var closed_inside=false
			for i in 180:
				await step()
				var phase=p.hide_cabinet.get("phase","")
				if phase=="close" or phase=="inside":
					var body_depth=(sill-p.global_position).dot(outward)
					var eye_depth=(sill-p.camera.global_position).dot(outward)
					if not closed_inside: print("CLOSET ",label," wall=",depth," body=",body_depth," camera=",eye_depth)
					if body_depth<.28 or body_depth>depth-.28 or eye_depth<.1 or eye_depth>=depth:
						check(false,label+": closing left the body or camera outside the recess"); return
					closed_inside=true
			if not check(closed_inside and p.hide_cabinet.get("phase","")=="inside" and rig.reached_opening(rig.closed_gap()),label+": close only around a player inside the recess"): return
			check(p.camera.current and (-p.camera.global_basis.z).dot(outward)>.99,label+": look out toward the hall")
			check(c.wardrobe.cabinets.clear_exit(p,p.global_position),label+": capsule clears the door and walls")
			if not offset.x: await shot(label+"-inside")
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(165)
			if not check(not p.hidden and p.collision_mask==9 and (p.global_position-sill).dot(outward)>.3 and rig.reached_opening(0.),label+": Esc returns to the hall and restores collision"): return

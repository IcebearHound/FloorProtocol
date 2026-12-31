extends "res://dev/qa_five_day_continuous.gd"
## Walk both faces of the actual authored compound, never the old demo map.
func photo(label: String):
	if DisplayServer.get_name()=="headless" or not "--photos" in OS.get_cmdline_user_args(): return
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("rail-"+label+".png"))

func stand(at: Vector3,direction: Vector3):
	p.global_position=c.ORIGIN+at; p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
	p.yaw=atan2(-direction.x,-direction.z); p.face_yaw(p.yaw); p.pitch=-.16
	await step(9)

func check_gate_joints(bodies: Array):
	check(c.compound_gates.gates.size()==4,"four moving entrances")
	for gate in c.compound_gates.gates.values():
		check(absf(gate.middle)<.001,str(gate.node.name)+" closes on the centreline")
		for leaf in gate.leaves:
			var post=gate.node.get_node("GateSwitchLeft" if leaf.sign>0 else "GateSwitchRight")
			# Check the shaft, not the wider button covers or trigger volume.
			var edge=-leaf.sign*preload("res://scripts/campaign/street_fittings.gd").GATE_POST_WIDTH*.5
			var seam=post.to_global(Vector3(edge,0,0))
			var gap=INF
			for body in bodies:
				var shape=body.get_child(0)
				var at=shape.to_local(seam)
				if absf(at.z)<.001: gap=minf(gap,absf(absf(at.x)-shape.shape.size.x*.5))
			var label=str(gate.node.name)+"/"+str(post.name)
			check(gap<.001 and absf(post.position.x-leaf.anchor)<.001,label+" shaft meets the terminal wall box")
			var outer=leaf.body.position.x-leaf.sign*leaf.collider.shape.size.x*.5
			check(leaf.sign*(post.position.x+edge-outer)>=0.,label+" barrier reaches the wall")

func route():
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	var ring=c.map.get_node("Ground/Compound")
	var bodies=ring.find_children("*","StaticBody3D",true,false)
	check(bodies.size()==127 and ring.get_meta("rail_bays",0)==bodies.size(),"all 127 original bays replaced")
	check(bodies.all(func(b): return b.get_meta("vault_fence",false) and b.get_child(0).shape is BoxShape3D and b.global_basis.is_conformal()),"upright, simple colliders on every bay")
	check(ring.find_children("*","MultiMeshInstance3D",true,false).size()==16,"four batched finishes per wall")
	check_gate_joints(bodies)
	if "--photos" in OS.get_cmdline_user_args():
		await stand(Vector3(-5.25,.17,48.6),Vector3(-.18,0,1).normalized())
		await photo("south-west-joint")
	await stand(Vector3(6,.17,54),Vector3(.8,0,-.6))
	await photo("promenade")
	for sample in [[Vector3(9.95,.17,50.35),Vector3.BACK],[Vector3(34.17,.17,15.),Vector3.RIGHT],[Vector3(-54.18,.17,15),Vector3.LEFT],[Vector3(1,.17,-46.58),Vector3.FORWARD]]:
		await stand(sample[0],sample[1])
		var initial=p.position
		if not check(not c.fence_vault.fence_hit(p).is_empty(),"face wall at "+str(sample[0])): continue
		p.stamina=34.; key(KEY_SPACE); key(KEY_SPACE,false)
		check(not p.traversing and p.stamina==34.,"insufficient stamina costs nothing")
		p.stamina=p.max_stamina()
		if sample[1]==Vector3.BACK:
			await process_frame; await photo("approach")
			check("攀过围墙" in c.prompt.text,"visible physical Space hint")
			for offset in [Vector3(0,1,2.12),Vector3(0,2.65,.5)]:
				var obstacle=StaticBody3D.new()
				root.add_child(obstacle); obstacle.position=initial+offset
				var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(1.,.8,1.); obstacle.add_child(shape)
				await step(3); key(KEY_SPACE); key(KEY_SPACE,false)
				check(not p.traversing and p.stamina==p.max_stamina(),"block swept arc or landing without charge")
				obstacle.free(); await step(3)
		key(KEY_SPACE); key(KEY_SPACE,false)
		if not check(p.traversing,"Space starts a real vault: "+c.notice.text): continue
		var row=c.fence_vault.sessions[1]
		var cost=p.max_stamina()-p.stamina
		key(KEY_SPACE); key(KEY_SPACE,false)
		check(is_equal_approx(cost,c.fence_vault.COST) and p.stamina==p.max_stamina()-cost,"one stamina charge despite duplicate input")
		await step(20)
		if sample[1]==Vector3.BACK:
			await photo("pull")
			check(p.equipment.push.active and p.equipment.hand_error<.045,"both fitted palms reach the crest · %.3f m"%p.equipment.hand_error)
			key(KEY_ESCAPE); key(KEY_ESCAPE,false)
			var stopped=row.elapsed
			await step(8)
			check(c.paused and row.elapsed==stopped,"pause freezes the climb")
			c.remember_member(1)
			var pos=c.model.data.members[c.member_tokens[1]].position
			check(initial.distance_to(Vector3(pos[0],pos[1],pos[2]))<.05,"mid-vault save is on the approach floor")
			key(KEY_ESCAPE); key(KEY_ESCAPE,false)
		await step(43)
		check(p.position.y>row.rail.y and p.traversing,"feet clear the rail")
		await step(52)
		check(not p.traversing and (p.position-initial).dot(sample[1])>1.85 and c.residential_space.clear_position(c,p.position),"landing is supported and on the far side")
		p.yaw=wrapf(p.yaw+PI,-PI,PI); p.face_yaw(p.yaw)
		await step(3); key(KEY_SPACE); key(KEY_SPACE,false); await step(114)
		check(not p.traversing and p.position.distance_to(initial)<.48 and p.collision_mask==9,"reverse climb returns on foot")
	await stand(Vector3(0.,.17,50.35),Vector3.BACK)
	check(c.fence_vault.fence_hit(p).is_empty(),"moving gate does not count as a vault")

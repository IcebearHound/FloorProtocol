extends "res://scripts/campaign/home_upgrade_qa.gd"
func run():
	output="res://qa/v088-modern/wardrobe"; DirAccess.make_dir_recursive_absolute(output)
	game.selected_skin="cast/psx/Character_01"
	game.campaign.model.save_path="user://qa-wardrobe-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true
	await settle()
	p.position=c.ORIGIN+Vector3(-3.6,0,-6.65); p.camera.look_at(c.ORIGIN+Vector3(-2.7,1.3,-6.65))
	await settle()
	check(c.aim()=="wardrobe","wardrobe reachable from bedroom aisle")
	check(c.actions.hints("wardrobe").contains("E") and c.actions.hints("wardrobe").contains("左键"),"distinct outfit and hide key bindings")
	var model_id=p.avatar.model.get_instance_id(); var rig_id=p.avatar.skeleton.get_instance_id()
	var review=Camera3D.new(); game.add_child(review); review.environment=c.environment; review.cull_mask=5
	for outfit in range(3):
		if outfit>0: c.perform(1,"wardrobe","change","wardrobe")
		check(p.home_outfit==outfit,"outfit cycles to "+str(outfit))
		check(p.avatar.model.get_instance_id()==model_id and p.avatar.skeleton.get_instance_id()==rig_id,"outfit preserves face model and rig "+str(outfit))
		c.campaign_inventory.attach_backpacks(); check(p.get_node("CarriedBackpack").get_meta("rig_id")==rig_id,"backpack retains valid spine binding")
		if DisplayServer.get_name()!="headless":
			p.avatar.show(); p.rotation.y=PI; review.position=p.position+Vector3(.6,1.3,2.6); review.look_at(p.position+Vector3(0,1,0)); review.current=true; c.ui.hide()
			await settle(); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(output.path_join("outfit-"+str(outfit)+".png")); c.ui.show(); p.camera.current=true
	check(c.model.data.members[c.member_tokens[1]].outfit==2,"outfit saved per reconnect identity")
	var masks=0; var painted=0; var kept=0
	for mesh in p.avatar.model.find_children("*","MeshInstance3D",true,false):
		if not mesh.has_meta("outfit_masked"): continue
		masks+=1
		for s in range(mesh.mesh.get_surface_count()):
			for color in mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]:
				if color.r>.5: painted+=1
				else: kept+=1
	check(masks>0 and painted>0 and kept>0,"clothing mask changes cloth and retains unpainted head/hands")
	p.position=c.ORIGIN+Vector3(-6,0,-3.5); c.perform(1,"wardrobe","change","wardrobe"); check(p.home_outfit==2,"remote outfit request rejected")
	p.position=c.ORIGIN+Vector3(-3.6,0,-6.65)
	c.perform(1,"wardrobe","hide","phone"); check(not p.hidden,"wrong station rejected")
	c.perform(1,"wardrobe","hide","wardrobe"); check(p.hidden and p.collision_mask==0 and p.position.is_equal_approx(c.ORIGIN+c.wardrobe.POCKET),"hide enters actual cabinet pocket")
	c.remember_member(1); check(c.model.data.members[c.member_tokens[1]].position==[p.hide_return.x,p.hide_return.y,p.hide_return.z],"save while hidden resumes safely outside")
	c.perform(1,"phone_buy","food",""); check(p.hidden,"hidden state survives denied remote actions")
	if DisplayServer.get_name()!="headless":
		p._physics_process(.016); await settle(); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(output.path_join("hidden.png"))
	var blocker=StaticBody3D.new(); blocker.collision_layer=1; game.add_child(blocker); blocker.position=c.ORIGIN+c.wardrobe.EXIT+Vector3.UP
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.6,2,.6); blocker.add_child(shape); await settle()
	c.perform(1,"wardrobe","leave","wardrobe"); check(p.hidden,"occupied exit cannot teleport through obstruction")
	blocker.queue_free(); await settle(); c.perform(1,"wardrobe","leave","wardrobe")
	check(not p.hidden and p.collision_mask==9 and p.position.is_equal_approx(c.ORIGIN+c.wardrobe.EXIT),"exit restores collision at clear aisle")
	var q=p.motion_guard.query(p.position); check(p.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty(),"exit capsule does not overlap furniture")
	c.model.data.stage="bathroom"; c.public=c.model.public_view(); c.perform(1,"wardrobe","hide","wardrobe"); check(not p.hidden,"locked refuge phase cannot reenter wardrobe")
	c.model.data.stage="home"; c.public=c.model.public_view(); c.perform(1,"wardrobe","hide","wardrobe")
	c.wardrobe.reset(); check(not p.hidden and p.collision_mask==9,"scene transition clears hidden state")
	p.position=c.ORIGIN+c.wardrobe.EXIT; c.perform(1,"wardrobe","hide","wardrobe")
	c.model.data.stage="breach"; c.model.data.door=0; c.public=c.model.public_view()
	c.tick_pursuer(0); var before=c.pursuer.position; p.hide_witnessed=false; c.tick_pursuer(.2)
	check(c.pursuer.position.is_equal_approx(before) and not c.failure,"unwitnessed hidden player is excluded from pursuit")
	p.hide_witnessed=true; c.pursuer.global_position=c.ORIGIN+c.wardrobe.EXIT+Vector3(0,0,.5); c.tick_pursuer(.01)
	check(c.failure,"witnessed hiding does not erase pursuit or grant immunity")
	c.failure=false; c.close_panel(); c.wardrobe.reset(); c.model.data.stage="home"; c.public=c.model.public_view()
	p.position=c.ORIGIN+c.wardrobe.EXIT; c.perform(1,"wardrobe","change","wardrobe")
	check(p.home_outfit==0,"outfit cycle restores original clothing")
	for mesh in p.avatar.model.find_children("*","MeshInstance3D",true,false):
		if mesh.has_meta("outfit_original"): check(mesh.mesh==mesh.get_meta("outfit_original"),"original mesh restored without modifying shared source")
	review.queue_free()
	var report={"checks":checks.size(),"failures":failures}; FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")); print("WARDROBE_QA ",report)
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)

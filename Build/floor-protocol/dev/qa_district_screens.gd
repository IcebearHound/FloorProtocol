extends "res://dev/qa_five_day_continuous.gd"
const Screens=preload("res://scripts/campaign/district_screens.gd")

func route():
	if not check(DisplayServer.get_name()!="headless","requires street renderer"): return
	await step(15)
	var host=c.map.get_node("DistrictScreens")
	Screens.install(c.map)
	check(host.get_child_count()==33 and host.find_children("*","CollisionObject3D",true,false).size()==5,"26 external faces and seven landings; only planter screens add bodies")
	for group in [host,c.map.get_node("StreetAds")]:
		var parts=group.find_children("*","MeshInstance3D",true,false)
		check(not parts.is_empty() and parts.all(func(n): return n.visibility_range_end==0.),str(group.name)+" live faces, frames and supports survive the final street budget")
	var eye=Camera3D.new()
	c.map.add_child(eye)
	eye.cull_mask=p.camera.cull_mask & ~6
	eye.environment=p.camera.environment
	eye.current=true
	c.ui.hide(); game.hud.hide()
	var unique={}
	for box in host.get_children():
		var face=box.get_node("Enamel")
		var m=face.material_override
		var key=str(box.name)
		var spot=m.get_shader_parameter("spot")
		unique[spot]=true
		m.set_shader_parameter("cue",1.55)
		var center=face.global_position
		var normal=face.global_basis.z
		var near=center+normal*(3.2 if key.begins_with("Landing") else 4.2)
		near.y=c.map.global_position.y+1.79+floorf((center.y-c.map.global_position.y)/4.)*4.
		var hit=c.map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(near,center,9))
		check(hit.is_empty(),key+" visible from the approach")
		if key.begins_with("Landing"):
			check(not hit and not game.clear_line(center+normal*.02,center-normal*.15),key+" faces the hall with a wall behind it")
		if key.ends_with("Back") or key.begins_with("Landing") and key not in ["Landing1","Landing3"]: continue
		eye.global_position=near if key.begins_with("Landing") else center+normal*6.7+box.global_basis.x*.3-Vector3.UP*.38
		eye.look_at(center)
		eye.fov=55.
		await capture_endpoint(key)
	check(unique.size()==8,"all eight new campaigns installed")
	eye.position=Vector3(-12.86,2.,-17.55)
	eye.look_at(c.map.to_global(Vector3(-12.8,1.85,-7.5)))
	eye.fov=game.walking_fov
	await capture_endpoint("porch")
	for box in host.get_children(): box.get_node("Enamel").material_override.set_shader_parameter("cue",-1.)
	eye.queue_free(); p.camera.current=true
	c.ui.show(); game.hud.show()
	var before=c.public
	c.public=before.duplicate(true)
	c.public.five_day.event="D3-06"
	c.household_view.update()
	for i in 7:
		var material=host.get_node("Landing%d/Enamel"%(i+1)).material_override
		check(material.get_shader_parameter("backlight")==0.,"landing %d follows hallway outage"%(i+1))
	c.public=before
	c.household_view.update()
	p.global_position=c.map.to_global(Vector3(-12.7,.71,-14.62))
	p.velocity=Vector3.ZERO
	p.yaw=PI; p.pitch=0.
	p.advert.wait=0.
	var smile=host.get_node("GardenSmile/Enamel")
	await step(ceili((p.advert.DWELL+.8)/DT))
	check(not p.advert.active and not p.advert.seen.has("GardenSmile") and smile.material_override.get_shader_parameter("cue")==-1.,"leaving the front steps no longer forces a turn")
	var approach=smile.global_position+smile.global_basis.z*2.5
	approach.y=c.map.global_position.y+.71
	p.global_position=approach
	p.velocity=Vector3.ZERO
	p.advert.wait=1.
	await step(40)
	await aim(smile)
	p.advert.wait=0.
	await step(ceili(p.advert.DWELL/DT)-1)
	check(not p.advert.active and not p.advert.seen.has("GardenSmile") and p.advert.ended.get_connections().is_empty(),"nearby smile waits silently for a full look")
	var field=p.camera.fov
	var origin=p.camera.global_position
	for i in 24:
		await step()
		if p.advert.active: break
	if not check(p.advert.active and p.advert.face==smile,"sustained close look meets the garden smile"): return
	check(is_equal_approx(smile.material_override.get_shader_parameter("cue"),p.advert.CONTACT_CUE),"smile appears on the first tick")
	check(is_equal_approx(p.camera.fov,field),"first frame retains walking FOV")
	await step(ceili(p.advert.TURN/DT))
	check(is_equal_approx(p.camera.fov,field) and p.camera.global_position.distance_to(origin)<.005,"looking straight at the smile never brings it closer")
	await capture_endpoint("first")
	await step(ceili(p.advert.END/DT)+2)
	check(not p.advert.active and is_equal_approx(p.camera.fov,field),"garden sighting hands back control at walking FOV")

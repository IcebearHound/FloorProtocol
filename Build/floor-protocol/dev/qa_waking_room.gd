extends "res://dev/qa_five_day_continuous.gd"
## Start at D1-01 in a disposable profile. Only the inspection camera moves;
## resume a D3-06 checkpoint for lights-out. The fixture toggles only room
## emitters; it never changes a switch, the clock, or the saved world.
var eye: Camera3D
var house: Node3D

func expose(tag: String,at: Vector3,target: Vector3,fov: float) -> float:
	eye.global_position=house.to_global(at)
	eye.look_at(house.to_global(target))
	eye.fov=fov
	await process_frame; await process_frame
	await capture_endpoint(tag)
	var image=root.get_texture().get_image()
	var total=0.
	var count=0
	for y in range(roundi(image.get_height()*.32),roundi(image.get_height()*.68),4):
		for x in range(roundi(image.get_width()*.39),roundi(image.get_width()*.61),4):
			total+=image.get_pixel(x,y).get_luminance(); count+=1
	var light=total/maxi(count,1)
	print("EXPOSURE ",tag," ",light)
	return light

func route():
	if not check(DisplayServer.get_name()!="headless","requires a live renderer"): return
	var lighting=c.home_lighting
	house=c.map.get_node("Buildings/HouseA")
	var pivot=c.door_pivot("home_door")
	var leaf=pivot.get_node("Door")
	var cot=house.get_node_or_null("PrintedCotton")
	if not check(cot and pivot.has_node("HallBrass") and pivot.has_node("PorchBrass") and leaf.has_node("OutdoorFaces"),"bed and entry are fitted"): return
	var inside=pivot.get_node("HallBrass"); var outside=pivot.get_node("PorchBrass")
	check(inside.layers==lighting.LAYER and leaf.layers & lighting.LAYER and not leaf.layers & 1,"hall side receives indoor light")
	check(outside.layers==1 and leaf.get_node("OutdoorFaces").layers & 1 and not leaf.get_node("OutdoorFaces").layers & lighting.LAYER,"porch side receives exterior light")
	check(pivot.get_node("Door/AssetCollision").get_meta("campaign_target","")=="home_door","original hit surface owns the interaction")
	check(cot.mesh.get_surface_count()==1 and cot.layers==lighting.LAYER and not cot.mesh.surface_get_material(0).emission_enabled,"unlit cotton is one non-emissive surface")
	var latch=pivot.get_node("Latch")
	var card=house.get_node("PostBox/Address")
	check(latch.cord.layers==lighting.LAYER and latch.grip.get_node("Outside").layers==1,"spindle shares motion but not lighting")
	check(card.mesh.material.albedo_texture.get_width()==512 and card.mesh.size.x==card.mesh.size.y*2,"A02 plate uses the enamel scan at the correct proportion")
	check([inside,outside,latch,cot,card].all(func(n):return n.find_children("*","CollisionObject3D",true,false).is_empty()),"no extra hit shapes")
	check(preload("res://scripts/campaign/residential_finish.gd").steps(c.map,lighting.LAYER).is_empty(),"no duplicate fittings")
	var peek=c.five_day.visitors.peek.lens_transform()
	var lens=pivot.to_local(peek.origin)
	check(absf(lens.x+.443)<.01 and absf(lens.y-1.582)<.01 and lens.z>.056 and lens.z<.08,"camera clears the brass ring, on the viewer axis")
	await capture_endpoint("waking")
	eye=Camera3D.new(); c.map.add_child(eye)
	eye.cull_mask=p.camera.cull_mask & ~6; eye.current=true
	var ui=c.ui.visible; var hud=game.hud.visible
	c.ui.hide(); game.hud.hide()
	await expose("cotton",Vector3(-4.54,5.41,1.61),Vector3(-6.34,4.65,.87),61.)
	await expose("pillow",Vector3(-6.11,5.15,.91),Vector3(-6.97,4.62,.91),56.)
	var at=Vector3(-1.66,2.045,4.17); var target=Vector3(-1.65,1.842,5.16)
	var night=c.Household.evening(c.public)
	for row in lighting.fixtures.values(): lighting.present(row,false)
	await expose("entry",Vector3(-.84,2.12,3.117),Vector3(-1.67,1.82,5.166),71.)
	var unlit=await expose("night" if night else "day",at,target,66.)
	await expose("lens",Vector3(-1.838,2.096,4.875),Vector3(-1.652,2.05,5.125),46.)
	await expose("handle",Vector3(-1.732,1.714,4.773),Vector3(-1.951,1.44,5.106),49.)
	await expose("porch",Vector3(-1.43,2.06,6.644),target,73.)
	for row in lighting.fixtures.values():
		if row.circuit=="home_light_living": lighting.present(row,true)
	var lit=await expose("lit",at,target,66.)
	await expose("number",Vector3(-2.23,2.06,5.955),Vector3(-2.59,1.91,5.265),51.)
	for row in lighting.fixtures.values(): lighting.present(row,row.on)
	check(lit>unlit and lit>.04,"the living room light brings up the surface")
	if not night: check(unlit>.04,"the door reads by day without a lamp")
	eye.queue_free(); p.camera.current=true
	c.ui.visible=ui; game.hud.visible=hud
	await step(3)

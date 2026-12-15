extends "res://dev/qa_source_pair.gd"
## Actual playback and room lighting. Synthetic public snapshots only drive
## the tile during the final, isolated material check, never the story model.
func refuge_device(kind: String) -> bool:
	if kind=="correction":
		var room=c.five_day.refuge_radio.washroom
		await survey(room,Vector3(1.36,1.967,.014),"hang-up")
	return await super.refuge_device(kind)

func route():
	var radio=c.five_day.refuge_radio
	var room=radio.washroom
	await step(10)
	if not check(room!=null and room.get_node("Celadon").mesh.get_surface_count()==1 and room.get_node("Reeds").mesh.get_surface_count()==1 and room.image==0,"one fitted glazed field and one responsive tile"): return
	if not check(room.lead.visible and room.plug==radio.speaker.position,"the cable reaches the active speaker, not the washer lid"): return
	if not await walk("enter the washroom",point(radio.STATION.wire)): return
	await survey(room,Vector3(.974,1.408,.155),"wet-room")
	await survey(room,Vector3(1.36,1.967,.014),"before-ring")
	if not check(c.aim() not in ["pipe","five_wired_speaker"],"no false activation above either set"):
		var origin=p.camera.global_position
		var ray=PhysicsRayQueryParameters3D.create(origin,origin-p.camera.global_basis.z*3.1,13,[p.get_rid()])
		ray.collide_with_areas=true
		var contact=p.get_world_3d().direct_space_state.intersect_ray(ray)
		print("ROUTE_REEDS ",c.aim()," ",contact," ",p.camera.global_transform," target ",c.targets[c.aim()].global_position," alignment ",-p.camera.global_basis.z.dot(origin.direction_to(c.targets[c.aim()].global_position)))
		return
	await survey(room,Vector3(.627,.74,.79),"spin")
	await survey(room,Vector3(1.49,1.19,.66),"lid")
	await survey(room,Vector3(.33,1.49,.097),"cocks")
	await survey(room,Vector3(.87,1.417,2.83),"racks")
	await survey(room,Vector3(1.38,1.82,2.77),"soap")
	await survey(room,Vector3(.412,.595,2.42),"basket")
	await aim(c.targets.five_wired_speaker)
	if not check(c.aim()=="five_wired_speaker","the line input is still reachable"): return
	await super.route()
	if not failures.is_empty(): return
	if not check(room.image==3 and c.public.evidence.has("switchboard_leak"),"the third channel changes the reed tile"): return
	await survey(room,Vector3(1.36,1.967,.014),"caller")
	var copy=c.public.duplicate(true)
	copy.evidence["line_brake"]={}
	room.sync(copy,radio.speaker.position)
	check(room.image==1 and room.motif.uv1_offset==Vector3(.5,0,0),"the rescued pair supersedes the caller")
	room.sync(c.public,radio.speaker.position)
	check(room.image==3 and room.motif.uv1_offset==Vector3(.5,.5,0),"re-entering the actual save restores the caller")

func survey(room,point: Vector3,tag: String):
	for pass_index in 3:
		var delta=room.to_global(point)-p.camera.global_position
		p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
		await step(4)
	await capture_endpoint(tag)

extends "res://dev/qa_hallway_hud.gd"
## Original contact prints for the archive. Render directly into a clean
## second camera in the real A02 street, with the keeper from that map.
## Run the same empty-profile QA entry as qa_hallway_hud.gd (rendered).
## Copy only yard.res, pane.res to assets/cast_detail/registry/.
const Staff=preload("res://scripts/staff_avatar.gd")

static func sitter(parent: Node3D,skin: String,at: Vector3,toward: Vector3):
	var actor=Staff.new()
	parent.add_child(actor)
	actor.build(false,3,skin,true)
	actor.global_position=at
	actor.global_rotation.y=atan2(toward.x-at.x,toward.z-at.z)
	actor.animation.advance(.42)
	actor.process_mode=Node.PROCESS_MODE_DISABLED
	return actor

static func capture_plate(view,folder: String,key: String):
	for tick in 10:
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	var picture=view.get_texture().get_image()
	var texture=PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer=true
	texture.create_from_image(picture,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,.975)
	print("ARCHIVE ",key," ",picture.get_size()," sample=",picture.get_pixel(611,727))
	if picture.save_webp(folder.path_join(key+".webp"),false,.96)!=OK: return false
	return ResourceSaver.save(texture,folder.path_join(key+".res"))==OK

static func expose(c,folder: String):
	var room=c.map
	var staff=room.get_node(c.civic_view.SPEAKERS.civic_abandoned)
	var skin=""
	for n in staff.get_children():
		if n is Staff: skin=n.appearance
	if skin.is_empty(): return false
	var tree=c.get_tree()
	var view=SubViewport.new()
	view.world_3d=c.game.get_world_3d()
	view.size=Vector2i(2240,1400)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var old_mode=c.game.process_mode
	c.game.process_mode=Node.PROCESS_MODE_DISABLED
	tree.root.add_child(view)
	var cam=Camera3D.new()
	view.add_child(cam)
	cam.environment=c.environment; cam.cull_mask=5
	cam.global_position=c.ORIGIN+Vector3(-11.47,1.83,-8.41)
	cam.look_at(c.ORIGIN+Vector3(-11.05,1.82,-17.52))
	cam.fov=26.7; cam.near=.1; cam.far=125.
	var record=Node3D.new()
	room.add_child(record)
	var steps=sitter(record,skin,c.ORIGIN+Vector3(-12.977,.46,-18.31),c.ORIGIN+Vector3(-11.42,1.43,-17.05))
	var pane=sitter(record,skin,c.ORIGIN+Vector3(-8.77,.462,-17.16),cam.global_position)
	var fill=OmniLight3D.new()
	record.add_child(fill)
	fill.global_position=c.ORIGIN+Vector3(-9.09,1.78,-16.93)
	fill.omni_range=1.4; fill.light_energy=.28
	fill.light_specular=0.
	fill.light_color=Color("ffe1c8")
	pane.hide()
	for person in [steps,pane]:
		print("LOUPE head uv ",cam.unproject_position(person.global_position+Vector3.UP*1.66)/Vector2(view.size))
	var ok=await capture_plate(view,folder,"yard")
	pane.show()
	ok=await capture_plate(view,folder,"pane") and ok
	record.queue_free(); view.queue_free()
	c.game.process_mode=old_mode
	return ok

func drill():
	await create_timer(.85).timeout
	check(await expose(c,dir),"both glass negatives")

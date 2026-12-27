extends "res://dev/qa_wayfinder.gd"
## The first pass walks to the front door with W and E. Subsequent
## exposures hold the real camera at repeatable eye points in that house.
var room
var panel: MeshInstance3D
var outline: Vector3

func read_dye(image: Image,uv: Vector2) -> float:
	var total=0.
	var n=0
	var frame=p.camera.get_viewport().get_visible_rect().size
	for y in range(-4,5):
		for x in range(-4,5):
			var offset=uv+Vector2(x*.005,y*.006)
			var at=panel.to_global(Vector3((offset.x-.5)*outline.x,(.5-offset.y)*outline.y,0))
			var pixel=Vector2i(p.camera.unproject_position(at)*Vector2(image.get_size())/frame)
			if not Rect2i(Vector2i.ZERO,image.get_size()).has_point(pixel): continue
			total+=image.get_pixelv(pixel).get_luminance()
			n+=1
	check(n==81,"entire sample patch is on screen")
	return total/maxf(n,1.)

func expose(tag: String,day: int,point: Vector3,aside=false) -> Vector3:
	p.global_position+=room.to_global(point)-p.camera.global_position
	var delta=panel.global_position-p.camera.global_position
	var yaw=atan2(-delta.x,-delta.z)+(.19 if aside else 0.)
	var pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	p.reset_physics_interpolation()
	c.public.day=day
	c.home_lighting.tick()
	await step_frames(8)
	await RenderingServer.frame_post_draw
	check(panel.is_visible_in_tree() and p.camera.is_position_in_frustum(panel.global_position),"visible at "+tag)
	var image=p.camera.get_viewport().get_texture().get_image()
	check(image.save_webp(dir.path_join("line-"+tag+".webp"),false,.96)==OK,"render "+tag)
	var density=Vector3(read_dye(image,Vector2(.468,.416)),read_dye(image,Vector2(.634,.47)),read_dye(image,Vector2(.555,.734)))
	print("LINE ",tag," dyes ",density," eye ",room.to_local(p.camera.global_position))
	return density

func drill():
	for control in c.objective_hud.get_parent().get_children():
		if control.get_script()==preload("res://scripts/campaign/world_markers.gd"): marks=control
	if not check(is_instance_valid(marks),"field guidance"): return
	room=c.home_lighting.memory
	panel=room.photograph
	outline=panel.get_aabb().size
	check(panel.material_override==room.landing or panel.get_active_material(0)==room.landing,"emulsion on the finished wall print")
	c.handbook.tracked_place="home_door"
	await settle("front")
	await walk_downstairs(c.instrument)
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	c.handbook.tracked_place=""
	var high=Vector3(-.78,4.24,1.454)
	var low=Vector3(-.9,3.58,.172)
	var full=await expose("hanging",1,high)
	var bare=await expose("vacant",2,high)
	var door=await expose("door",3,high)
	var aside=await expose("aside",3,high,true)
	var away=await expose("below",2,low)
	var near=await expose("return",3,low)
	check(full.x>bare.x+.063,"the first day's light cotton leaves a clear gap over the inset window")
	check(door.y>bare.y+.055,"a white shirt by the door from the upper flight")
	check(absf(door.y-aside.y)<.04,"panning without changing position keeps the same exposure")
	check(near.z>away.z+.055,"his back fills the lower frame on the way up")
	var before=c.public.evidence.has("line_brake")
	c.public.evidence["line_brake"]={"day":3,"time":c.public.clock,"source":"07","text":"回应","person":-1}
	var last=await expose("after",3,low)
	check(absf(last.z-away.z)<.035 and not room.landing.get_shader_parameter(&"split"),"the answered state leaves nobody at the door")
	if not before: c.public.evidence.erase("line_brake")
	var reset=await expose("reset",1,high)
	check(absf(reset.x-full.x)<.035,"rewinding the fixture recovers the first exposure")

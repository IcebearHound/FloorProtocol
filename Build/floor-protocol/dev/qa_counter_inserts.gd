extends "res://dev/qa_five_day_continuous.gd"
## Optical test only. Use the real D2-03 checkpoint and the production quads.
## Hold the camera and simulation still; change only the laminated insert.
const Cards=preload("res://scripts/campaign/service_counter_cards.gd")
var lens: Camera3D
var prefix: String

func _initialize():
	prefix=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()
	if prefix.is_empty() or OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESUME")!="D2-03" or DisplayServer.get_name()=="headless":
		push_error("Use a graphical D2-03 checkpoint and a separate CONTINUOUS_RESULT.")
		quit(2)
		return
	super._initialize()

func print_bounds(face: MeshInstance3D) -> Rect2i:
	var half=(face.mesh as QuadMesh).size*.5
	var bounds=Rect2(lens.unproject_position(face.global_position),Vector2.ZERO)
	for x in [-half.x,half.x]:
		for y in [-half.y,half.y]:
			bounds=bounds.expand(lens.unproject_position(face.to_global(Vector3(x,y,0))))
	var ratio=Vector2(root.size)/root.get_visible_rect().size
	return Rect2i(Rect2(bounds.position*ratio,bounds.size*ratio)).grow(4).intersection(Rect2i(Vector2i.ZERO,root.size))

func exposure(region: Rect2i) -> Image:
	return root.get_texture().get_image().get_region(region)

func stroke(image: Image,x: int,y: int,value: float) -> bool:
	for step_px in [Vector2i(-2,0),Vector2i(2,0),Vector2i(0,-2),Vector2i(0,2)]:
		if absf(image.get_pixel(x+step_px.x,y+step_px.y).get_luminance()-value)>.23: return true
	return false

func inspect_change(tag: String,face: MeshInstance3D,before: String,after: String):
	Cards.insert(face,before)
	# Build a settled OLD image. After the cut the very next draw is frame 1.
	for i in 30: await RenderingServer.frame_post_draw
	var region=print_bounds(face)
	if not check(region.size.x>95 and region.size.y>29,tag+" legible screen footprint"): return
	var frames={0:exposure(region)}
	var tex=face.get_active_material(0) as StandardMaterial3D
	var first_uv=tex.uv1_offset
	Cards.insert(face,after)
	var switched=tex.uv1_offset
	check(switched!=first_uv and tex.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS,tag+" immediate cut with local depth and reactive ink")
	for n in range(1,31):
		await RenderingServer.frame_post_draw
		if n in [1,2,6,30]: frames[n]=exposure(region)
	check(face.get_active_material(0)==tex and tex.uv1_offset==switched and tex.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,tag+" constant UV and restored opaque pass")
	# Projection onto the old-to-new luma change. 1 means the previous
	# lettering survives; 0 means the sampled frame matches the settled ink.
	var energy=0.
	var retained={1:0.,2:0.,6:0.}
	# A solid ivory-to-green field clears much sooner than its high-contrast
	# characters. Do not let those background pixels swamp the stroke test.
	for y in range(2,region.size.y-2):
		for x in range(2,region.size.x-2):
			var steady=frames[30].get_pixel(x,y).get_luminance()
			var old=frames[0].get_pixel(x,y).get_luminance()
			var change=old-steady
			if absf(change)<.3: continue
			if not stroke(frames[0],x,y,old) and not stroke(frames[30],x,y,steady): continue
			energy+=change*change
			for n in retained:
				retained[n]+=(frames[n].get_pixel(x,y).get_luminance()-steady)*change
	for n in retained: retained[n]/=maxf(energy,.001)
	print("INSERT_HISTORY ",tag," ",before," -> ",after," region=",region," energy=",energy," retained=",retained)
	check(energy>20. and retained[1]<.5 and retained[2]<.3 and absf(retained[6])<.12,tag+" new print dominates from first exposure")
	for n in frames:
		check(frames[n].save_png(prefix+"-"+tag+"-%02d.png"%n)==OK,tag+" saved exposure "+str(n))

func route():
	print("INSERT_VIEW mode=",root.scaling_3d_mode," scale=",root.scaling_3d_scale," taa=",root.use_taa)
	if not check(root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 and not root.use_taa,"production FSR2 viewport"): return
	var physics=game.is_physics_processing()
	var ui=c.ui.visible; var hud=game.hud.visible
	game.set_physics_process(false); c.set_process(false)
	c.ui.hide(); game.hud.hide()
	lens=Camera3D.new()
	c.map.add_child(lens)
	lens.environment=p.camera.environment
	lens.cull_mask=p.camera.cull_mask & ~6
	lens.fov=p.camera.fov
	lens.current=true
	var sill=c.map.get_node("CashWindow")
	lens.global_position=sill.to_global(Vector3(-.0074,.44885,1.25459))
	lens.look_at(sill.to_global(Vector3(-.0074,.12,0)))
	var slot=sill.get_node("CollectionState")
	await inspect_change("counter",slot,"预约登记","已登记")
	await inspect_change("offered",slot,"正在备货","请领取")
	await inspect_change("kit",slot,"请领取","已领取")
	var depot=c.map.get_node("Buildings/B07/Depot")
	lens.fov=61.
	lens.global_position=depot.to_global(Vector3(1.58,1.483,-1.012))
	lens.look_at(depot.to_global(Vector3(1.91,1.02,-3.038)))
	await inspect_change("shipping",depot.get_node("ShippingState"),"业务咨询","暂停办理")
	c.household_view.update()
	lens.queue_free(); p.camera.current=true
	c.ui.visible=ui; game.hud.visible=hud
	c.set_process(true); game.set_physics_process(physics)

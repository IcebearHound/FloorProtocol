extends SceneTree
## A real 3D secondary camera must continue to move when the sleeve covers
## the main world. Exercise both ownership orders with the scene loader.
const Hood=preload("res://scripts/campaign/monitor_hood.gd")
var checks=0
var failures=0

class Transition:
	var background_paused=false
	var previous_disable_3d=false
	func begin(target):
		background_paused=true
		previous_disable_3d=target.disable_3d
		target.disable_3d=true
	func end(target):
		target.disable_3d=previous_disable_3d
		background_paused=false

func _initialize(): run.call_deferred()
func check(ok: bool,what: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",what)
func scene(view: Viewport,paint: Color):
	var lens=Camera3D.new()
	lens.position.z=2.
	lens.environment=Environment.new()
	lens.environment.background_mode=Environment.BG_COLOR
	lens.environment.background_color=Color("110c09")
	view.add_child(lens)
	var subject=MeshInstance3D.new()
	subject.mesh=BoxMesh.new()
	var effect=StandardMaterial3D.new()
	effect.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	effect.albedo_color=paint
	subject.material_override=effect
	view.add_child(subject)
	return subject
func drawn(view: Viewport) -> int:
	return view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
func center(view: Viewport):
	var photo=view.get_texture().get_image()
	return photo.get_pixel(photo.get_width()/2,photo.get_height()/2)
func settle():
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
func run():
	if DisplayServer.get_name()=="headless":
		print("FAIL monitor_hood requires graphics"); quit(1); return
	var shift=Transition.new()
	root.disable_3d=false
	var local=scene(root,Color("e33010"))
	var high=SphereMesh.new(); high.radial_segments=96; high.rings=56
	local.mesh=high
	var feed=SubViewport.new()
	feed.size=Vector2i(400,206)
	feed.own_world_3d=true
	feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(feed)
	var marker=scene(feed,Color("16d8fb"))
	var ui=Control.new(); ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(ui)
	var cover=Hood.new(); cover.color=Hood.DIM; cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.add_child(cover)
	var screen=TextureRect.new()
	screen.texture=feed.get_texture()
	screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	ui.add_child(screen); screen.position=Vector2(32,24); screen.size=ui.size-screen.position*2
	cover.present(false,screen,shift)
	await settle()
	var before=drawn(root); var outside=drawn(feed)
	check(not root.disable_3d and cover.color==Hood.DIM,"ordinary apps keep the street")
	check(center(root).b>.7 and center(feed).b>.7,"sensor is visible")
	cover.present(true,screen,shift)
	for i in 4: cover.present(true,screen,shift)
	await settle()
	var during=drawn(root); var inside=drawn(feed)
	check(root.disable_3d and not feed.disable_3d,"only the occluded main camera rests")
	check(cover.color==Hood.GASKET and cover.color.a==1.,"no gaps exposing a blank room")
	check(center(root).b>.7 and center(feed).b>.7,"the live view survives")
	marker.position.x=2.
	await settle()
	check(center(root).b<.25 and center(feed).b<.25,"sensor still reacts to movement")
	screen.hide()
	check(not root.disable_3d,"nested panel hide restores view")
	screen.show()
	check(root.disable_3d,"reopening reacquires view")
	ui.hide()
	check(not root.disable_3d,"parent hidden")
	ui.show()
	check(root.disable_3d,"parent again")
	cover.present(false,screen,shift)
	check(not root.disable_3d and cover.color==Hood.DIM,"home without closing")
	screen.hide(); cover.hide()
	await settle()
	var after=drawn(root)
	check(center(root).r>.65 and center(root).b<.32,"world actually visible after close")
	# Some renderers omit primitive counters. Pixel checks above are mandatory.
	print("SLEEVE_DRAW world=",before," / ",during," / ",after," feed=",outside," / ",inside)
	if before>5000 and after>5000:
		check(before-during>4500 and after-during>4500,"hidden sphere not submitted")
	screen.show()
	root.disable_3d=true
	cover.present(true,screen,shift); cover.hide()
	check(root.disable_3d,"inherited disabled flag preserved")
	root.disable_3d=false
	cover.present(true,screen,shift)
	shift.begin(root)
	check(shift.previous_disable_3d,"loading began over monitor")
	cover.hide()
	check(root.disable_3d and not shift.previous_disable_3d,"handoff to loading without revealing view")
	shift.end(root)
	check(not root.disable_3d,"loading restores the room")
	shift.begin(root)
	cover.present(true,screen,shift); cover.hide()
	check(root.disable_3d and not shift.previous_disable_3d,"cold opening under the loading screen")
	shift.end(root)
	cover.present(true,screen,shift)
	check(root.disable_3d,"reacquire after transition")
	cover.free()
	check(not root.disable_3d,"teardown restores view")
	ui.free(); feed.free(); local.free()
	print("MONITOR_HOOD ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)

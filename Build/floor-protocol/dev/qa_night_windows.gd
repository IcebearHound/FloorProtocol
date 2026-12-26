extends SceneTree
## Pure presentation, tested through the actual viewport without user files.
const Plate=preload("res://scripts/registry_loading_plate.gd")
const Lookout=preload("res://scripts/registry_lookout.gd")
var errors=[]
var dir=""
func _initialize():
	call_deferred("run")

func check(condition: bool,label: String):
	if condition: print("PASS ",label)
	else:
		errors.append(label)
		push_error(label)

func capture(label: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(label+".png"))

func hover(glass,at: Vector2i):
	var motion=InputEventMouseMotion.new()
	motion.position=glass.get_global_transform_with_canvas()*(Lookout.center(at)*glass.size/Lookout.SHEET)
	motion.global_position=motion.position
	root.push_input(motion,true)
	await process_frame
	await process_frame
	check(glass.selected and glass.cell==at,"inspected window "+str(at))

func tap(glass,point: Vector2):
	var at=glass.get_global_transform_with_canvas()*(point*glass.size/Lookout.SHEET)
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.position=at; ev.global_position=at; ev.button_index=MOUSE_BUTTON_LEFT; ev.pressed=down
		root.push_input(ev,true)

func run():
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty() or DisplayServer.get_name()=="headless": quit(2); return
	var plate=Plate.new()
	root.add_child(plate)
	var glass=plate.get_node("NightWindows")
	plate.caption.text="正在准备入住 · 读取街区地图"; plate.progress.value=27.
	await process_frame
	check(plate.amount.text=="27%" and glass.mouse_filter==Control.MOUSE_FILTER_IGNORE,"real progress, no mouse capture")
	var ok=true
	for x in 12:
		for y in 11:
			var cell=Vector2i(x,y)
			if Lookout.under(Lookout.center(cell))!=cell: ok=false
	check(ok and Lookout.under(Vector2.ZERO).x<0,"132 projected centers and background")
	await capture("empty")
	await hover(glass,Lookout.START)
	await create_timer(2.5).timeout
	await capture("seventh")
	await hover(glass,Vector2i(8,10))
	await hover(glass,Vector2i(0,0))
	plate.progress.value=68.
	await create_timer(2.5).timeout
	await capture("elsewhere")
	tap(glass,Vector2(99,735))
	check(glass.beat==-1,"progress strip cannot knock")
	tap(glass,Lookout.center(Vector2i(9,8)))
	check(glass.beat==0 and glass.knock_at==Vector2i(9,8) and glass.voices[0].playing,"knock hits the chosen window")
	await hover(glass,Vector2i(6,1))
	await create_timer(.95).timeout
	check(glass.beat==1 and glass.knock_at==Vector2i(9,8),"first answer retains its address")
	await create_timer(.78).timeout
	check(glass.beat==2 and glass.print_on_glass.is_visible_in_tree(),"extra knock reaches the lens")
	await capture("reply")
	await hover(glass,Lookout.START)
	check(glass.print_on_glass.is_visible_in_tree(),"the print follows the lens")
	await capture("reply-seventh")
	plate.hide(); await process_frame
	check(glass.beat==-1 and not glass.print_on_glass.visible and not glass.voices.any(func(v): return v.playing),"leaving kills both the reply and its tail")
	check(not glass.is_processing(),"hidden menu plate is idle")
	plate.show(); await process_frame
	check(glass.is_processing() and glass.steps<=1 and glass.dwell<.5,"a new visit resets the scene")
	tap(glass,Lookout.ORIGIN+Vector2(128,110))
	check(glass.beat==0,"lens accepts a single tap")
	plate.hide()
	await create_timer(1.).timeout
	check(glass.beat==-1,"no reply after a handoff")
	await check_layout()
	quit(0 if errors.is_empty() else 1)

func check_layout():
	# A fixed-size child viewport exercises both letterbox orientations
	# without resizing or moving the user's window.
	var view=SubViewport.new()
	view.disable_3d=true; view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var sheet=Plate.new()
	view.add_child(sheet)
	var exit=sheet.cancel_button
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true
	for area in [Vector2i(1024,768),Vector2i(1920,1080),Vector2i(2560,1080)]:
		view.size=area
		sheet.present("home"); sheet.cancel_label="返回值班室"
		await process_frame
		var corner=sheet.position+sheet.size*sheet.scale
		check(sheet.scale.x==sheet.scale.y and sheet.position.x>=0 and sheet.position.y>=0 and corner.x<=area.x+.5 and corner.y<=area.y+.5,"uniform print inside "+str(area))
		click.position=exit.get_global_transform_with_canvas()*(exit.size*.5)
		check(sheet.targets_exit(click),"scaled return target "+str(area))
		click.position=sheet.glass.get_global_transform_with_canvas()*Lookout.center(Lookout.START)
		check(not sheet.targets_exit(click),"knock misses the return action")
		sheet.present("facility","接待区",true); sheet.cancel_label=""
		check(not sheet.glass.is_processing_input() and not sheet.progress.visible and not sheet.amount.visible and not exit.visible,"transfer has no window input or invented percentage")
	sheet.hide()
	check(not sheet.artwork.is_processing(),"loading sheet size and input")
	view.queue_free()

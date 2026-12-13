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
	plate.hide(); await process_frame
	check(not glass.is_processing(),"hidden menu plate is idle")
	plate.show(); await process_frame
	check(glass.is_processing() and glass.steps<=1 and glass.dwell<.5,"a new visit resets the scene")
	quit(0 if errors.is_empty() else 1)

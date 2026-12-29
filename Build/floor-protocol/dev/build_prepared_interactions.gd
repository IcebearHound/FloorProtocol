extends SceneTree
const Cache=preload("res://scripts/prepared_interactions.gd")
const Contract=preload("res://dev/menu_interactions_contract.gd")
const Output=preload("res://dev/prepared_output_transaction.gd")

func _initialize(): call_deferred("run")

func run():
	if DisplayServer.get_name()=="headless": push_error("Blend shape preparation requires a real renderer"); quit(1); return
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED
	var trial_id="menu-"+str(int(Time.get_unix_time_from_system()))+"-"+str(OS.get_process_id())
	var plan=Output.plan(Cache.PATH,PackedStringArray(),trial_id)
	plan.label="MENU_PREPARATION"
	var error=Output.reserve(plan)
	if not error.is_empty(): push_error(error); quit(1); return
	Cache.recording=true; Cache.data=preload("res://scripts/prepared_interactions_data.gd").new()
	Cache.data.version=Cache.VERSION
	var graph=Contract.build_scene(root)
	for key in Contract.EXPRESSIONS: Cache.data.expressions[key]=Contract.Face.build(key)
	Cache.data.inputs=Cache.inventory()
	Cache.data.boot_media=Contract.boot_media()
	error=Contract.inspect(Cache.data,graph[0],graph[1])
	if error.is_empty():
		if ResourceSaver.save(Cache.data,plan.pending,ResourceSaver.FLAG_COMPRESS)!=OK: error="Could not save prepared menu interactions"
		else: error=Contract.inspect(ResourceLoader.load(plan.pending,"",ResourceLoader.CACHE_MODE_IGNORE),graph[0],graph[1])
	if error.is_empty(): error=Output.promote(plan)
	if error.is_empty():
		print("PREPARED_INTERACTIONS collisions=",Cache.data.collisions.size()," expressions=",Cache.data.expressions.size()," exact_sources=true result=0")
	else: push_error(error)
	graph[0].free()
	Cache.data=null; Cache.checked=false; Cache.recording=false
	quit.call_deferred(0 if error.is_empty() else 1)

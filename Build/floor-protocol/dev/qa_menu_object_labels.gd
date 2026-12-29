extends "res://dev/qa_registry_duty.gd"
## Check actual drawn slips and their pointer targets in screen coordinates.
var measurements=[]
const FOREGROUND=["tv","settings","lamp","mug","pen","clock","new","continue","network","chair","notice","identity","modes","keys","tape"]

func check(ok: bool,message: String):
	checks.append({"label":message,"ok":ok})
	if not ok: failures.append(message); push_error(message)

func bounds(key: String) -> Rect2:
	var first=true; var result=Rect2()
	for mesh in stage.props.items[key].meshes:
		for i in 8:
			var world=mesh.to_global(mesh.get_aabb().get_endpoint(i))
			if stage.camera.is_position_behind(world): continue
			var point=stage.camera.unproject_position(world)
			if first: result=Rect2(point,Vector2.ZERO); first=false
			else: result=result.expand(point)
	return result

func begin():
	await open_office()
	move(Vector2(-1,-1))
	await key(KEY_V); await settle(.8)
	stage.set_process(false)
	stage.pointer_mode=false; stage.select("")
	stage.object_labels.reset_layout()

func pose(id: String,pointer: Vector2,drawer: String="",sidebar: bool=false):
	stage.drawer_inspecting=drawer!=""
	stage.props.set_drawer_open(stage.drawer_inspecting,false)
	stage.navigation.exploring=not sidebar
	stage.navigation.openness=1. if sidebar else 0.
	stage.navigation.room_emphasis=0. if sidebar else 1.
	stage.navigation.set_menu_input(sidebar)
	stage.navigation.apply_pose(); stage.navigation.panel.visible=sidebar
	stage.atmosphere.drawer(stage.drawer_inspecting)
	stage.object_labels.reset_layout()
	stage.select(drawer)
	for i in 120: stage.update_view(1./60.,pointer)
	stage._layout_objects()
	await frames(3)
	var entries=stage.object_labels.entries
	var labels={}
	var occupied=[]
	for k in stage.object_labels.NAMES:
		var b=entries[k]
		if not b.visible or b.marker: continue
		var rect=b.get_global_rect()
		labels[k]=[rect.position,rect.size]
		check(root.get_visible_rect().encloses(rect),id+" / name fits: "+k)
		for other in FOREGROUND:
			if not stage.props.items[other].node.is_visible_in_tree(): continue
			check(not rect.intersects(bounds(other)),id+" / name "+k+" keeps "+other+" clear")
		for previous in occupied: check(not rect.intersects(previous),id+" / separate names: "+k)
		occupied.append(rect)
		check(stage.pointer_target(rect.get_center())==k,id+" / name points to "+k)
	check(labels.size()==(1 if sidebar else 2 if drawer!="" else 7),id+" / expected unobscured names")
	if sidebar: check(labels.has("tape"),id+" / the soundtrack is visible without entering exploration")
	var start=Time.get_ticks_usec()
	for i in 20: stage._layout_objects()
	measurements.append({"view":id,"layout_ms":(Time.get_ticks_usec()-start)/20000.,"labels":labels})
	await shot(id)

func finish_report(title: String):
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"measurements":measurements},"  "))
	print(title," checks=",checks.size()," failures=",failures.size())
	if not failures.is_empty(): quit(1); return
	game.request_quit()

func run():
	await begin()
	await pose("01-room-center",Vector2.ZERO)
	await pose("02-look-left",Vector2(-.45,-.35))
	await pose("03-look-right",Vector2(.45,.35))
	await pose("04-sidebar",Vector2.ZERO,"",true)
	await pose("05-drawer-identity",Vector2.ZERO,"identity")
	await pose("06-drawer-modes",Vector2.ZERO,"modes")
	for corner in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(-.5,.5),Vector2(.5,.5)]:
		await pose("corner-"+str(corner),corner)
	for dimensions in [Vector2i(1280,720),Vector2i(1024,768),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=dimensions; await frames(4)
		await pose("room-"+str(dimensions.x),Vector2.ZERO)
	finish_report("LABEL_QA")

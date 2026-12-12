extends Node

var game: Node
var report: Array=[]
var failed=0

func _ready():
	game.start_solo()
	game.director.automatic=false
	game.hud.rules_visible=false
	game.state.rules=[]
	game.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var p=game.local_player
	for key in game.world.doors:
		p.position=Vector3(0,0,game.world.targets[key].position.z)
		game.request_action("door",key)
	await get_tree().create_timer(.7).timeout
	game._build_navigation()
	game.state.case_ground=true
	game.state.case_pos=Vector3(0,0,10)
	game.director.update_case_target()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var origin=game.reachable_cell(Vector3(0,0,12.5))
	for key in game.world.targets:
		var target=game.world.targets[key]
		var candidates: Array=[]
		for x in range(-6,7):
			for z in range(-6,7):
				var cell=Vector2i(roundi(target.position.x*2)+x,roundi(target.position.z*2)+z)
				if not game.nav.is_in_boundsv(cell) or game.nav.is_point_solid(cell): continue
				var pos=Vector3(cell.x*.5,0,cell.y*.5)
				var distance=Vector2(pos.x-target.position.x,pos.z-target.position.z).length()
				if distance<.65 or distance>2.7: continue
				candidates.append({"cell":cell,"pos":pos,"distance":absf(distance-1.65)})
		candidates.sort_custom(func(a,b): return a.distance<b.distance)
		var found=false
		var approach=Vector3.ZERO
		var steps=0
		for candidate in candidates:
			var path=game.nav.get_id_path(origin,candidate.cell)
			if path.is_empty(): continue
			p.position=candidate.pos
			p.velocity=Vector3.ZERO
			var offset=target.position-(p.position+Vector3(0,1.64,0))
			p.yaw=atan2(-offset.x,-offset.z)
			p.pitch=atan2(offset.y,Vector2(offset.x,offset.z).length())
			p.rotation.y=p.yaw
			p.camera.rotation.x=p.pitch
			if not game._near(p,key,3) or p.aim_target()!=key: continue
			found=true
			approach=candidate.pos
			steps=path.size()
			break
		if not found: failed+=1
		report.append({"key":key,"title":target.title,"reachable_by_navigation":found,"visible_to_real_interaction_raycast":found,"approach":[approach.x,approach.y,approach.z],"path_steps":steps})
		print("FACILITY_", "PASS " if found else "FAIL ",key)
	# Door collision must actually close the same doorway that navigation closes.
	for key in game.world.doors:
		p.position=Vector3(0,0,game.world.targets[key].position.z)
		game.request_action("door",key)
	await get_tree().create_timer(.7).timeout
	for key in game.world.doors:
		var pos=game.world.targets[key].position
		var blocked=not game.clear_line(Vector3(0,1.3,pos.z),Vector3(signf(pos.x)*3.2,1.3,pos.z))
		var nav_blocked=game.nav.is_point_solid(Vector2i(roundi(pos.x*2),roundi(pos.z*2)))
		report.append({"key":key+"_closed","physical_blocked":blocked,"navigation_blocked":nav_blocked})
		if not blocked or not nav_blocked: failed+=1
		print("FACILITY_", "PASS " if blocked and nav_blocked else "FAIL ",key,"_closed")
	var path="res://qa/facility-report.json"
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"):
		DirAccess.make_dir_recursive_absolute(OS.get_environment("FLOOR_PROTOCOL_QA_DIR"))
		path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("facility-report.json")
	var file=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":report,"failed":failed},"  "))
	print("FACILITY_COMPLETE failed=",failed," checked=",report.size())
	get_tree().quit(0 if failed==0 else 1)

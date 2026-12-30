extends Node

const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Counterfoil=preload("res://scripts/campaign/safe07_underprint.gd")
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
	p.set_physics_process(false)
	# Isolate the open-leaf reach survey from host lock permission and
	# pressure cycles (the latter are walked in qa_safe07_facility).
	for key in game.world.doors:
		game.world.doors[key].opened=true
		game.state.doors[key]=true
	await get_tree().create_timer(.7).timeout
	game._build_navigation()
	game.state.case_ground=true
	game.state.case_pos=Vector3(0,0,10)
	game.director.update_case_target()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var origin=game.reachable_cell(Vector3(0,0,12.5))
	for key in game.world.targets:
		if key in Counterfoil.KEYS or key==Counterfoil.PALM or key in Counterfoil.October.COPIES: continue # covered from B4 by qa_safe07_section
		var target=game.world.targets[key]
		var candidates: Array=[]
		for x in range(-6,7):
			for z in range(-6,7):
				var cell=Vector2i(roundi(target.position.x*2)+x,roundi(target.position.z*2)+z)
				if not game.nav.is_in_boundsv(cell) or game.nav.is_point_solid(cell): continue
				var pos=Levels.ground(cell.x*.5,cell.y*.5)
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
	# The survey keeps operable doors in the same graph. Verify both
	# states on each leaf's own normal, including the through-lift sill.
	p.position=game.world.layout.SPAWN
	var open_rays={}
	for key in game.world.doors:
		var d=game.world.doors[key]
		var at=d.root.global_position+Vector3.UP*1.3
		var reach=d.root.global_basis.x*.83
		open_rays[key]=game.clear_line(at-reach,at+reach)
		d.opened=false
		game.state.doors[key]=false
	await get_tree().create_timer(.7).timeout
	for key in game.world.doors:
		var d=game.world.doors[key]
		var at=d.root.global_position+Vector3.UP*1.3
		var reach=d.root.global_basis.x*.83
		var blocked=not game.clear_line(at-reach,at+reach)
		var ok=open_rays[key] and blocked
		report.append({"key":key+"_closed","physical_blocked":blocked,"clear_while_open":open_rays[key]})
		if not ok: failed+=1
		print("FACILITY_", "PASS " if ok else "FAIL ",key,"_closed")
	var path="res://qa/facility-report.json"
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"):
		DirAccess.make_dir_recursive_absolute(OS.get_environment("FLOOR_PROTOCOL_QA_DIR"))
		path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("facility-report.json")
	var file=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":report,"failed":failed},"  "))
	print("FACILITY_COMPLETE failed=",failed," checked=",report.size())
	get_tree().quit(0 if failed==0 else 1)

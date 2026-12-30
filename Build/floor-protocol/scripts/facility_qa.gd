extends Node

const Probe=preload("res://scripts/section_probe.gd")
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
	await get_tree().create_timer(.95).timeout
	game._build_navigation()
	Probe.offer_contacts(game)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for key in game.world.targets:
		var target=game.world.targets[key]
		var spot=Probe.find(game,key)
		var found=not spot.is_empty()
		var approach=spot.get("pos",Vector3.ZERO)
		var steps=spot.get("steps",0)
		if not found: failed+=1
		report.append({"key":key,"title":target.title,"section":Probe.aisle(key),"reachable_by_navigation":steps>0,"physically_reachable":found,"visible_to_real_interaction_raycast":found,"approach":[approach.x,approach.y,approach.z],"path_steps":steps})
		print("FACILITY_", "PASS " if found else "FAIL ",key)
	# The survey keeps operable doors in the same graph. Verify both
	# states on each leaf's own normal, including the sealed survey panels.
	p.position=game.world.layout.SPAWN
	var open_rays={}
	for key in game.world.doors:
		var d=game.world.doors[key]
		var at=d.root.global_position+Vector3.UP*1.3
		var reach=d.root.global_basis.z*.83
		open_rays[key]=game.clear_line(at-reach,at+reach)
		d.opened=false
		game.state.doors[key]=false
	await get_tree().create_timer(.95).timeout
	for key in game.world.doors:
		var d=game.world.doors[key]
		var at=d.root.global_position+Vector3.UP*1.3
		var reach=d.root.global_basis.z*.83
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

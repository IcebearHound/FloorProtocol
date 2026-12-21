extends "res://dev/qa_five_day_continuous.gd"
## Start on the regular D5-02 checkpoint, examine the workshop, return
## the camera to the player, then walk over, pull F, take E and read R.
const POSITIONS=[
	["porch",Vector3(-.621,1.918,7.534),Vector3(-1.387,3.224,6.71)],
	["guard",Vector3(-5.37,2.296,-3.999),Vector3(-5.04,3.4,-3.266)],
	["utility",Vector3(-4.458,1.52,-.574),Vector3(-7.206,1.172,-3.02)],
	["worktop",Vector3(-5.89,1.48,-3.12),Vector3(-7.461,1.32,-3.43)],
	["pruning",Vector3(-5.99,1.45,-.911),Vector3(-7.15,1.04,-.03)],
	["hose",Vector3(-5.755,1.258,1.77),Vector3(-7.293,.887,1.748)],
	["ladder",Vector3(-4.629,1.45,2.486),Vector3(-7.399,1.265,3.87)],
	["rims",Vector3(-5.881,.572,-5.78),Vector3(-7.104,.519,-5.567)],
	["steel",Vector3(-6.189,.984,-6.153),Vector3(-7.182,.394,-6.46)],
	["grass",Vector3(-5.514,1.39,-4.797),Vector3(-7.05,.417,-5.334)]
]
var closed_file: Transform3D
var closed_rail: Transform3D
var cabinet_rig
var ticket: Node3D
var file: Node3D

func route():
	await step(15)
	var home=c.map.get_node("Buildings/HouseA")
	var shell=c.map.get_node("Buildings/A02")
	var u=c.five_day.underground
	cabinet_rig=c.wardrobe.cabinets.rig(u.CABINET)
	file=u.archive
	if not check(file.get_parent()==cabinet_rig.drawers[0].node and file.has_node("Fold") and cabinet_rig.has_node("SidePressings"),"blue file attached to the original steel drawer"): return
	ticket=cabinet_rig.drawers[0].node.get_node("TicketRail")
	closed_rail=ticket.global_transform
	closed_file=file.global_transform
	var bottom=file.get_node("FolderBack")
	var cover=cabinet_rig.global_transform.affine_inverse()*bottom.global_transform*bottom.get_aabb()
	var gap=cover.position.y-preload("res://scripts/campaign/tool_chest.gd").LIP
	print("TOOL_WALL gap=",gap*1000.," extents=",cover," cabinet=",cabinet_rig.size," at=",home.to_local(cabinet_rig.global_position))
	if not check(absf(gap)<.001,"felt supports the file within one millimetre"): return
	var models=home.get_node("GardenRack")
	var replaced=true
	for key in preload("res://scripts/campaign/garden_rack.gd").RELIEF+["Tool_Cabinet","Tool_Table","Tool_Table_01","Table_01"]:
		var original=shell.get_node(key)
		if original.is_visible_in_tree(): print("TOOL_WALL duplicate ",key," layer=",original.layers)
		replaced=replaced and not original.is_visible_in_tree()
	# Runtime shadow batching adds invisible helpers as siblings of the
	# four render meshes. Count the actual articles, not those duplicates.
	var parts=[]
	for node in models.get_children():
		if not node.get_meta("static_shadow_batch",false) and node.name!=&"FloorContacts" and node is MeshInstance3D and node.is_visible_in_tree() and node.mesh and node.mesh.get_surface_count()>0:
			parts.append(str(node.name))
	print("TOOL_WALL articles ",parts)
	if not check(replaced and parts==["Rungs","Hoses","Gardening","GrassCutter"] and home.get_node("BenchWorks/FittedTools").is_visible_in_tree(),"relief replaces the original flat tools and hard-edged coils"): return
	var slab=home.get_node("HomeLighting/HomeMemory/GarageFinish").global_position.y
	for node in [models.get_node("GrassCutter"),models.get_node("Rungs"),models.get_node("Gardening"),home.get_node("BenchWorks/FittedTools"),cabinet_rig.get_node("SidePressings")]:
		var h=(node.global_transform*node.get_aabb()).position.y-slab
		print("TOOL_WALL sole ",node.name," ",h*1000.)
		check(absf(h)<.003,"stands on the finished concrete: "+str(node.name))
	var mode=game.process_mode
	game.process_mode=Node.PROCESS_MODE_DISABLED
	var lens=p.camera
	var save=lens.global_transform
	var f=c.home_lighting.fixtures.home_light_garage
	var on=f.bench.beam.visible
	for row in POSITIONS:
		lens.global_position=home.to_global(row[1]); lens.look_at(home.to_global(row[2]))
		if row[0]=="utility":
			c.home_lighting.present(f,false)
			check(not f.bench.beam.visible and f.bench.tube.emission_energy_multiplier==0.,"the switched-off tube and its beam go dark together")
			for j in 6: await process_frame
			await capture_endpoint("unlit")
			c.home_lighting.present(f,true)
			check(f.bench.beam.visible and f.bench.tube.emission_energy_multiplier>0.,"garage circuit also lights the bench")
		for j in 7: await process_frame
		await capture_endpoint(row[0])
	c.home_lighting.present(f,on)
	lens.global_transform=save; game.process_mode=mode
	await super.route()

func aim(target: Node3D):
	await super.aim(target)
	if not is_instance_valid(file) or not file.visible or target!=file.get_node("FolderFront"): return
	var run=closed_file.origin.distance_to(file.global_position)
	var shift=file.global_position-closed_file.origin
	var error=ticket.global_position.distance_to(closed_rail.origin+shift)
	print("TOOL_WALL run=",run," ticket_mm=",error*1000.," pickup=",c.aim())
	check(run>.325 and error<.001,"physical file, tray and handle follow the same carriage")
	await capture_endpoint("file-open")

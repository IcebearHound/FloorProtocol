extends RefCounted
## One-time assembly of the three-storey hospital; ground-floor gameplay stays in its frame.
const ADDITION="res://scenes/neighborhood/hospital_upper.scn"
const NAVIGATION="res://assets/huaiyin-v6-navigation-hospital.res"
const Fit=preload("res://scripts/campaign/clinic_fit.gd")
const Architecture=preload("res://scripts/campaign/huaiyin_hospital_architecture.gd")
static func contains(map: Node3D,position: Vector3) -> bool:
	var hospital=map.get_node_or_null("Buildings/B01")
	if not hospital or not map.has_meta("hospital_refinement"): return false
	var local=hospital.to_local(position)
	return absf(local.x)<12 and absf(local.z)<10 and local.y>-.35 and local.y<7.6
static func apply(map: Node3D,loading=null,ticket: int=0):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	if not map.has_meta("hospital_refinement"): mount(map)
	if loading and loading.preloading and not loading.foreground_claimed:
		await loading.next_work_frame(ticket)
		if ticket!=loading.generation: return
	Architecture.apply(map)
	await Fit.apply(map,loading,ticket)

static func mount(map: Node3D):
	var visual=map.get_node("Buildings/B01")
	var removed=[]
	for node in visual.get_children():
		if node.get_meta("source_node","")=="Ceiling_Tile" and absf(node.position.x)<2 and node.position.z<0:
			removed.append(str(node.name)); node.free()
		elif node.get_meta("source_node","")=="Tile_Wall_Doorway_1" and absf(node.position.x)<2 and node.position.z>9.9:
			# The pair of narrow imported doorframes had an uneven threshold and
			# a centre pillar. Replace them with the accessible lobby entrance.
			node.free()
	var addition=load(ADDITION).instantiate(); visual.add_child(addition)
	# The unopened reserve case and the nurse's sample own the near desk.
	# Move the stationary stock carton to the reception desk, keeping the
	# two printed paper labels legible and both player work surfaces clear.
	addition.get_node("Med_1").position+=Vector3(-12.3,0,1.3)
	for pair in [["Med_9",.11,.31],["Med_18",.13,-.16]]:
		var jar=addition.get_node(pair[0])
		var model=preload("res://scripts/campaign/field_clinic.gd").medicine()
		jar.get_node(pair[0]).free()
		jar.add_child(model)
		jar.scale=Vector3.ONE*(float(pair[1])/.132)
		jar.position.y=1.048+float(pair[1])*.5
		jar.rotation.y=-1.12+float(pair[2])
	# Face the north road. The old south entrance faced the neighbouring
	# apartment wall across a narrow service alley. Rotate gameplay with it.
	visual.rotate_y(PI)
	map.get_node("Buildings/Hospital").rotate_y(PI)
	for path in ["CivicJobs/hospital0","CivicJobs/hospital1"]:
		var job=map.get_node(path)
		job.position=visual.position+Basis(Vector3.UP,PI)*(job.position-visual.position)
		job.rotate_y(PI)
	map.set_meta("hospital_refinement",{"revision":1,"removed_ceiling_tiles":removed,"floor_count":3,"front":"north road"})

static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var region=map.get_node_or_null("Navigation")
	if region and ResourceLoader.exists(NAVIGATION): region.navigation_mesh=load(NAVIGATION)

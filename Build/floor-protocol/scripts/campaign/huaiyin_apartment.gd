extends RefCounted
const FLOORS=7
const OCCUPIED_UNITS=[101,102,103,201,202,203]
static func occupied(level: int,index: int) -> bool:
	return (level+1)*100+index+1 in OCCUPIED_UNITS
const STOREY=4.0
const ORIGIN=Vector3(-43.895,.15,-20.385)
const LIFT=Vector3(1.3,0,-4.65)
const LIFT_VOID=Rect2(-1.3,-6.25,5.2,2.95)
const STAIR_VOID=Rect2(6.65,-5.9,3.65,6.2)
const STAIR_BOTTOM=Vector3(7.5,.04,.5)
const STAIR_TOP=Vector3(9.35,.04,.5)
const FACADE="res://assets/apartment_facade_openings.res"
const INTERIOR="res://scenes/neighborhood/apartment_interior.scn"
const NAVIGATION="res://assets/huaiyin-v6-navigation-apartment.res"
const ROOMS=[Rect2(-10.31,-4.31,8.31,7.96),Rect2(-10.31,3.65,8.31,9.66),Rect2(1.15,2.8,9.16,6.15),Rect2(-1.31,-13.31,11.62,6.26)]
static func entry(index: int,level: int) -> Vector3:
	return [Vector3(-2,level*STOREY,0),Vector3(-2,level*STOREY,7),Vector3(1.15,level*STOREY,6.55),Vector3(4.5,level*STOREY,-7.05)][index]
static func resident(index: int,level: int) -> Vector3:
	var p=ROOMS[index].get_center(); return Vector3(p.x,level*STOREY+.04,p.y+1.4)
static func contains(map: Node3D,pos: Vector3) -> bool:
	var at=map.to_local(pos)-ORIGIN
	return at.y>=-.3 and at.y<28 and at.x> -10.5 and at.x<10.5 and at.z> -13.5 and at.z<13.5 and not (at.x< -1.5 and at.z< -4.5)
static func migrate_saved_position(map: Node3D,pos: Vector3,revision: int) -> Vector3:
	if revision>=4 or not contains(map,pos): return pos
	var local=map.to_local(pos)-ORIGIN
	var level=clampi(roundi(local.y/(3.5 if revision<2 else STOREY)),0,FLOORS-1)
	# Use the public lift lobby when old floors, stairs or furniture move.
	return map.to_global(ORIGIN+Vector3(4.7,level*STOREY+.04,1.3))
static func remap_point(at: Vector3) -> Vector3:
	var level=clampi(floori((at.y+.1)/3.2),0,1)
	var unit=clampi(roundi((at.x+8)/8),0,2)
	var offset=at-Vector3(-8+unit*8,level*3.2,-1.3)
	return resident(unit,level)+Vector3(offset.x*.6,offset.y-.04,offset.z*.5)
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("apartment_revision"): return
	var previous=map.get_node("Buildings/NPCResidence"); var old_lift=map.get_node("ResidentialElevator")
	# Other task nodes encode their placement in the old residence frame.
	for group in ["NeighborhoodJobs","CivicJobs"]:
		var jobs=map.get_node_or_null(group)
		if not jobs: continue
		for job in jobs.get_children():
			var action=job.get_node_or_null("Action")
			if not action or action.get_meta("work_building","")!="Buildings/NPCResidence": continue
			var at=previous.transform.affine_inverse()*job.position
			job.position=ORIGIN+remap_point(at); job.basis=Basis.IDENTITY
			var level=clampi(floori((at.y+.1)/3.2),0,1); var index=clampi(roundi((at.x+8)/8),0,2); var b=ROOMS[index]
			action.set_meta("work_bounds",AABB(Vector3(b.position.x,level*STOREY-.2,b.position.y),Vector3(b.size.x,STOREY-.2,b.size.y)))
			if action.has_meta("approach"): action.set_meta("approach",ORIGIN+resident(index,level)-job.position)
			# Place jobs against actual fixtures, not offsets from the retired plan.
			var placements={
				"job_cleaning_0":[Vector3(-5.3,.02,2.8),Vector3(-5.3,.04,1.7),0.0],
				"job_cleaning_2":[Vector3(-5.5,.02,-2.5),Vector3(-5.3,.04,-1.4),0.0],
				"job_repair_0":[Vector3(1.31,.9,7.65),Vector3(2.5,.04,7.65),PI/2],
				"job_repair_1":[Vector3(1.31,.9,8.45),Vector3(2.5,.04,8.35),PI/2],
				"job_plants_0":[Vector3(-9.65,.02,9.5),Vector3(-8.6,.04,9.5),0.0],
				"job_tidying_0":[Vector3(-5.4,4,12.3),Vector3(-5.4,4.04,11.2),0.0],
				"job_radio_0":[Vector3(9.76,4.72,6.6),Vector3(8.6,4.04,6.6),-PI/2]
			}
			if placements.has(str(job.name)):
				var spec=placements[str(job.name)]; job.position=ORIGIN+spec[0]; job.rotation.y=spec[2]
				action.set_meta("approach",job.transform.affine_inverse()*(ORIGIN+spec[1]))
	previous.free(); old_lift.free()
	# The old entrance patch coincided with the foundation and forecourt paving.
	var retired_floor=map.get_node_or_null("District/ApartmentLobbyFloor")
	if retired_floor: retired_floor.free()
	var facade=map.get_node("Buildings/A01/flat_Lshape_large_alt")
	facade.mesh=load(FACADE)
	var packed=load(INTERIOR).instantiate()
	for node in packed.find_children("*","",true,false): node.owner=null
	for child in packed.get_children():
		packed.remove_child(child); (map.get_node("Buildings") if child.name=="NPCResidence" else map).add_child(child)
	packed.free()
	var district=map.get_node("District"); var bounds: AABB=district.get_meta("street_bounds"); bounds.size.y=maxf(bounds.size.y,30-bounds.position.y); district.set_meta("street_bounds",bounds)
	# A solid exterior occluder must never hide the newly occupied interior.
	for key in ["A01","NPCResidence"]:
		var occluder=map.get_node_or_null("BakedOcclusion/Occluder_"+key)
		if occluder: occluder.free()
	map.set_meta("apartment_revision",4); map.set_meta("neighbor_apartments",FLOORS*4)
	if ResourceLoader.exists(NAVIGATION):
		var nav=load(NAVIGATION)
		for key in nav.get_meta("resident_routes",{}):
			var route=map.get_node("ResidentRoutes/Resident"+str(key))
			for child in route.get_children(): child.free()
			for at in nav.get_meta("resident_routes")[key]:
				var marker=Marker3D.new(); marker.position=at; route.add_child(marker)
static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")=="huaiyin-v6" and ResourceLoader.exists(NAVIGATION): map.get_node("Navigation").navigation_mesh=load(NAVIGATION)

extends "res://dev/qa_landing_frame.gd"
## The rail behind the photo is cut out, not nudged toward the player.
## Survey real plaster triangles, including the slanted wall by the ferry.
class Sections extends "res://dev/bedroom_joinery.gd":
	var samples=[]
	func run(x: float,z: float,dx: float,dz: float,landing:=false,slope:=0.,foot:=true,rail:=true):
		super.run(x,z,dx,dz,landing,slope,foot,rail)
		var u=Vector3(dx,0,dz)
		var normal=u.normalized().cross(Vector3.UP)
		var levels=[.054] if foot else []
		if rail: levels.append(.753 if landing else .769)
		for h in levels:
			var start=Vector3(x,FLOOR_Y+h,z)+normal*slope*h
			for d in [.022,.23,.5,.71,.978]:
				samples.append([start+u*d,normal])
func run():
	var visual=load("res://huaiyin_v6/map/prefabs/house.tscn").instantiate()
	var walls=PackedVector3Array()
	var inside=visual.get_node("Home_004")
	add_faces(walls,inside.mesh,inside.transform)
	var wall=tree(walls)
	var test=Sections.new()
	for part in ["west","north","south","passage"]: test.call(part)
	var fitted=preload("res://scripts/campaign/bedroom_paper.gd")
	var timber=fitted.FINISH
	check(timber.get_surface_count()==1 and timber.get_faces()==test.bake().get_faces(),"bake_bedroom.gd: stale or missing joinery")
	var gap=0.
	var count=0
	for pair in test.samples:
		var at=pair[0]; var out=pair[1]
		var hit=wall.intersect_segment(at+out*.033,at-out*.033)
		if hit.is_empty():
			print("UNSUPPORTED ",at); continue
		var distance=at.distance_to(hit.position)
		if distance>.003: print("BAD_WALL ",at," plaster ",hit.position)
		gap=maxf(gap,distance)
		count+=1
	check(count==test.samples.size() and gap<.004,"no rails floating, buried or across openings")
	var casing=tree(timber.get_faces())
	for y in [4.54,4.552,4.565,4.577]:
		for z in [.611,1.18,1.749]:
			check(casing.intersect_segment(Vector3(-2.29,y,z),Vector3(-2.5,y,z)).is_empty(),"leave the original sight edge clear")
	var seat=visual.get_node("Home_018")
	var previous=seat.transform*seat.mesh.get_aabb()
	var joiner=preload("res://scripts/campaign/residential_finish.gd")
	joiner.fit_cots(visual)
	var cover=seat.transform*seat.mesh.get_aabb()
	var rebuilt=preload("res://dev/sill_settee.gd").new().fitted(seat)
	check(cover.position.distance_to(previous.position)+cover.end.distance_to(previous.end)<.0001,"preserve the screen lip and step")
	check(seat.mesh.get_faces()==rebuilt.get_faces(),"bake_settee.gd: stale seat or core")
	check(seat.get_active_material(seat.mesh.surface_find_by_name("Seat")).normal_enabled,"linen overrides the white plaster")
	print("WAINSCOT ",count,"/",test.samples.size()," max gap mm=",gap*1000.," failures=",failures)
	visual.free()
	quit(1 if failures else 0)

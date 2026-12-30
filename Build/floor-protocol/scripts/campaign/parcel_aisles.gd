extends RefCounted
## B07's old bake predates the shelf rows. Repartition only its floor,
## retaining the exact two shared vertices of the pavement entrance.
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const CLEARANCE=.32 # 27 cm capsule plus 5 cm, including the end plates
const FLOOR=Rect2(-5.385,-6.36,9.19,5.77)

static func connect_navigation(map: Node3D,entrance: Transform3D,fixtures: Array):
	var region=map.get_node_or_null("Navigation")
	if not region or not region.navigation_mesh or map.has_meta("parcel_aisles"): return
	var nav: NavigationMesh=region.navigation_mesh
	var to_region=Frame.relative(map,region).affine_inverse()*entrance
	var local=to_region.affine_inverse()
	var vertices=nav.vertices
	var interior={}
	var bounds=AABB(Vector3(-5.78,-.32,-8.),Vector3(9.99,.63,8.))
	for i in vertices.size():
		if bounds.has_point(local*vertices[i]): interior[i]=true
	var outside: Array[PackedInt32Array]=[]
	var entry={}
	for i in nav.get_polygon_count():
		var face=nav.get_polygon(i)
		var room=false
		for index in face:
			if interior.has(index):
				room=true
				break
		if not room:
			outside.append(face)
			continue
		for index in face:
			if not interior.has(index): entry[index]=local*vertices[index]
	if entry.size()!=2:
		push_error("B07: expected the two shared street vertices at the parcel entrance.")
		return
	var mouth=entry.keys()
	mouth.sort_custom(func(a,b): return entry[a].x<entry[b].x)
	var left=entry[mouth[0]].x; var right=entry[mouth[1]].x
	if absf(left+.95)>.05 or absf(right-1.)>.05:
		push_error("B07: the surveyed ramp entrance has changed.")
		return
	# Grid lines continue through adjacent strips, so no aisle junction
	# leaves a T-edge. Split at the foot of the actual 2 m slope as well.
	var xs=[FLOOR.position.x,left,right,FLOOR.end.x]
	var zs=[FLOOR.position.y,-2.,FLOOR.end.y]
	var cuts=[]
	for fixture in fixtures:
		var cut=fixture.grow(CLEARANCE).intersection(FLOOR)
		cuts.append(cut)
		for x in [cut.position.x,cut.end.x]:
			if not xs.any(func(v):return is_equal_approx(v,x)): xs.append(x)
		for z in [cut.position.y,cut.end.y]:
			if not zs.any(func(v):return is_equal_approx(v,z)): zs.append(z)
	xs.sort(); zs.sort()
	var first=vertices.size()
	for z in zs:
		var height=lerpf(Paving.WALK,Paving.BASE,clampf(-z*.5,0.,1.))+.04
		for x in xs: vertices.append(to_region*Vector3(x,height,z))
	for row in zs.size()-1:
		for col in xs.size()-1:
			var centre=Vector2(xs[col]+xs[col+1],zs[row]+zs[row+1])*.5
			if cuts.any(func(cut):return cut.has_point(centre)): continue
			var a=first+row*xs.size()+col
			outside.append(PackedInt32Array([a,a+1,a+1+xs.size(),a+xs.size()]))
	var sill=vertices.size()
	var ramp=first+(zs.size()-1)*xs.size()+xs.find(left)
	vertices.append(to_region*Vector3(left,Paving.WALK+.04,0.))
	vertices.append(to_region*Vector3(right,Paving.WALK+.04,0.))
	outside.append(PackedInt32Array([ramp,ramp+1,sill+1,sill]))
	outside.append(PackedInt32Array([sill,sill+1,mouth[1],mouth[0]]))
	var revised: NavigationMesh=nav.duplicate()
	revised.clear_polygons()
	revised.vertices=vertices
	for face in outside: revised.add_polygon(face)
	region.navigation_mesh=revised
	map.set_meta("parcel_aisles",true)

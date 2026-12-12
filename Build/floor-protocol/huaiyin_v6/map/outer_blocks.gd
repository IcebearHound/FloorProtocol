extends RefCounted
## Pack complete indexed assets by their world bounds; never resize their models.
var b: SceneTree
var previous: Dictionary = {}
var footprints: Dictionary = {}
var paths: Dictionary = {}
var plaza := Rect2()
var district_extent := Rect2()
var west_access := Vector3.ZERO
var north_access := Vector3(0,0.15,-59.7)
const GAP := 3.0

func _init(builder: SceneTree) -> void: b = builder

func box(id: String) -> AABB:
	var n := b.poi.get_node(id) as Node3D
	return n.global_transform*b.bounds_of(n)

func anchor(id: String, at: Vector2, edge: Vector2 = Vector2.ZERO) -> void:
	var n := b.poi.get_node(id) as Node3D
	var bounds := box(id)
	n.position += Vector3(at.x-bounds.position.x-bounds.size.x*edge.x,0,at.y-bounds.position.z-bounds.size.z*edge.y)
	n.set_meta("compact_outer_block",true)
	footprints[id] = rect(box(id))

func rect(bounds: AABB) -> Rect2:
	return Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))

func row(ids: Array, left: float, z: float, back: bool = false) -> void:
	for id: String in ids:
		anchor(id,Vector2(left,z),Vector2(0,1 if back else 0))
		left = box(id).end.x+GAP

func extent() -> Rect2:
	var result := Rect2()
	for n: Node3D in b.poi.get_children():
		if str(n.name) in ["A10","B11"]: continue
		var bounds: AABB = n.global_transform*b.bounds_of(n)
		result = rect(bounds) if result.size==Vector2.ZERO else result.merge(rect(bounds))
	return result

func configure() -> void:
	var before := extent()
	for n: Node3D in b.poi.get_children(): previous[str(n.name)] = n.position
	# Frontage setback is 2.5 m from the outer edge of the existing street sidewalk.
	var west := -68.56
	var east := 48.56
	var north := -60.96
	var south := 64.76
	anchor("B03",Vector2(west,north),Vector2.ONE)
	var cursor := west
	for id: String in ["T03","T02","T01"]:
		anchor(id,Vector2(cursor,box("B03").position.z-GAP),Vector2.ONE)
		cursor = box(id).position.x-GAP
	var north_width := box("B04").size.x+box("B05").size.x+GAP
	row(["B04","B05"],-10-north_width/2,north,true)
	row(["T04","T05","T06"],east,north,true)
	# Keep the west gate approach open between the northern and southern buildings.
	anchor("B01",Vector2(west,-46.5),Vector2(1,0))
	anchor("T18",Vector2(west,box("B01").end.z+GAP),Vector2(1,0))
	anchor("T16",Vector2(west,4.0),Vector2(1,0))
	anchor("T17",Vector2(west,box("T16").end.z+GAP),Vector2(1,0))
	anchor("B02",Vector2(box("T16").position.x-GAP,-4),Vector2(1,0))
	west_access = Vector3(box("B02").position.x-1.7,0.15,-6.75)
	anchor("B09",Vector2(east,-47.5))
	anchor("T15",Vector2(box("B09").end.x+GAP,-10))
	anchor("OriginalSurvivalCamp",Vector2(box("B09").end.x+GAP,20))
	anchor("B08",Vector2(east,box("B09").end.z+GAP+17),Vector2(0,1))
	anchor("T14",Vector2(box("B08").end.x+GAP,box("B09").end.z+GAP))
	anchor("T07",Vector2(west,south),Vector2(1,0))
	var south_ids := ["B07","T08","T09","T10"]
	var south_width := GAP*(south_ids.size()-1)
	for id: String in south_ids: south_width += box(id).size.x
	row(south_ids,-10-south_width/2,south)
	anchor("B06",Vector2(east,south))
	anchor("T11",Vector2(99,south))
	anchor("T12",Vector2(75,box("T11").end.z+GAP))
	anchor("T13",Vector2(55,box("B06").end.z+GAP))
	plaza = Rect2(Vector2(box("B06").end.x,62.26),Vector2(99-box("B06").end.x,31.0))
	var after := extent()
	district_extent = after
	b.world.set_meta("outer_previous_bounds",before)
	b.world.set_meta("outer_compact_bounds",after)
	b.world.set_meta("outer_asset_footprints",footprints)
	b.world.set_meta("outer_neighbor_gap_m",GAP)
	b.audit["outer_compaction"] = {"before_area_m2":before.get_area(),"after_area_m2":after.get_area(),"reduction_percent":(1-after.get_area()/before.get_area())*100,"gap_m":GAP,"moved_assets":footprints.size()}
	var west_end := box("B02").end.x+1.25
	paths = {
		"PATH-1":[Vector2(b.point(713,452).x,north),Vector2(b.point(713,452).x,0)],
		"PATH-2":[Vector2(-55.2,-59.7),Vector2(35.2,-59.7)],
		"PATH-3":[Vector2(box("B04").get_center().x,north),Vector2(box("B04").get_center().x,-59.7)],
		"PATH-4":[Vector2(0,-59.7),Vector2(0,-57.2)],
		"PATH-5":[Vector2(box("B05").get_center().x,north),Vector2(box("B05").get_center().x,-59.7)],
		"PATH-6":[Vector2(west_end,0),Vector2(east,0)],
		"PATH-7":[Vector2(west_end,0),Vector2(west_end,-6.75),Vector2(west_access.x-1.3,-6.75)],
		"PATH-8":[Vector2(47.31,0),Vector2(47.31,box("B08").get_center().z),Vector2(east,box("B08").get_center().z)],
		"PATH-9":[Vector2(0,0),Vector2(0,south)],
		"PATH-10":[Vector2(box("B07").position.x,63.51),Vector2(box("T10").end.x,63.51)],
		"PARK-PATH-1":[Vector2(east,box("B08").position.z-1.3),Vector2(box("T14").position.x-1.5,box("B08").position.z-1.3),Vector2(box("T14").position.x-1.5,51.2)],
		"PARK-PATH-2":[Vector2(box("B09").end.x+1.5,-10),Vector2(box("B09").end.x+1.5,31.5),Vector2(80,31.5)]
	}

func points(path: Dictionary) -> Array:
	var result: Array = []
	if paths.has(str(path.id)):
		for v: Vector2 in paths[str(path.id)]: result.append(Vector3(v.x,0,v.y))
	else:
		for p: Array in path.centerline: result.append(b.point(p[0],p[1]))
	return result

func relocate_decoration(item: Node3D) -> void:
	# Follow nearby complete outer lots, then resolve road/building conflicts.
	var nearest := ""
	var distance := 22.0
	for id: String in footprints:
		var old: Vector3 = previous[id]
		var d := Vector2(item.position.x-old.x,item.position.z-old.z).length()
		if d<distance:
			distance = d
			nearest = id
	if not nearest.is_empty(): item.position += b.poi.get_node(nearest).position-previous[nearest]

func add_frontages(parent: Node3D) -> void:
	var group: Node3D = b.node(parent,"CompactOuterFrontages")
	var back_z := box("B03").position.z-1.5
	var routes := {
		"NorthwestRearLane":[Vector3(box("T01").position.x,0,back_z),Vector3(-67.31,0,back_z),Vector3(-67.31,0,-59.7)],
		"StationRearLane":[Vector3(73.5,0,93.26),Vector3(73.5,0,122.96)],
		"PizzaRearLane":[Vector3(55,0,box("B06").end.z+1.5),Vector3(73.5,0,box("B06").end.z+1.5)]
	}
	for title: String in routes:
		b.revision.ribbon(b.node(group,title),routes[title],2.4)
	for ids: Array in [["B01","T18","T16","T17"],["B03","B04","B05","T04","T05","T06"],["T07","B07","T08","T09","T10","B06","T11"]]:
		for id: String in ids:
			var f: Rect2 = footprints[id]
			var p := f.get_center()
			var a: Vector3
			var z: Vector3
			if id in ["B01","T18","T16","T17"]:
				a = Vector3(f.end.x,0,p.y)
				z = Vector3(-66.06,0,p.y)
			elif id in ["B03","B04","B05","T04","T05","T06"]:
				a = Vector3(p.x,0,f.end.y)
				z = Vector3(p.x,0,-58.46)
			else:
				a = Vector3(p.x,0,f.position.y)
				z = Vector3(p.x,0,62.26)
			b.revision.ribbon(b.node(group,id),[a,z],2.4)

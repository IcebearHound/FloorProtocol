extends RefCounted
const World=preload("res://scripts/campaign/five_day_world.gd")
static func create(map: Node3D,excluded: Array=[]) -> Node3D:
	var group=World.UndergroundOcclusionGroup.new(); map.add_child(group); group.build(map,excluded)
	var triangles=0
	for node in group.get_children(): triangles+=node.occluder.get("indices").size()/3
	group.set_meta("triangles",triangles)
	return group

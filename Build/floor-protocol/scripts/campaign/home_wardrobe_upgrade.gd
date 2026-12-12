extends RefCounted
const Rig=preload("res://scripts/large_wardrobe_rig.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("large_wardrobes"): return
	var group=map.get_node_or_null("Cabinets")
	if not group: return
	var count=0
	for house in Layout.HOUSES:
		for key in [Layout.scoped(house,"wardrobe"),"cabinet_"+house.to_lower()+"_wardrobe_1"]:
			var old=group.get_node_or_null(key.replace(":","_"))
			if not old: continue
			var pose=old.global_transform
			# The bedroom has a sloped ceiling at the old shallow cabinets.
			# Bring the tall frame into the full-height part of the room.
			pose.origin+=pose.basis.z*(1.06-old.size.z+.45)
			old.free()
			var rig=Rig.new(); rig.name=key.replace(":","_"); group.add_child(rig); rig.global_transform=pose; rig.build_large(key)
			if key==Layout.scoped(house,"wardrobe"):
				var home=map.get_node("Buildings/"+house+"/Gameplay")
				home.get_node("WardrobePocket").global_position=rig.inside_position()
				home.get_node("WardrobeReturn").global_position=rig.exit_position()
			count+=1
	map.set_meta("large_wardrobes",count)

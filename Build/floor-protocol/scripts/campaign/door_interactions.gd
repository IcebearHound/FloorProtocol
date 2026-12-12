extends RefCounted
## One authoritative door key, with independent moving and fixed hit surfaces.
static func apply(map: Node3D):
	var targets={}
	for area in map.find_children("*","Area3D",true,false):
		if area.has_meta("campaign_target") and not area.get_meta("door_secondary",false): targets[str(area.get_meta("campaign_target"))]=area
	for pivot in map.find_children("*","Node3D",true,false):
		if not pivot.get_meta("hinge",false) or pivot.has_meta("dual_interaction"): continue
		var key=str(pivot.get_meta("door_key",pivot.name))
		if not targets.has(key): continue
		var original: Area3D=targets[key]
		if pivot.get_meta("door_motion","")=="shutter":
			var paths=[]
			for area in pivot.find_children("*","Area3D",true,false):
				paths.append(original.get_path_to(area)); area.set_meta("interaction_peers",[area.get_path_to(original)])
			original.set_meta("interaction_peers",paths); pivot.set_meta("dual_interaction",true)
			continue
		var moving=pivot.is_ancestor_of(original)
		var extra=original.duplicate() as Area3D
		extra.name="FrameInteraction_"+key.replace(":","_") if moving else "LeafInteraction"
		extra.set_meta("door_secondary",true)
		(pivot.get_parent() if moving else pivot).add_child(extra)
		extra.global_transform=original.global_transform
		# Relative paths survive scene ownership and avoid keeping freed maps alive.
		original.set_meta("interaction_peers",[original.get_path_to(extra)])
		extra.set_meta("interaction_peers",[extra.get_path_to(original)])
		pivot.set_meta("dual_interaction",true)

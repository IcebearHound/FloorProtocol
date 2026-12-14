extends "res://scripts/actor_equipment.gd"
## Retain the visitor's existing mesh, walk cycle and two arm lengths.
var carried=1.
var handle: Vector3

func bind(avatar: Node3D,grip: Vector3=Vector3(.225,1.235,.34)):
	handle=grip
	actor=avatar; rig=avatar.skeleton; name="CollectionGrip"
	for side in ["left","right"]:
		var chain={}
		for i in rig.get_bone_count():
			var tag=avatar.Motion.tag(rig.get_bone_name(i))
			if tag.begins_with(side+"_"): chain[tag.trim_prefix(side+"_")]=i
		if chain.has("arm") and chain.has("hand") and chain.has("forearm"): chains[side]=chain
	rig.add_child(self)
	set_process(false)

func _process_modification_with_delta(_delta: float):
	hand_error=0.
	for side in chains:
		var x=signf(actor.to_local(world_pose(chains[side].arm).origin).x)
		var wrist=Vector3(.245*x,1.016,.044).lerp(Vector3(x*handle.x,handle.y,handle.z),carried)
		solve(side,actor.to_global(wrist))

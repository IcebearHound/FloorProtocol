extends RefCounted
## A local optical assembly, never a collidable or a submitted interaction.
## Each moving part contributes one draw per finish, not one per copy.
## The owning stage sets the visible prefix after placing the active pieces.
static func fit(parent: Node3D,key: String,casting: Mesh,count: int,volume: AABB,distance: float) -> MultiMesh:
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=casting
	batch.instance_count=count
	batch.visible_instance_count=0
	batch.custom_aabb=volume
	var group=MultiMeshInstance3D.new()
	group.name=key
	group.multimesh=batch
	group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	group.visibility_range_end=distance
	group.set_meta("optical_only",true)
	parent.add_child(group)
	return batch

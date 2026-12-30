extends RefCounted
## Only the three rectangular, opaque Quaternius blocks. Keep each native
## cell (including its original/low switch) as the close rendition. The
## renderer resolves the transition separately for every surveillance lens.
const FAMILIES={
	"Scenery_006":preload("res://assets/threshold_lane/sky_006.res"),
	"Scenery_009":preload("res://assets/threshold_lane/sky_009.res"),
	"Scenery_012":preload("res://assets/threshold_lane/sky_012.res")
}
const NEAREST=288.
const MARGIN=14.
const Batches=preload("res://scripts/campaign/city_detail_batches.gd")
const Brick=preload("res://scripts/campaign/walkup_brick.gd")

static func install(map: Node3D,groups: Array):
	var street=map.get_node_or_null("Backdrop/ContinuousNeighborhood")
	if not street or street.has_node("Horizon"): return
	var recipes={}
	for group in groups:
		var source=group[0]
		var block=FAMILIES.get(str(source.name))
		if not block or source.get_parent()!=street or not block.custom_aabb.is_equal_approx(group[2]): continue
		var skin=Brick.clad(source,block.surface_get_material(0),true)
		if skin: map.get_meta("brick_facades").append(skin)
		recipes[source]=[block,group[1],skin]
	if recipes.is_empty(): return
	var holder=Node3D.new()
	holder.name="Horizon"
	street.add_child(holder)
	for node in street.get_children():
		if not node is MultiMeshInstance3D or not node.visible or not node.has_meta("spatial_chunk_source"): continue
		var source=map.get_node_or_null(node.get_meta("spatial_chunk_source"))
		if source not in recipes or not node.multimesh or node.multimesh.mesh not in recipes[source][1]: continue
		if node.visibility_range_begin or node.visibility_range_end or not node.visibility_parent.is_empty(): continue
		if node.material_override or node.material_overlay or node.multimesh.visible_instance_count!=-1: continue
		var view=MultiMeshInstance3D.new()
		view.name=node.name
		view.transform=node.transform; view.layers=node.layers
		view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tile=Batches.variant(node.multimesh,recipes[source][0],node.multimesh.buffer)
		# Match the exact culling extent, not the smaller wall mesh.
		tile.custom_aabb=node.get_aabb()
		view.multimesh=tile
		view.material_override=recipes[source][2]
		# The nearest corner, not just the centre, must clear the last
		# detailed street before swapping an entire cell for 26 faces.
		view.visibility_range_begin=NEAREST+MARGIN+(node.global_basis*tile.custom_aabb.size).length()*.5
		view.visibility_range_begin_margin=MARGIN
		view.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		holder.add_child(view)
		node.visibility_parent=node.get_path_to(view)

extends RefCounted
## Only story roles carry these things. A co-op player wearing the same
## character is not a repairman and never inherits the visitor's clue.
const VEST="res://assets/cast_detail/trades/repair.res"
const FOB="res://assets/cast_detail/trades/nurse.res"
const FIRST="res://assets/cast_detail/trades/gardenia.res"
const RETURN="res://assets/cast_detail/trades/returning.res"

static func dress(actor,path: String):
	var source: MeshInstance3D=actor.detailed_face
	if not is_instance_valid(source) or not source.skin: return
	var kit=load(path) as ArrayMesh
	if not kit or kit.get_meta("costume")!=actor.appearance: return
	var garment=source.get_node_or_null("Trade")
	if not garment:
		garment=MeshInstance3D.new()
		garment.name="Trade"
		source.add_child(garment)
		garment.skeleton=garment.get_path_to(actor.skeleton)
		garment.skin=source.skin
		garment.cast_shadow=source.cast_shadow
		garment.layers=source.layers
		garment.ignore_occlusion_culling=source.ignore_occlusion_culling
		garment.gi_mode=source.gi_mode
		garment.visibility_range_end=18.
		garment.visibility_range_end_margin=2.
	if garment.mesh!=kit: garment.mesh=kit

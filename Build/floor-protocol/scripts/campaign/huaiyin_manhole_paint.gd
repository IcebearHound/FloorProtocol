extends RefCounted
## Projected stencil paint stays in the cover's local frame when it opens.
## No extra geometry, collision, lights, timers or per-frame work are added.
const VERSION=2
const STENCIL=preload("res://assets/environment/manhole-warning/confined-space-stencil-v1.png")
const SHADER=preload("res://assets/environment/manhole-warning/confined_space_paint.gdshader")
const VARIANTS={
	"H":[-5.0,Color(.83,.77,.69)],
	"N":[4.0,Color(.88,.85,.79)],
	"P":[-2.0,Color(.91,.86,.77)],
	"A02_Bathroom":[2.0,Color(.77,.72,.64)],
	"A03_Bathroom":[-3.0,Color(.82,.78,.71)],
	# The lift's rear hinge maps local X to +Z. Read from the boarding side.
	"ServiceWell":[93.0,Color(.85,.78,.68)]
}

static func apply(map: Node3D) -> int:
	var shafts=map.get_node_or_null("AccessShafts")
	if shafts==null: return 0
	var count=0
	for shaft in shafts.get_children():
		var cover=shaft.get_node_or_null("CoverHinge") as Node3D
		if apply_cover(cover,str(shaft.name)): count+=1
	map.set_meta("confined_space_paint_count",count)
	return count

static func apply_cover(cover: Node3D,key: String,refit: bool=false) -> bool:
	if cover==null: return false
	if not refit and cover.get_meta("confined_space_paint",0)==VERSION: return true
	var meshes=[]
	var cover_bounds=AABB()
	for mesh in cover.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or mesh.name=="WoodenPanelThickness": continue
		var box: AABB=cover.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
		cover_bounds=box if meshes.is_empty() else cover_bounds.merge(box)
		meshes.append(mesh)
	if meshes.is_empty(): return false
	var width=minf(cover_bounds.size.x,cover_bounds.size.z)*(.82 if cover.get_meta("cover_type","")=="floorboard" else .74)
	var center=Vector2(cover_bounds.get_center().x,cover_bounds.get_center().z)
	if key=="A02_Bathroom":
		# Reserve the strip between the two bars and the front pedal. The
		# original warning must still be readable with every fitting in place.
		width=.354
		center+=Vector2(.052,.182)
	var size=Vector2(width,width*float(STENCIL.get_height())/STENCIL.get_width())
	var variant=VARIANTS.get(key,[0.0,Color(.86,.81,.73)])
	var angle=deg_to_rad(float(variant[0]))
	for mesh in meshes:
		var material=ShaderMaterial.new()
		material.shader=SHADER
		var frame: Transform3D=cover.global_transform.affine_inverse()*mesh.global_transform
		material.set_shader_parameter("stencil",STENCIL)
		material.set_shader_parameter("mesh_to_cover",frame)
		material.set_shader_parameter("normal_to_cover",frame.basis.inverse().transposed())
		material.set_shader_parameter("paint_center",center)
		material.set_shader_parameter("paint_size",size)
		material.set_shader_parameter("paint_rotation",Vector2(cos(angle),sin(angle)))
		material.set_shader_parameter("surface_floor",cover_bounds.end.y-maxf(.006,cover_bounds.size.y*.35))
		material.set_shader_parameter("paint_tint",variant[1])
		var source=mesh.get_active_material(0) as StandardMaterial3D
		if source and source.normal_enabled and source.normal_texture:
			material.set_shader_parameter("has_surface_normal",true)
			material.set_shader_parameter("surface_normal",source.normal_texture)
			material.set_shader_parameter("surface_normal_depth",source.normal_scale)
			material.set_shader_parameter("surface_uv_scale",Vector2(source.uv1_scale.x,source.uv1_scale.y))
			material.set_shader_parameter("surface_uv_offset",Vector2(source.uv1_offset.x,source.uv1_offset.y))
		# The original cast iron / wood material and all collisions remain.
		mesh.material_overlay=material
	cover.set_meta("confined_space_paint",VERSION)
	return true

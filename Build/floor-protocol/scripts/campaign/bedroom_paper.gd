extends RefCounted
## Keep the household layer and the wall receiver intact. Only the private
## inside face changes, never the shared house asset, roof or street shells.
const BACKING=preload("res://shaders/bedroom_paper.gdshader")
const FINISH=preload("res://assets/after_hours/wainscot.res")
static func dress(home: Node3D,visual: Node3D,layer: int):
	if home.has_node("PictureRail"): return
	var wall=visual.get_node("Home_004") as MeshInstance3D
	var into=home.global_transform.affine_inverse()*wall.global_transform
	for i in wall.mesh.get_surface_count():
		var base=wall.get_active_material(i) as StandardMaterial3D
		if not base or base.resource_name!="PlasterWhite" or not base.albedo_texture: continue
		var lining=ShaderMaterial.new()
		lining.shader=BACKING
		lining.resource_name="ReedPaper"
		lining.set_shader_parameter("to_house",into)
		lining.set_shader_parameter("normals",into.basis.inverse().transposed())
		lining.set_shader_parameter("chalk",base.albedo_texture)
		lining.set_shader_parameter("paper",preload("res://assets/after_hours/reed_roll.png"))
		lining.set_shader_parameter("porcelain",preload("res://assets/fieldwork/jade_porcelain.png"))
		lining.set_shader_parameter("bloom",preload("res://assets/fieldwork/rain_limewash.png"))
		lining.set_shader_parameter("grain",preload("res://scripts/campaign/surface_finish.gd").PLASTER)
		wall.set_surface_override_material(i,lining)
	var rail=MeshInstance3D.new()
	rail.name="PictureRail"
	rail.mesh=FINISH
	rail.layers=layer
	rail.visibility_range_end=28.
	home.add_child(rail)

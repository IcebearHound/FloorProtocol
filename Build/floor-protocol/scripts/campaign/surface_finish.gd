extends RefCounted
## Finish the lit surfaces, not their base colours. These settings are for
## specific imported atlases and the house's own duplicate materials only.
const OAK=preload("res://assets/library/residential_surfaces/Wood006_2K_Normal.jpg")
const WEAVE=preload("res://assets/library/residential_surfaces/Fabric028_2K_Normal.jpg")
const PLASTER=preload("res://assets/library/residential_surfaces/Concrete033_2K_Normal.jpg")
const GLASS=preload("res://shaders/vessel_glass.gdshader")

static func relief(mat: StandardMaterial3D,grain: Texture2D,strength: float):
	mat.normal_enabled=true
	mat.normal_texture=grain
	mat.normal_scale=strength

static func furnishing(mat: BaseMaterial3D):
	if not mat is StandardMaterial3D or mat.normal_enabled or mat.roughness_texture: return
	var key=mat.resource_name
	if key=="Plastic_03" and not mat.albedo_texture:
		# Untextured injection-moulded parts came in as pure white.
		mat.albedo_color=Color("b6b7b2")
		mat.roughness=.51
		mat.metallic_specular=.24
		return
	if not mat.albedo_texture or not mat.albedo_texture.resource_path.begins_with("res://huaiyin_v6/assets/house/"): return
	if key.begins_with("Wood"):
		var siding=key.begins_with("WoodPlanks")
		mat.roughness=.76 if siding and key!="WoodPlanks_01" else .51 if key=="Wood" else .61
		mat.metallic_specular=.30
		relief(mat,OAK,.19 if siding else .11)
	elif key.begins_with("Metal") or key=="Cutlery":
		# Used cookware and brushed trim, not the porcelain and chrome
		# replacements (which already have individual authored finishes).
		mat.metallic=.78
		mat.roughness=.39 if key in ["Metal_01","Metal_03","Metal_08"] else .53
	elif key=="Fabric_15":
		mat.metallic_specular=.18
		mat.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		relief(mat,WEAVE,.31)
	elif key in ["PlasterWhite","ConcreteBare","RooftilesSlate","Ceiling"]:
		mat.roughness=.91
		mat.metallic_specular=.16
		if key=="PlasterWhite":
			# Limewash stays a warm white in the cool sky return.
			mat.albedo_color*=Color("fff7e8")
		relief(mat,PLASTER,.20 if key in ["PlasterWhite","Ceiling"] else .34)
	elif key in ["Marble","Plates"] or key.begins_with("TilesSmall"):
		mat.roughness=.31
		mat.metallic_specular=.32
	elif key in ["Kitchen","Refrigerator","Door","Door_01","Door_02","Ceiling_Fan","Garage_Door","Electronics","Light_switch"]:
		mat.roughness=.49
		mat.metallic_specular=.31

static func vessel(source: Material,shared: Dictionary) -> ShaderMaterial:
	if not shared.has(GLASS):
		var glass=ShaderMaterial.new()
		glass.shader=GLASS
		shared[GLASS]=glass
	# Like the other replacements, keep the imported surface alive until
	# the async mesh pass has flushed its pending render dependencies.
	# Don't use the original as a replacement key: another mesh may use
	# the same import for an opaque part.
	shared.get_or_add("vessel_imports",[]).append(source)
	return shared[GLASS]

static func clothing(part: MeshInstance3D):
	# The PSX figures have a single, hand-coloured skin/clothes atlas.
	# Keep the texels, including faces and the exact first-person sleeve.
	if not part.mesh: return
	for index in part.mesh.get_surface_count():
		var source=part.get_active_material(index) as StandardMaterial3D
		if not source or not source.resource_name.begins_with("Character_") or source.shading_mode!=BaseMaterial3D.SHADING_MODE_PER_PIXEL: continue
		var cloth=source.duplicate()
		cloth.roughness=.76
		cloth.metallic_specular=.29
		cloth.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		cloth.rim_enabled=true
		cloth.rim=.17
		cloth.rim_tint=.71
		part.set_surface_override_material(index,cloth)

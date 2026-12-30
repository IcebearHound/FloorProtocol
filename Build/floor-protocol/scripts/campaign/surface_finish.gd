extends RefCounted
## Finish the lit surfaces, not their base colours. These settings are for
## specific imported atlases and the house's own duplicate materials only.
const OAK=preload("res://assets/library/residential_surfaces/Wood006_2K_Normal.jpg")
const OAK_ROUGH=preload("res://assets/library/residential_surfaces/Wood006_2K_Roughness.jpg")
const WEAVE=preload("res://assets/library/residential_surfaces/Fabric028_2K_Normal.jpg")
const PLASTER=preload("res://assets/library/residential_surfaces/Concrete033_2K_Normal.jpg")
const GLASS=preload("res://shaders/vessel_glass.gdshader")

static func relief(mat: StandardMaterial3D,grain: Texture2D,strength: float):
	mat.normal_enabled=true
	mat.normal_texture=grain
	mat.normal_scale=strength

static func furnishing(mat: BaseMaterial3D):
	if not mat is StandardMaterial3D or mat.normal_enabled or mat.normal_texture or mat.roughness_texture or mat.metallic_texture: return
	var key=mat.resource_name
	if key=="Plastic_03" and not mat.albedo_texture:
		# Untextured injection-moulded parts came in as pure white.
		mat.albedo_color=Color("b6b7b2")
		mat.roughness=.51
		mat.metallic_specular=.24
		return
	if not mat.albedo_texture or not mat.albedo_texture.resource_path.begins_with("res://huaiyin_v6/assets/house/"): return
	if key.begins_with("Wood"):
		var siding=key=="WoodPlanks"
		mat.metallic=0.
		mat.metallic_specular=.28 if siding else .39
		if siding:
			mat.roughness=.76
		else:
			# The 256 px sheet supplies the board layout. Keep the pore
			# normal and varnish in register on the original UVs. The scan
			# averages .53; StandardMaterial multiplies, not replaces it.
			mat.roughness_texture=OAK_ROUGH
			mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
			mat.roughness=.84 if key=="Wood" or key.begins_with("WoodFine") else 1.
		relief(mat,OAK,.39 if siding else .26)
	elif key.begins_with("Metal") or key=="Cutlery":
		# Black and red powder coat are dielectric, not tinted chrome.
		var coated=key in ["Metal_04","Metal_08"]
		mat.metallic=0. if coated else .86
		mat.metallic_specular=.43
		mat.roughness=.38 if coated else .31 if key in ["Metal_03","Cutlery"] else .47
	elif key=="Fabric_15":
		mat.metallic=0.
		mat.roughness=.91
		mat.metallic_specular=.18
		mat.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		relief(mat,WEAVE,.46)
	elif key in ["Plaster","PlasterWhite","ConcreteBare","RooftilesSlate","Ceiling"]:
		mat.metallic=0.
		mat.roughness=.91
		mat.metallic_specular=.16
		if key=="PlasterWhite":
			# Limewash stays a warm white in the cool sky return.
			mat.albedo_color*=Color("fff7e8")
		relief(mat,PLASTER,.29 if key in ["PlasterWhite","Ceiling"] else .41)
	elif key in ["Marble","Plates"] or key.begins_with("TilesSmall"):
		mat.metallic=0.
		mat.roughness=.25 if key in ["Marble","Plates"] else .39
		mat.metallic_specular=.44
	elif key in ["Kitchen","Refrigerator","Door","Door_01","Door_02","Ceiling_Fan","Garage_Door","Electronics","Light_switch"]:
		mat.metallic=0.
		mat.roughness=.37 if key in ["Kitchen","Refrigerator","Light_switch"] else .52
		mat.metallic_specular=.39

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

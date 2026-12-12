extends RefCounted
## Match retained material slots to their surface function; leave source FBX/MAX intact.
const METAL_TEXTURE := "res://huaiyin_v6/map/materials/gate_brushed_metal_v1.png"
const STONE := "res://huaiyin_v6/assets/gatehouse/3d66Model-790846-files-8.jpg"
const LIGHT_STONE := "res://huaiyin_v6/assets/gatehouse/3d66Model-790846-files-1.jpg"

static func restore(source: StandardMaterial3D) -> Material:
	var mat := source.duplicate() as StandardMaterial3D
	var title := source.resource_name
	if title in ["Material #874854289","Material #874854290"]:
		mat.albedo_texture = load(METAL_TEXTURE)
		mat.albedo_color = Color("c7cbcc") if title.ends_with("289") else Color("677173")
		mat.metallic = 0.45 if title.ends_with("289") else 0.65
		mat.roughness = 0.38 if title.ends_with("289") else 0.48
	elif title in ["Material #874854291","Material #874854292"]:
		# The lowest circular/contact surfaces are wheels and rubber strips.
		mat.albedo_color = Color("25292a")
		mat.albedo_texture = null
		mat.metallic = 0.0
		mat.roughness = 0.94
	elif title in ["Material #874854294","Material #874854295","Material #874854296"]:
		mat.albedo_texture = load(LIGHT_STONE if title.ends_with("296") else STONE)
		mat.albedo_color = Color.WHITE
		mat.metallic = 0.0
		mat.roughness = 0.78
		mat.uv1_scale = Vector3(1,1,1)
	elif title in ["Mat3d66-790846-1-8888","Mat3d66-790846-10-2692"]:
		# Booth frames: finish the native solid-color metal with the new grain map.
		mat.albedo_texture = load(METAL_TEXTURE)
		mat.albedo_color = Color("b7bdbd") if title.ends_with("8888") else Color("394751")
		mat.metallic = 0.55
		mat.roughness = 0.42
	else:
		return source
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = false
	mat.set_meta("restored_gate_finish",true)
	return mat

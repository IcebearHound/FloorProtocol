extends RefCounted
## Room-only finishes. Never change imported materials, the album art or the
## source textures used in documents, in the game, or in another preview.
const DAMP=preload("res://assets/library/haunted/surfaces/damp.jpg")
const BRASS=preload("res://assets/fieldwork/old_brass.png")
const STOCK=preload("res://shaders/registry_stock.gdshader")
const TIMBER=preload("res://shaders/registry_timber.gdshader")
const BAKELITE=[
	preload("res://assets/menu_registry/Phone/PhoneBase_Roughness.png"),
	preload("res://assets/menu_registry/Phone/PhoneHandset_Roughness.png")]
enum Print { CARD, NOTICE, FORM, DECK, REEL }

static func _finish(shader: Shader) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter(&"damp",DAMP)
	mat.set_shader_parameter(&"bronze",BRASS)
	return mat

static func stock(kind: Print,dimensions: Vector2,tint: String,texture: Texture2D) -> ShaderMaterial:
	var mat=_finish(STOCK)
	mat.set_shader_parameter(&"kind",kind)
	mat.set_shader_parameter(&"size_m",dimensions)
	mat.set_shader_parameter(&"stock",Color(tint))
	if texture: mat.set_shader_parameter(&"albedo_texture",texture)
	return mat

static func _timber(slab: MeshInstance3D,frame: Transform3D,sideboard: bool):
	var original: StandardMaterial3D=slab.get_active_material(0)
	var wood=_finish(TIMBER)
	wood.set_shader_parameter(&"rest_frame",frame)
	wood.set_shader_parameter(&"sideboard",sideboard)
	wood.set_shader_parameter(&"finish_tint",original.albedo_color if sideboard else Color("a5aba5"))
	wood.set_shader_parameter(&"base_map",original.albedo_texture)
	wood.set_shader_parameter(&"pores",original.normal_texture)
	wood.set_shader_parameter(&"grain",preload("res://assets/fieldwork/ash.png"))
	if sideboard:
		wood.set_shader_parameter(&"varnish",original.roughness_texture)
	else:
		wood.set_shader_parameter(&"cavities",original.ao_texture)
		wood.set_shader_parameter(&"varnish",preload("res://assets/menu_registry/Desk/Desk_Roughness.png"))
		wood.set_shader_parameter(&"palm",preload("res://assets/ui/registry/rain/palm.png"))
	slab.material_override=wood

static func _wear(mat: StandardMaterial3D, key: String, surface: int):
	# The mask softens the detail pass without replacing the original UV
	# islands, normal maps, page edges or the bulb's switched emission.
	mat.detail_enabled=true
	mat.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_mask=DAMP
	mat.detail_albedo=BRASS if key in ["mug","clock","new","continue"] else DAMP
	match key:
		"chair": mat.albedo_color=Color("a0a38a")
		"mug": mat.albedo_color=Color("e2d9bd")
		"clock": mat.albedo_color=Color("e0cfa9")
		"new","continue": mat.albedo_color*=Color("e2d8bd")
		"network":
			mat.albedo_color=Color("fff2d8")
			mat.roughness_texture=BAKELITE[surface]
			mat.roughness=1.

static func apply(props):
	var slab=props.items.desk.meshes[0]
	_timber(slab,slab.transform,false)
	# MenuProps has already given the light switch its own material.
	for entry in props.lamp_materials: _wear(entry.material,"lamp",0)
	for key in ["chair","cabinet","mug","pen","clock","new","continue","network","settings"]:
		for mesh in props.items[key].meshes:
			if key=="cabinet" and mesh.name in [&"CabinetBody",&"FirstDrawerFront"]:
				_timber(mesh,props.items.cabinet.node.global_transform.affine_inverse()*mesh.global_transform,true)
			elif mesh.material_override:
				var mat=mesh.material_override.duplicate()
				_wear(mat,key,0)
				mesh.material_override=mat
			else:
				for surface in mesh.mesh.get_surface_count():
					var mat=mesh.get_active_material(surface).duplicate()
					_wear(mat,key,surface)
					mesh.set_surface_override_material(surface,mat)

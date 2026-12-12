extends RefCounted
## Authoring-only material and mesh preparation. The saved scene contains the
## resulting resources; play never rebuilds meshes or reads the source Library.
const SURF="res://assets/library/residential_surfaces/"
var door_cache={}

func solid(hex: String,roughness: float=.8) -> StandardMaterial3D:
	var m=StandardMaterial3D.new(); m.albedo_color=Color(hex); m.roughness=roughness
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func pbr(set_name: String,scale: float=1.0,tint: String="ffffff") -> StandardMaterial3D:
	var m=solid(tint); var jpg=set_name.contains("2K")
	m.albedo_texture=load(SURF+set_name+("_Color.jpg" if jpg else "_BaseColor.png"))
	m.normal_enabled=true; m.normal_texture=load(SURF+set_name+("_Normal.jpg" if jpg else "_Normal.png")); m.normal_scale=.45
	m.roughness_texture=load(SURF+set_name+("_Roughness.jpg" if jpg else "_ORM.png"))
	m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED if jpg else BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness=1.0
	m.uv1_triplanar=true; m.uv1_world_triplanar=true; m.uv1_scale=Vector3.ONE*scale
	return m

func materials() -> Dictionary:
	var plaster=solid("c7c1ae")
	plaster.normal_enabled=true; plaster.normal_texture=load(SURF+"T_Concrete_Normal.png"); plaster.normal_scale=.12
	plaster.uv1_triplanar=true; plaster.uv1_world_triplanar=true; plaster.uv1_scale=Vector3.ONE*.65
	var wood=pbr("Wood006_2K",.65,"aa8970"); wood.uv1_world_triplanar=false
	var ceiling=plaster.duplicate(); ceiling.albedo_color=Color("c9c9bc")
	var paint=plaster.duplicate(); paint.albedo_color=Color("747e70")
	var steel=solid("515b58",.36); steel.metallic=.72
	var floor=ShaderMaterial.new(); floor.shader=load("res://assets/materials/residential_floor.gdshader")
	floor.set_shader_parameter("wood_color",load(SURF+"Wood006_2K_Color.jpg"))
	floor.set_shader_parameter("wood_roughness",load(SURF+"Wood006_2K_Roughness.jpg"))
	return {"plaster":plaster,"ceiling":ceiling,"paint":paint,"wood":wood,
		"floor":floor,"tile":pbr("T_MarbleFloor",.55,"c9d0c7"),
		"concrete":pbr("Concrete033_2K",.28),"brick":pbr("T_RedBrick",.33,"9eaaa2"),
		"rug":pbr("Fabric028_2K",1.2,"7d776c"),"metal":steel,
		"paper":solid("cec9b5"),"trim":solid("635b4e"),"grout":solid("45534d"),
		"ceramic":solid("bcc6bf",.28),"black":solid("171e1c",.55)}

func finish_furniture(node: Node,mats: Dictionary):
	if node is MeshInstance3D:
		for i in range(node.mesh.get_surface_count()):
			var source=node.get_active_material(i)
			if not source is StandardMaterial3D: continue
			var label=source.resource_name.to_lower(); var replacement: Material
			if "wood" in label:
				replacement=mats.wood.duplicate(); replacement.uv1_world_triplanar=true
				if "light" in label: replacement.albedo_color=Color("c3b5a4")
			elif "silver" in label or "metal" in label: replacement=mats.metal
			elif "cloth" in label or "fabric" in label or "blanket" in label:
				replacement=mats.rug.duplicate(); replacement.albedo_color=source.albedo_color
			elif "white" in label or "ceramic" in label or "porcelain" in label: replacement=mats.ceramic
			elif "appliance_main" in label:
				replacement=solid("a3aaa2",.4); replacement.metallic=.15
			elif "appliance_trim" in label: replacement=mats.metal
			else:
				replacement=source.duplicate(); replacement.roughness=.65; replacement.metallic=0
			node.set_surface_override_material(i,replacement)
	for child in node.get_children(): finish_furniture(child,mats)

func wooden_leaf(lib,variant: int,wood: Material,metal: Material) -> MeshInstance3D:
	if not door_cache.has(variant):
		var source=lib.instantiate("residential/door"+str(variant))
		var b=lib.bounds(source); var factor=2.2/b.size.y
		var normalize=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),-Vector3(b.get_center().x,b.position.y,b.get_center().z)*factor)
		var out=ArrayMesh.new()
		collect_door(source,normalize,out,wood,metal)
		source.free(); door_cache[variant]=out
	var result=MeshInstance3D.new(); result.mesh=door_cache[variant]; result.name="WoodenLeaf_Door"+str(variant)
	result.rotation.y=-PI/2
	result.set_meta("asset_source","Scene/Doors/Door%s.fbx"%variant)
	result.set_meta("leaf_size",Vector3(.88,2.2,.022))
	return result

func collect_door(node: Node3D,transform_in: Transform3D,out: ArrayMesh,wood: Material,metal: Material):
	var t=transform_in*node.transform
	if node is MeshInstance3D:
		var palette=load("res://assets/library/residential_doors/Texture.png").get_image()
		for surface in range(node.mesh.get_surface_count()):
			var arrays=node.mesh.surface_get_arrays(surface)
			var vertices=arrays[Mesh.ARRAY_VERTEX]; var normals=arrays[Mesh.ARRAY_NORMAL]
			for i in range(vertices.size()):
				vertices[i]=t*vertices[i]; normals[i]=(t.basis.inverse().transposed()*normals[i]).normalized()
			arrays[Mesh.ARRAY_VERTEX]=vertices; arrays[Mesh.ARRAY_NORMAL]=normals
			# Source FBXs use a single palette atlas. Separate blue-grey hardware
			# from neutral painted timber before applying real wood PBR textures.
			var groups=[PackedInt32Array(),PackedInt32Array()]
			var indices=arrays[Mesh.ARRAY_INDEX]; var uv=arrays[Mesh.ARRAY_TEX_UV]
			for i in range(0,indices.size(),3):
				var point=uv[indices[i]]
				var color=palette.get_pixel(clampi(int(point.x*8),0,7),clampi(int(point.y*8),0,7))
				var group=1 if color.b>color.r*1.06 else 0
				for j in range(3): groups[group].append(indices[i+j])
			# Imported tangent lengths reflect FBX scale; generate clean tangents.
			arrays[Mesh.ARRAY_TANGENT]=null
			for group in range(2):
				if groups[group].is_empty(): continue
				var part=arrays.duplicate(); part[Mesh.ARRAY_INDEX]=groups[group]
				var temp=ArrayMesh.new(); temp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part)
				var st=SurfaceTool.new(); st.create_from(temp,0)
				st.generate_tangents(); st.set_material(wood if group==0 else metal); st.commit(out)
	for child in node.get_children():
		if child is Node3D: collect_door(child,t,out,wood,metal)

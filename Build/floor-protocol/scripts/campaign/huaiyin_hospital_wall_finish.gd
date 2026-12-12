extends RefCounted
## B01 floor-zero finish only. Original Walls_1 keeps its atlas, normal and metallic channel.
const ROUGHNESS_PATH:="res://assets/huaiyin-b01-wall-satin-roughness.png"
const BASE_ALBEDO:="res://huaiyin_v6/assets/hospital/hospital_Walls_1_BaseColor.png"
const METALLIC:="res://huaiyin_v6/assets/hospital/hospital_Walls_1_Metallic-Walls_1_Roughness.png"
const NORMALS:="res://huaiyin_v6/assets/hospital/hospital_Walls_1_Normal.png"
const SELECTED_EAST:=[3.0,5.0,7.0,9.0]
const INWARD_EAST:=[-5.0,-3.0,-1.0]
const RETURN_WALL:=[10.3875,11.4625]
const RECIPE_REVISION:=1

static func install(hospital: Node3D,stock: ArrayMesh,continuous: ArrayMesh) -> bool:
	if stock==null or continuous==null or continuous.shadow_mesh!=stock.shadow_mesh:
		return false
	var repairs:=hospital.get_node_or_null("HospitalArchitecture") as Node3D
	if repairs==null: return false
	var accepted:=targets(hospital,SELECTED_EAST,continuous,false)
	var inner:=targets(hospital,INWARD_EAST,stock,false)
	var returns:=targets(repairs,RETURN_WALL,stock,true)
	if accepted.size()!=4 or inner.size()!=3 or returns.size()!=2:
		return false
	var mat:=stock.surface_get_material(0) as StandardMaterial3D
	if (mat==null or mat.resource_name!="Walls_1" or mat.albedo_texture==null or mat.roughness_texture==null
			or mat.metallic_texture==null or mat.normal_texture==null or not mat.normal_enabled
			or mat.albedo_texture.resource_path!=BASE_ALBEDO or mat.metallic_texture!=mat.roughness_texture
			or mat.metallic_texture.resource_path!=METALLIC or mat.normal_texture.resource_path!=NORMALS
			or mat.roughness_texture_channel!=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			or mat.metallic_texture_channel!=BaseMaterial3D.TEXTURE_CHANNEL_BLUE or not is_equal_approx(mat.roughness,1.0)):
		return false
	var visible: Array[MeshInstance3D]=[]
	visible.assign(accepted+inner+returns)
	if not visible.all(func(wall: MeshInstance3D): return wall.material_override==null and wall.get_active_material(0)==mat):
		return false
	# The new source is imported as one real compressed texture, not rebuilt from a live atlas on startup.
	var texture:=load(ROUGHNESS_PATH) as CompressedTexture2D
	if texture==null or texture.get_size()!=Vector2(2048,2048): return false
	var satin:=mat.duplicate(false) as StandardMaterial3D
	satin.resource_name="B01 selected walls · washable satin"
	satin.roughness_texture=texture
	satin.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	# The proven B02 output is also exact for this original Tile_Wall source.
	for wall in inner+returns:
		wall.mesh=continuous
	for wall in visible:
		wall.set_surface_override_material(0,satin)
	hospital.set_meta("hospital_wall_finish",{"revision":RECIPE_REVISION,"surfaces":9,"extra_tbn":5})
	return true

static func targets(parent: Node3D,points: Array,mesh: ArrayMesh,interior_return: bool) -> Array[MeshInstance3D]:
	var matched: Array[MeshInstance3D]=[]
	var east_basis:=Basis(Vector3(0,0,-1),Vector3(1,0,0),Vector3(0,-1,0))
	for point in points:
		var found: MeshInstance3D
		for child in parent.get_children():
			var wall:=child as MeshInstance3D
			if wall==null: continue
			var at:=Vector3(point,0,1.97) if interior_return else Vector3(12,0,point)
			if not wall.position.is_equal_approx(at): continue
			if interior_return:
				if wall.get_meta("hospital_source_part","")!="Tile_Wall" or not wall.name.begins_with("CarePartition"):
					continue
			else:
				if wall.get_meta("source_node","")!="Tile_Wall" or not wall.transform.basis.is_equal_approx(east_basis):
					continue
			if found!=null or wall.mesh!=mesh: return []
			found=wall
		if found==null: return []
		matched.append(found)
	return matched

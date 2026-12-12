extends Node3D
## One narrow, recessed TRAPPED casement; original frame and broken glass.
const SOURCE="Library/AssetPack/Scene/TRAPPED_UE4_MilanDeLaet/Content/asylum/meshes/window.FBX"
const FRAME=preload("res://assets/menu_registry/TRAPPED/TrappedWindowFrame.res")
const GLASS=preload("res://assets/menu_registry/TRAPPED/TrappedWindowGlass.res")
const SCALE=1.0
const APERTURE=Vector2(.78,1.40)
func block(label: String,at: Vector3,dimensions: Vector3,material: Material) -> MeshInstance3D:
	var part=MeshInstance3D.new(); part.name=label; part.position=at
	var mesh=BoxMesh.new(); mesh.size=dimensions; part.mesh=mesh
	part.material_override=material; add_child(part); return part
func build(pane: MeshInstance3D):
	name="WindowJoinery"; transform=pane.transform
	set_meta("source_model",SOURCE)
	var glass=StandardMaterial3D.new()
	glass.resource_name="TRAPPED_OriginalBrokenGlass"
	glass.albedo_texture=preload("res://assets/menu_registry/TRAPPED/textures/glass_color.png")
	glass.albedo_color=Color(.56,.64,.58,.08)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	glass.roughness=.65; glass.metallic_specular=.3
	var frame_material=FRAME.surface_get_material(0).duplicate() as StandardMaterial3D
	frame_material.resource_name="TRAPPED_DampWindowFrame"
	frame_material.albedo_color*=Color(.24,.27,.23)
	frame_material.roughness=.94; frame_material.metallic_specular=.16
	var recess=StandardMaterial3D.new(); recess.resource_name="WindowRecess"
	recess.albedo_color=Color("111715"); recess.roughness=1.0
	recess.albedo_texture=preload("res://assets/menu_registry/Atmosphere/Concrete033_2K_Color.jpg")
	recess.uv1_triplanar=true; recess.uv1_scale=Vector3(2,2,2)
	# Deep shadowed jambs mask the original broad opening. Their back edge meets
	# the wall; the composite remains at the rear, with real parallax in front.
	for side in [-1,1]:
		block("DampJamb%d"%side,Vector3(side*.49,0,.10),Vector3(.14,1.82,.28),recess)
		block("DampLintel%d"%side,Vector3(0,side*.84,.10),Vector3(.84,.14,.28),recess)
	block("WornSill",Vector3(0,-.80,.18),Vector3(1.12,.06,.38),frame_material)
	for index in 1:
		var bay=Node3D.new(); bay.name="TRAPPEDCasement%d"%index
		bay.position=Vector3(0,0,.16)
		bay.scale=Vector3.ONE*SCALE; add_child(bay)
		var frame=MeshInstance3D.new(); frame.name="OriginalFrame"; frame.mesh=FRAME
		frame.material_override=frame_material
		bay.add_child(frame)
		var shards=MeshInstance3D.new(); shards.name="OriginalBrokenGlass"; shards.mesh=GLASS
		shards.material_override=glass; shards.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bay.add_child(shards)
	var brace=block("CrookedLowerBrace",Vector3(.03,-.48,.24),Vector3(.72,.065,.025),frame_material)
	brace.rotation.z=-.13

extends RefCounted
## The original station print sheets. Each crop is measured in source
## pixels, inside its ink rule so mip levels cannot borrow a neighbour's arrow.
const ROUTE=preload("res://assets/fieldwork/huaiyin_signpost.png")
const SERVICE=preload("res://assets/fieldwork/huaiyin_services.png")
const TITLES=preload("res://assets/fieldwork/huaiyin_marquee.png")
const ENTRY=preload("res://assets/fieldwork/huaiyin_portals.png")
const RETURN=preload("res://assets/fieldwork/huaiyin_returns.png")
const FITTINGS=preload("res://assets/fieldwork/huaiyin_fittings.png")
const TRACKSIDE=preload("res://assets/fieldwork/huaiyin_platform.png")

enum { BOARD, TURN, RECEIVE, PLATFORM, RECEPTION, STAIRS, KEEP_OUT, MAINTENANCE,
	NAME, DESK, CONCOURSE, EXIT_A, ARRIVAL, ACCESS, DUTY, MEDICAL, NORTH, EXIT_STREET,
	NORTH_TURN, WALKWAY, CHECK_IN, TOOLBOX, CREST, FIRST_AID, PHONE,
	ADJACENT, STAFF_ONLY, HYDRANT }
const PRINTS={
	BOARD:[ROUTE,0,313], TURN:[ROUTE,313,627],
	RECEIVE:[ROUTE,627,940], PLATFORM:[ROUTE,940,1254],
	RECEPTION:[SERVICE,0,313], STAIRS:[SERVICE,313,627],
	KEEP_OUT:[SERVICE,627,940], MAINTENANCE:[SERVICE,940,1254],
	NAME:[TITLES,0,417], DESK:[TITLES,417,836], CONCOURSE:[TITLES,836,1254],
	# At street level show only the exit, not the concourse behind us.
	EXIT_STREET:[ENTRY,0,251,0,702], EXIT_A:[ENTRY,0,251], ARRIVAL:[ENTRY,251,501], ACCESS:[ENTRY,501,752],
	DUTY:[ENTRY,752,990,0,627], MEDICAL:[ENTRY,752,990,627,1254], NORTH:[ENTRY,990,1254],
	NORTH_TURN:[RETURN,231,548], WALKWAY:[RETURN,548,887], CHECK_IN:[RETURN,0,231],
	TOOLBOX:[FITTINGS,0,273], CREST:[FITTINGS,273,574,0,887],
	FIRST_AID:[FITTINGS,273,574,887,1774], PHONE:[FITTINGS,574,887],
	ADJACENT:[TRACKSIDE,0,524], STAFF_ONLY:[TRACKSIDE,524,887,0,887],
	HYDRANT:[TRACKSIDE,524,887,887,1774],
}

# Printed lens, not a billboard. Plus Z is the front of the housing.
# Keep live train details and credentials on their own original controls.
static func fit(parent: Node3D,key: int,at: Vector3,extent: Vector2,yaw=0.) -> MeshInstance3D:
	var spec=PRINTS[key]
	var dims=Vector2(spec[0].get_size())
	var begin=Vector2(spec[3] if spec.size()>3 else 0,spec[1])+Vector2(7,7)
	var end=Vector2(spec[4] if spec.size()>3 else dims.x,spec[2])-Vector2(7,7)
	var panel=StandardMaterial3D.new()
	panel.albedo_texture=spec[0]
	var offset=begin/dims
	var size=(end-begin)/dims
	panel.uv1_offset=Vector3(offset.x,offset.y,0.)
	panel.uv1_scale=Vector3(size.x,size.y,1.)
	panel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	panel.texture_repeat=false
	panel.albedo_color=Color("bac4be")
	panel.metallic_specular=.22
	panel.roughness=.44
	panel.emission_enabled=true
	panel.emission_texture=spec[0]
	panel.emission=Color("fff7e6")
	panel.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	panel.emission_energy_multiplier=.87
	var lens=MeshInstance3D.new()
	lens.name="StationPrint"+str(key)
	lens.set_meta("station_print",key)
	lens.mesh=QuadMesh.new()
	lens.mesh.size=extent
	lens.material_override=panel
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lens)
	lens.position=at; lens.rotation.y=yaw
	return lens

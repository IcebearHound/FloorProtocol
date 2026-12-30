extends RefCounted
## Printed faces are metre-sized inserts on the actual casings, not billboards.
## Sheets live in the texture cache only while there are prints using them.
const STOCK="res://assets/safe07/printing/%s.png"
const COUNTERS=[0,161,322,481,639,794,948,1102,1254]
const N_COLUMNS=[0,314,628,941,1254]
const N_ROWS=[0,174,349,523,669,820,958,1100,1254]

static func face(host: Node3D,at: Vector3,size: Vector2,sheet: String,region: Rect2i,axes: Basis=Basis.IDENTITY,glow: float=.18) -> MeshInstance3D:
	var print_face=MeshInstance3D.new()
	print_face.name="Print"
	var quad=QuadMesh.new()
	quad.size=size
	print_face.mesh=quad
	print_face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print_face.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	print_face.transform=Transform3D(axes,at)
	var enamel=StandardMaterial3D.new()
	enamel.roughness=.59; enamel.metallic_specular=.18
	enamel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	enamel.texture_repeat=false
	enamel.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	enamel.emission=Color.WHITE
	print_face.material_override=enamel
	change(print_face,sheet,region,glow)
	host.add_child(print_face)
	return print_face

# Each insert has its own finish so a power failure, light strip or proximity
# indicator cannot change the other prints which share its source texture.
static func change(print_face: MeshInstance3D,sheet: String,region: Rect2i,glow: float=.18):
	var atlas: Texture2D
	match sheet:
		"issue": atlas=preload("res://assets/last_service/check_issue.png")
		"landing": atlas=preload("res://assets/last_service/check_landings.png")
		"supper": atlas=preload("res://assets/last_service/check_supper.png")
		"bed_card": atlas=preload("res://assets/last_service/check_patient.png")
		"folio": atlas=preload("res://assets/last_service/check_folio.png")
		"unit": atlas=preload("res://assets/last_service/check_units.png")
		"survey": atlas=preload("res://assets/last_service/check_survey.png")
		"reverse": atlas=preload("res://assets/last_service/check_return_signs.png")
		"notice": atlas=preload("res://assets/last_service/check_notices.png")
		"transom": atlas=preload("res://assets/last_service/check_transom.png")
		"counterfoil": atlas=preload("res://assets/last_service/check_carbon.png")
		"storeys": atlas=preload("res://assets/last_service/check_levels.png")
		"staircases": atlas=preload("res://assets/last_service/check_stair.png")
		"service03": atlas=preload("res://assets/last_service/atrium_service03.png")
		"feeders03": atlas=preload("res://assets/last_service/atrium_feeders03.png")
		_: atlas=load(STOCK%sheet)
	var enamel=print_face.material_override as StandardMaterial3D
	var stock=atlas.get_size()
	# Half a texel inside each trim edge. Never flip the type on a reverse face.
	var start=(Vector2(region.position)+Vector2(.5,.5))/stock
	var span=(Vector2(region.size)-Vector2.ONE)/stock
	enamel.uv1_offset=Vector3(start.x,start.y,0)
	enamel.uv1_scale=Vector3(span.x,span.y,1)
	enamel.albedo_texture=atlas
	enamel.emission_texture=atlas
	enamel.emission_enabled=glow>0.
	enamel.emission_energy_multiplier=glow

static func office(index: int) -> Rect2i:
	return tile([0,768,1536],[0,270,548,796,1024],index)

# Pressed plates: communications, cold, stacks, cameras, the valve pair,
# both fuse stands, two equipment hazards and both faces of the file aisle.
static func plant(index: int) -> Rect2i:
	return tile([0,887,1774],[0,164,325,475,622,762,887],index)

static func strip(cuts: Array,index: int,width: int=1254) -> Rect2i:
	return Rect2i(2,cuts[index]+2,width-4,cuts[index+1]-cuts[index]-4)

static func counter(host: Node3D,at: Vector3,size: Vector2,index: int,axes: Basis=Basis.IDENTITY) -> MeshInstance3D:
	return face(host,at,size,"counters",strip(COUNTERS,index),axes,.47)

# Edges follow the photographed/printed seams, not a uniform division.
static func tile(cols: Array,rows: Array,index: int) -> Rect2i:
	var x=index%(cols.size()-1)
	var y=floori(float(index)/(cols.size()-1))
	return Rect2i(cols[x]+2,rows[y]+2,cols[x+1]-cols[x]-4,rows[y+1]-rows[y]-4)

# 01–12, 07-01–07-08, B-01–B-08, then temperature / inlet / vent / reset.
static func number(host: Node3D,at: Vector3,size: Vector2,index: int,axes: Basis=Basis.IDENTITY,glow: float=.18) -> MeshInstance3D:
	return face(host,at,size,"numbers",tile(N_COLUMNS,N_ROWS,index),axes,glow)

extends "res://scripts/campaign/casting_surface.gd"
## 11 cm bakelite wall plate. Per-circuit pilot and latching paddle; meshes
## are shared across all fourteen plates, including the paired landing.
const BODY=Color("d8cbb1")
const LIP=Color("eae3d0")
const SOCKET=Color("494943")
const SWITCH=Vector3(0,-.006,.025)
const LATCH=.146

func flange():
	# Thin dark gasket across the wall plane, flared front, inset return.
	casting(Vector3(0,0,-.004),Vector3(.109,.19,.023),.012,GLAZE,SOCKET)
	casting(Vector3(0,0,.007),Vector3(.111,.192,.014),.013,GLAZE,BODY)
	casting(Vector3(0,0,.013),Vector3(.106,.186,.011),.012,GLAZE,LIP)
	casting(Vector3(0,-.002,.019),Vector3(.095,.145,.003),.012,GLAZE,BODY)
	casting(Vector3(0,-.002,.020),Vector3(.091,.141,.003),.011,GLAZE,LIP)
	# Recessed, slotted brass fixings age differently from the polymer.
	for side in [-1.,1.]:
		var notch=Vector3(0,.082*side,.019)
		rod(notch,notch+Vector3.BACK*.0004,.0075,SOCKET,GLAZE,22)
		turn(notch,[Vector2(.006,0),Vector2(.0058,.0012),Vector2(.0049,.002),Vector2(.002,.0024),Vector2(0,.0025)],Color.WHITE,COPPER,20,FACE)
		box(notch+Vector3.BACK*.00235,Vector3(.0094,.00145,.0004),INK,GLAZE,Basis(Vector3.BACK,.7*side))
	casting(SWITCH-Vector3.BACK*.0036,Vector3(.071,.11,.0038),.009,GLAZE,Color("988f7e"))
	casting(SWITCH-Vector3.BACK*.003,Vector3(.067,.106,.004),.008,GLAZE,INK)
	casting(Vector3(0,.056,.0212),Vector3(.046,.0118,.0038),.0045,GLAZE,SOCKET)
	# End stops at either side of the axis.
	for x in [-.031,.031]:
		casting(SWITCH+Vector3(x,0,.0009),Vector3(.005,.021,.007),.002,GLAZE,SOCKET)

func paddle():
	casting(Vector3(0,0,.0005),Vector3(.060,.099,.011),.005,GLAZE,BODY)
	casting(Vector3(0,0,.0044),Vector3(.058,.096,.005),.004,GLAZE,Color("f9f2db"))
	# Moulded registration marks and tangential grip lands. No floating text.
	casting(Vector3(0,.029,.0071),Vector3(.0022,.013,.0007),.001,GLAZE,SOCKET)
	turn(Vector3(0,-.029,.007),[Vector2(.0066,0),Vector2(.0063,.0005),Vector2(.0047,.0005),Vector2(.0044,0)],SOCKET,GLAZE,24,FACE)
	for i in 3:
		casting(Vector3(0,(i-1)*.004,.0071),Vector3(.029,.0013,.0014),.0006,GLAZE,BODY)

static func parts() -> Array:
	var plate=new(); plate.flange()
	var lever=new(); lever.paddle()
	var lamp=new(); lamp.casting(Vector3(0,.056,.0232),Vector3(.038,.0068,.0032),.003,GLAZE)
	return [plate.bake(),lever.bake(),lamp.bake()]

static func side_of(source: MeshInstance3D,home: Node3D,bounds: AABB) -> Vector3:
	# The original backing has four points at each depth. The four
	# extra corners forming the inset are all on the accessible side.
	# The sign is independent of the mesh pivot and of the wall's yaw.
	var offset=home.global_transform.affine_inverse()*source.global_transform
	var axis=Vector3.RIGHT if bounds.size.x<bounds.size.z else Vector3.BACK
	var face=0.
	for i in source.mesh.get_surface_count():
		for v in source.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			face+=(offset*v-bounds.get_center()).dot(axis)
	return axis*signf(face)

static func fit(root: Node3D,title: String,models: Array,pilot: Material,layer: int,at: Vector3,front: Vector3) -> MeshInstance3D:
	var flange=MeshInstance3D.new()
	flange.name="Porcelain_"+title
	flange.mesh=models[0]; flange.layers=layer
	flange.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flange.transform=Transform3D(Basis(Vector3.UP.cross(front),Vector3.UP,front),at)
	flange.visibility_range_end=10.
	root.add_child(flange)
	var key=MeshInstance3D.new()
	key.name="Rocker"; key.mesh=models[1]; key.layers=layer
	key.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	key.position=SWITCH; key.rotation.x=LATCH
	key.visibility_range_end=10.
	flange.add_child(key)
	var lens=MeshInstance3D.new()
	lens.name="Locator_"+title; lens.mesh=models[2]; lens.layers=layer
	lens.material_override=pilot; lens.visibility_range_end=10.
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flange.add_child(lens)
	return key

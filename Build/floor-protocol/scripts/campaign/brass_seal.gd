extends "res://scripts/campaign/casting_surface.gd"
## Socket origin at the hub, +Z out of the appliance. The inspection copy
## and the single moving lever share the casting, never the scene node.
static var casting_mesh: ArrayMesh

static func make(layer: int=1,inspection: bool=false) -> Node3D:
	var key=Node3D.new()
	key.name="Held_brass_seal" if inspection else "NightKey"
	var brass=new()
	if casting_mesh==null:
		brass.shape()
		casting_mesh=brass.bake()
	var lever=brass.mount_mesh(key,"Thumbturn",casting_mesh,layer)
	if inspection: lever.rotation.z=-.58
	return key

func shape():
	# Square drive, stepped barrel and the dark groove behind the flange.
	casting(Vector3(0,0,-.007),Vector3(.011,.011,.018),.0014,COPPER)
	turn(Vector3.ZERO,[
		Vector2(0,0),Vector2(.017,0),Vector2(.019,.002),Vector2(.019,.006),
		Vector2(.017,.007),Vector2(.017,.008),Vector2(.0185,.009),
		Vector2(.0185,.019),Vector2(.017,.021),Vector2(.012,.021),
		Vector2(.011,.020),Vector2(0,.020)],LIGHT,COPPER,32,FACE)
	turn(Vector3.ZERO,[Vector2(.0172,.007),Vector2(.0172,.008)],Color("593123"),COPPER,32,FACE)
	turn(Vector3.ZERO,[Vector2(.0108,.0198),Vector2(.0108,.021),
		Vector2(.0095,.0225),Vector2(0,.0225)],Color.WHITE,ZINC,28,FACE)
	box(Vector3(0,0,.02255),Vector3(.020,.002,.00035),Color("352b28"),RUBBER,Basis(Vector3.BACK,.07))

	# The handle stops short of the through-hole; both lips and the inner
	# wall remain visible when turned over under the inventory lens.
	casting(Vector3(0,.033,.012),Vector3(.028,.056,.012),.005,COPPER,LIGHT)
	turn(Vector3(0,.070,.012),[
		Vector2(.014,-.005),Vector2(.014,.005),Vector2(.0128,.0062),
		Vector2(.009,.0062),Vector2(.0077,.005),Vector2(.0077,-.005),
		Vector2(.009,-.0062),Vector2(.0128,-.0062),Vector2(.014,-.005)],LIGHT,COPPER,32,FACE)
	casting(Vector3(0,.037,.018),Vector3(.021,.037,.0016),.0035,RUBBER,Color("78311b"))
	casting(Vector3(0,.037,.0186),Vector3(.0195,.0355,.002),.003,ORANGE,Color("ff6142"))
	for y in [.028,.037,.046]:
		casting(Vector3(0,y,.020),Vector3(.018,.0035,.003),.0015,COPPER,LIGHT)

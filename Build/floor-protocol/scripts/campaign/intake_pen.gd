extends RefCounted
const Fittings=preload("res://scripts/campaign/casting_surface.gd")

static func attach(parent: Node3D,key: String="IntakePen") -> MeshInstance3D:
	var metal=Fittings.new()
	# The tip is the origin; the ferrule, collar and clip stay on one rigid
	# barrel through pickup, writing and set-down, including a paused hold.
	var blue=Color("164555")
	metal.turn(Vector3.ZERO,[Vector2(.0007,0),Vector2(.0014,.004),Vector2(.0048,.013)],Fittings.SHADE,Fittings.METAL,12)
	metal.turn(Vector3.ZERO,[Vector2(.0051,.013),Vector2(.006,.018),Vector2(.006,.063),Vector2(.0056,.111),Vector2(.0063,.118),Vector2(.0063,.143),Vector2(.004,.145)],blue,Fittings.GLAZE,16)
	for y in [.019,.026,.033,.04,.104,.137]:
		metal.turn(Vector3.UP*y,[Vector2(.0064,0),Vector2(.0064,.002)],Fittings.LIGHT if y>.07 else Fittings.SHADE,Fittings.METAL,14)
	metal.rod(Vector3.UP*.142,Vector3.UP*.151,.0042,Fittings.SHADE)
	metal.tube([Vector3(.004,.135,0),Vector3(.009,.134,0),Vector3(.01,.093,0),Vector3(.008,.092,0)],.0017,Fittings.SHADE)
	return metal.attach(parent,key)

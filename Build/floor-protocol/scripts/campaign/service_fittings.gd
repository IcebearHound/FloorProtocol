extends "res://scripts/campaign/prop_surface.gd"
## Small relief on the original story props. One indexed surface per type,
## in the authored pivots, so shelf, hand and inspection cannot drift apart.
static var meshes={}
const CHARCOAL=Color("20282a")
const IRON=Color("526064")
const SILVER=Color("cfdbd5")
const OCHRE=Color("fba846")

static func dress(key: String,model: Node3D):
	if not meshes.has(key) and key=="parts":
		var tin=preload("res://scripts/campaign/casting_surface.gd").new()
		tin.spares()
		meshes[key]=tin.bake()
	if not meshes.has(key):
		var builder=new()
		builder.module_case()
		meshes[key]=builder.finish()
	var relief=MeshInstance3D.new()
	relief.name="Detail"
	relief.mesh=meshes[key]
	model.add_child(relief)

func module_case():
	for x in [-55,55]:
		strip(Vector2(x,-79),Vector2(x,79),3,37,42,IRON)
		strip(Vector2(x,-84),Vector2(x,54),7,87,93,CHARCOAL)
		for z in [-76,47]: disc(Vector2(x,z),3,93,94,SILVER)
	for z in range(-66,19,10):
		strip(Vector2(-34,z),Vector2(34,z),5,89,91,CHARCOAL)
	for x in [-28,-16,-4]: strip(Vector2(x,29),Vector2(x+10,49),5,89,91,OCHRE)

extends RefCounted
## Match the four-sheet stack used by the outlet, palm and tote.
const Folds=preload("res://scripts/tailor_folds.gd")

static func create() -> Node3D:
	var bundle=Node3D.new(); bundle.name="CleanLinen"
	var b=Folds.new()
	var blue=Color("23565c")
	var cotton=Color("fffef1")
	for i in 4:
		var shift=Vector3(.004*(i%2),-.032+.021*i,.008*(i%2))
		b.roll(cotton if i%2 else Color("dde1df"),shift,Vector3(.306,.022,.198),-.037+.029*i,i*1.12,Color("a7bdb4"))
	for x in [-.092,.092]:
		b.bind(x,blue)
		b.stud(Vector3(x,.047,-.006),.0051)
	b.finish(bundle,"Selvedges")
	Folds.laundry_mark(bundle,Vector3(.002,.046,.013),.108,.062,-.02,true)
	return bundle

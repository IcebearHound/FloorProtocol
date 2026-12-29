extends "res://scripts/campaign/residential_mesh.gd"
## A single surface from elbow to nail tips. The two spare UV sets store
## knuckle centres, finger lengths and splay instead of a full Skeleton3D.
## Metres, wrist at zero, fingertips up, back of the hand towards +Z.
var hinge=Vector2.ZERO
var tendon=Vector2.ZERO
const PALE=Color("c8c0ac")
const BRUISE=Color("6d5257")
const PAD=Color("945a52")
const BED=Color("412126")
const NAIL=Color("241a1e")

func point(p: Vector3,n: Vector3,c: Color):
	tool.set_uv(hinge)
	tool.set_uv2(tendon)
	super.point(p,n,c)

# Centre height, X and Z radii, depth offset, skin pigment.
func rings(at: Vector3,profile: Array,sides: int):
	use(PAINT)
	for i in profile.size():
		var a=profile[maxi(i-1,0)]
		var b=profile[mini(i+1,profile.size()-1)]
		var section=profile[i]
		var pigment=section[4]
		for k in sides:
			var r=Vector2.from_angle(k*TAU/sides)
			var axis=Vector3((b[1]-a[1])*r.x,b[0]-a[0],b[3]-a[3]+(b[2]-a[2])*r.y)
			var around=Vector3(-r.y*section[1],0.,r.x*section[2])
			var n=axis.cross(around).normalized()
			var p=at+Vector3(r.x*section[1],section[0],section[3]+r.y*section[2])
			point(p,n,pigment.darkened(.09*absf(r.x)+.047*sin(k*12.+i*7.9)))
		if i: join(count-2*sides,sides)

func digit(at: Vector3,length: float,width: float,splay: float):
	hinge=Vector2(at.x,at.y)
	tendon=Vector2(length,splay)
	var r=width
	var h=length
	rings(at,[
		[-.013,r*.83,r*.8,.0,BRUISE],
		[.0,r*1.16,r*1.04,.0,PALE],
		[h*.08,r*1.05,r,.0,PALE],
		[h*.31,r*.73,r*.78,-.001,PALE],
		[h*.385,r*.94,r*.96,.0,PAD],
		[h*.414,r*.99,r*1.1,.0006,PALE],
		[h*.445,r*.86,r*.87,.0,BRUISE],
		[h*.481,r*.91,r*.9,.0,PALE],
		[h*.62,r*.64,r*.68,-.0006,PALE],
		[h*.68,r*.84,r*.91,.0,PAD],
		[h*.72,r*.82,r*.85,.0,BRUISE],
		[h*.77,r*.67,r*.63,.0,PAD],
		[h*.832,r*.76,r*.89,-.0007,BRUISE],
		[h*.87,r*.64,r*.79,-.001,BED],
		[h*.901,.0002,.0002,-.001,BED]
	],12)
	# Delaminated keratin: the tip projects past the pad and curls under.
	rings(at,[
		[h*.772,.0002,.0002,r*.67,NAIL],
		[h*.80,r*.52,r*.22,r*.68,BED],
		[h*.82,r*.58,r*.27,r*.77,Color("866862")],
		[h*.85,r*.54,r*.26,r*.82,NAIL],
		[h*.92,r*.4,r*.23,r*.68,NAIL],
		[h*.98,r*.21,r*.146,r*.22,Color("51302c")],
		[h,r*.06,r*.07,-r*.26,NAIL]
	],9)

func sculpt() -> ArrayMesh:
	rings(Vector3.ZERO,[
		[-.285,.001,.001,-.005,NAIL],
		[-.27,.043,.042,-.005,NAIL],
		[-.21,.045,.04,-.004,BRUISE],
		[-.174,.038,.036,-.002,PAD],
		[-.12,.031,.029,-.002,PALE],
		[-.067,.029,.023,.0,PALE],
		[-.031,.031,.023,.0,BRUISE],
		[-.026,.034,.024,.0,PALE],
		[-.013,.032,.023,.0,PALE],
		[-.004,.03,.021,.0,PAD],
		[.002,.031,.021,.0,BRUISE],
		[.012,.035,.023,-.001,PALE],
		[.032,.041,.025,-.002,PALE],
		[.062,.046,.02,-.003,PALE],
		[.088,.0465,.017,-.001,PALE],
		[.096,.045,.016,.0,BRUISE],
		[.104,.033,.014,.0,PALE],
		[.109,.0002,.0002,.0,PAD]
	],24)
	for j in 4:
		var x=(j-1.5)*.022
		var path=PackedVector3Array([Vector3(x*.44,-.075,.021),Vector3(x*.36,.005,.0185),Vector3(x*.7,.045,.0185-absf(x)*.095),Vector3(x,.09,.016-absf(x)*.117),Vector3(x,.1,.008)])
		sweep(path,.00194,PALE.darkened(.13),PAINT,6)
	for i in 3:
		var a=.021+i*.021
		sweep([Vector3(-.028,a,-.017),Vector3(-.014,a+.004,-.025),Vector3(.012,a+.009,-.024),Vector3(.033,a+.001,-.016)],.0011,BRUISE,PAINT,6)
	digit(Vector3(-.033,.037,-.004),.107,.014,-.88)
	digit(Vector3(-.032,.096,.003),.138,.0117,-.256)
	digit(Vector3(-.0106,.102,.004),.156,.0114,-.072)
	digit(Vector3(.011,.100,.003),.147,.011,.139)
	digit(Vector3(.032,.09,.0),.114,.0097,.32)
	var mesh=bake()
	mesh.surface_set_material(0,null)
	mesh.custom_aabb=AABB(Vector3(-.18,-.29,-.21),Vector3(.36,.57,.36))
	return mesh

extends RefCounted
## Inner work in millimetres from the two central lip edges of plate 01.
## Each jaw carries its own shallow arch. The enamel is behind the lips;
## only their separation exposes it. Nothing is projected onto the cheek.
const WIDTHS=[[8.36,6.7,5.1,4.1],[5.19,5.8,6.34,5.1]]
const TIPS=[[.0,.79,.26,1.18],[.06,.25,.14,.33]]
const STEPS=10
const HEIGHT=7
var rest=PackedVector3Array()
var stretch=PackedVector3Array()
var normals=PackedVector3Array()
var colors=PackedColorArray()
var triangles=PackedInt32Array()

func vertex(at: Vector3,to: Vector3,n: Vector3,color: Color):
	rest.append(.001*at)
	stretch.append(.001*to)
	normals.append(n.normalized())
	colors.append(color)

func stitch(w: int,h: int,flip: bool):
	var offset=rest.size()-(w+1)*(h+1)
	for i in h:
		for j in w:
			var a=offset+i*(w+1)+j
			var b=a+w+1
			if flip: triangles.append_array([a,a+1,b,b,a+1,b+1])
			else: triangles.append_array([a,b,a+1,a+1,b,b+1])

func tooth(jaw: int,side: int,i: int,x0: float):
	var half=WIDTHS[jaw][i]*.5
	var sign_y=1. if jaw==0 else -1.
	var hue=.97+.036*sin(side*2.+i*7.18)
	for j in HEIGHT+1:
		var t=float(j)/HEIGHT # incisal edge to root
		for k in STEPS+1:
			var u=2.*k/STEPS-1.
			var corner=pow(absf(u),5.)
			var bevel=pow(1.-t,6.)
			var x=side*(x0+half*(1.+u*(.989-.135*bevel-.08*t)))
			var y=sign_y*(9.*t+.35*corner+TIPS[jaw][i]+.093*u*side)
			var z=-3.66-.017*x*x-.86*jaw-.69*corner-.31*bevel+.45*sin(t*PI)
			var normal=Vector3(.034*x+.77*u*side*corner,sign_y*(.31*t-.5*bevel),1.)
			var shade=hue*(1.-.48*corner)*(1.-.68*t)*(1.-.63*smoothstep(7.,22.,absf(x)))
			var ivory=Color("fff4df").lerp(Color("aa8967"),t)*Color(shade,shade,shade)
			var tip=-4.73+.008*x*x+.005*x+(.16 if side>0 else 0.)
			var still=Vector3(x,y+tip+1.44+3.94*jaw,z)
			var held=Vector3(x,y+tip-.87*jaw,z+.53)
			vertex(still,held,normal,ivory)
	stitch(STEPS,HEIGHT,side*sign_y<0.)

func build(jaw: int) -> ArrayMesh:
	for side in [-1,1]:
		var x=.036
		for i in WIDTHS[jaw].size():
			tooth(jaw,side,i,x)
			x+=WIDTHS[jaw][i]
	# Shade the opening through the gap between the two rows. Its edges
	# curl away, under the far canines, on both sides of the mouth.
	if jaw==0:
		for j in 2:
			for i in 33:
				var x=(i-16)*1.44
				var z=-5.04-.0175*x*x
				var p=Vector3(x,(2*j-1)*6.,z)
				var q=p+Vector3(0,-6.5+.008*x*x,0)
				vertex(p,q,Vector3(.036*x,0,1),Color("361c19"))
		stitch(32,1,false)
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=rest
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=triangles
	var target=[]; target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX]=stretch
	target[Mesh.ARRAY_NORMAL]=normals
	var mesh=ArrayMesh.new()
	mesh.add_blend_shape("Grin")
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[target])
	mesh.custom_aabb=AABB(Vector3(-.026,-.02,-.019),Vector3(.052,.038,.023))
	return mesh

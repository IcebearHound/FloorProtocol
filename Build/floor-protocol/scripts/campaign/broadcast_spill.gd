extends MultiMeshInstance3D
## Analytic arcs, wet lobes and a pair of skid marks in a single batch.
## No particles to resimulate on a late join; nothing lands on the HUD.
const LOBES=15
const DROPS=52
const SMEARS=18
var count=0
var last=Vector4(-1,-1,-1,-1)

func _ready():
	var bead=SphereMesh.new()
	bead.radius=.5; bead.height=1.; bead.radial_segments=8; bead.rings=3
	var ink=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo=true
	bead.material=ink
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=bead
	multimesh.instance_count=LOBES+DROPS+SMEARS

func mark(at: Vector3,axes: Vector3,colour: Color,face:=Basis.IDENTITY):
	multimesh.set_instance_transform(count,Transform3D(face*Basis.from_scale(axes),at))
	multimesh.set_instance_color(count,colour)
	count+=1

func present(wound: Vector3,ground: Vector3,age: float,drag: float,spray: float):
	var key=Vector4(ground.x,minf(age,4.),drag,minf(spray,1.4))
	if key==last: return
	last=key; count=0
	var bloom=smoothstep(.23,3.8,age)
	if bloom>0.:
		for i in LOBES:
			var angle=i*2.4
			var offset=Vector3(.47*cos(angle),0,.29*sin(angle))*bloom*i/LOBES
			var width=(.67-.02*i)*bloom
			mark(ground+offset+Vector3.UP*.008,Vector3(width,.011,width*.76),Color("520a10").lerp(Color("880e15"),i*.045))
	for i in DROPS:
		var t=spray-.006*i
		if t<0.: break
		var angle=i*2.4
		var up=.5+2.2*absf(sin(i*3.7))
		var velocity=Vector3(1.8*sin(angle),up,1.5*cos(angle))
		var impact=(up+sqrt(up*up+19.6*wound.y))/9.8
		var radius=.024+.033*absf(sin(i*7.3))
		if t<impact:
			var axis=(velocity-Vector3.UP*9.8*t).normalized()
			var pos=wound+velocity*t-Vector3.UP*(4.9*t*t)
			mark(pos,Vector3(radius,.72*radius,3.1*radius),Color("c31521"),Basis.looking_at(axis))
		else:
			var pos=wound+velocity*impact
			pos.y=.006
			mark(pos,Vector3(radius,.008,1.8*radius),Color("830911"),Basis(Vector3.UP,angle))
	if drag>0.:
		for i in SMEARS:
			var distance=drag*(i+.5)/SMEARS
			var drift=.07*sin(distance*5.)+.063*(2*(i%2)-1)
			var pos=ground+Vector3(drift,.007,-distance)
			mark(pos,Vector3(.13+.11*absf(cos(i)),.009,.16+.8*drag*.12),Color("63070e"))
	multimesh.visible_instance_count=count

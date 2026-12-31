extends MultiMeshInstance3D
## A low, irregular patch on the pavement. No spray into the lens.
const LOBES=12
var last=-1.

func _ready():
	var bead=SphereMesh.new()
	bead.radius=.5; bead.height=1.; bead.radial_segments=8; bead.rings=3
	var ink=StandardMaterial3D.new()
	ink.roughness=.48
	ink.vertex_color_use_as_albedo=true
	bead.material=ink
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=bead
	multimesh.instance_count=LOBES
	multimesh.visible_instance_count=0

func present(age: float):
	var bloom=smoothstep(.18,3.25,age)
	if bloom==last: return
	last=bloom
	for i in LOBES:
		var angle=i*2.4
		var offset=Vector3(.32*cos(angle),0,.18*sin(angle))*bloom*i/LOBES
		var width=(.46-.019*i)*bloom
		var axes=Vector3(width,.006,width*.74)
		var center=Vector3(.27,.005,1.03)+offset
		multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(axes),center))
		multimesh.set_instance_color(i,Color("320e18").lerp(Color("521b1e"),i*.061))
	multimesh.visible_instance_count=LOBES if bloom>0. else 0

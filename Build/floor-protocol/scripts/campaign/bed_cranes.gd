extends Node3D
## A single folded sheet, thread and bell per bed. No triggers: the amber
## strip at the foot of the bed remains the only assignment indicator.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const INK=preload("res://assets/night_round/lucky_paper.png")
const GLOW=preload("res://shaders/lucky_paper.gdshader")
const EYE=Vector3(0,.067,0)
const DROP=1.096
const BRASS=Color("ebb46a")
const RED=Color("bd3a25")
const YAW=[.54,2.72,-.34,3.56,2.62,.42,3.57,-.58]
var lines: Array[MeshInstance3D]=[]
var anchors=PackedVector3Array()
var elapsed=0.

# UVs follow the two halves of the square out to the wing tips. The
# narrow pale facets are real inside-out folds, not drawn lines.
static func leaf(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,light: float,back:=false):
	var n=(c-a).cross(b-a).normalized()
	for v in [a,b,c]:
		st.set_normal(n)
		st.set_color(Color(light,1. if back else 0.,0.))
		st.set_uv(Vector2(.51+v.x*1.18,.44+v.z*1.2+v.y*.84))
		st.add_vertex(v)

static func fold() -> ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chin=Vector3(-.074,-.008,0)
	var rump=Vector3(.089,-.008,0)
	var keel=Vector3(.008,-.049,0)
	var crown=Vector3(-.157,.162,0)
	var nape=Vector3(-.134,.143,0)
	var bill=Vector3(-.219,.109,0)
	var tail=Vector3(.231,.152,0)
	for side in [-1.,1.]:
		var rib=Vector3(.002,-.021,side*.059)
		var lip=Vector3(.002,.004,side*.078)
		var tip=Vector3(.056,.111,side*.306)
		var leading=Vector3(-.089,.009,side*.103)
		var trailing=Vector3(.105,.023,side*.119)
		# Body, wing roots and overlapping belly pleats.
		leaf(st,EYE,chin,rib,.89)
		leaf(st,EYE,rib,rump,.53)
		leaf(st,chin,rib,keel,.68)
		leaf(st,rump,keel,rib,.4)
		leaf(st,keel,Vector3(-.063,-.012,side*.003),Vector3(.008,-.034,side*.038),.74,true)
		leaf(st,lip,chin,rib,.62,true)
		leaf(st,rib,rump,lip,.37,true)
		# Three distinct planes in each wing; a rolled-back cream corner.
		leaf(st,chin,leading,lip,.84)
		leaf(st,lip,leading,tip,.99)
		leaf(st,rump,lip,trailing,.58)
		leaf(st,lip,tip,trailing,.69)
		leaf(st,leading,leading.lerp(lip,.25)+Vector3(0,-.006,0),tip,.95,true)
		# The long taper is creased down the middle at the back.
		var split=Vector3(.052,.01,side*.023)
		leaf(st,rump,tail,split,.87)
		leaf(st,split,tail,EYE,.49)
		leaf(st,rump,split,keel,.59,true)
		# Forward reverse fold of the neck and second reverse at the beak.
		var throat=Vector3(-.046,.004,side*.019)
		var cheek=Vector3(-.161,.139,side*.01)
		leaf(st,throat,nape,EYE,.54)
		leaf(st,chin,throat,cheek,.87)
		leaf(st,throat,nape,cheek,1.)
		leaf(st,chin,keel,throat,.71,true)
		leaf(st,crown,cheek,nape,.76)
		leaf(st,crown,bill,cheek,1.,true)
		leaf(st,cheek,bill,Vector3(-.163,.131,0),.4)
	var m=ShaderMaterial.new()
	m.shader=GLOW; m.set_shader_parameter("stock",INK)
	st.set_material(m)
	return st.commit()

static func hanger() -> ArrayMesh:
	var thread=Cast.new()
	thread.rod(EYE,Vector3.UP*DROP,.002,RED,Cast.PAINT,6)
	# Short bindings on either side of the turned brass slider.
	for y in [.083,.134,DROP-.015]:
		thread.rod(Vector3.UP*(y-.008),Vector3.UP*(y+.008),.005,RED,Cast.PAINT,8)
	thread.turn(Vector3.UP*.106,[Vector2(.006,-.018),Vector2(.012,-.015),Vector2(.014,-.006),Vector2(.012,-.004),Vector2(.012,.004),Vector2(.014,.006),Vector2(.012,.015),Vector2(.006,.018)],BRASS,Cast.METAL,14)
	thread.rod(Vector3.UP*.104,Vector3.UP*.108,.013,RED,Cast.PAINT,14)
	thread.rod(Vector3.UP*-.044,Vector3.UP*-.106,.002,RED,Cast.PAINT,6)
	thread.turn(Vector3.UP*-.114,[Vector2(0,-.016),Vector2(.009,-.013),Vector2(.013,-.008),Vector2(.014,.002),Vector2(.013,.007),Vector2(.008,.012),Vector2(.005,.013),Vector2(.004,.017)],BRASS,Cast.METAL,16)
	for side in [-1,1]:
		thread.tube([Vector3(0,-.072,0),Vector3(.014*side,-.076,.004),Vector3(.022*side,-.086,0),Vector3(.013*side,-.087,-.004),Vector3(0,-.072,0)],.0017,RED,Cast.PAINT)
	return thread.bake()

func hang(beds: Array):
	var sheet=fold()
	var silk=hanger()
	var clamps=Cast.new()
	for i in beds.size():
		var at=Vector3(beds[i].x,3.38,beds[i].z-.205)
		clamps.turn(at,[Vector2(.004,-.012),Vector2(.008,.003),Vector2(.009,.02),Vector2(.034,.036),Vector2(.037,.057),Vector2(.022,.089)],BRASS,Cast.METAL,16)
		var line=MeshInstance3D.new()
		line.name="String%02d"%(i+1)
		line.mesh=silk
		line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line); lines.append(line); anchors.append(at)
		line.position=at-Vector3.UP*DROP
		var bird=MeshInstance3D.new()
		bird.name="Fold"; bird.mesh=sheet
		bird.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		line.add_child(bird)
	clamps.attach(self,"Pins")
	_process(0.)

func _process(delta: float):
	elapsed+=delta
	for i in lines.size():
		var phase=elapsed*(.39+.04*(i%3))+i*2.31
		var at=anchors[i]
		var angle=YAW[i]+.16*sin(phase)
		var tilt=Basis(Vector3.RIGHT,.021*sin(phase*2.1))*Basis(Vector3.BACK,.016*cos(phase*1.4))
		var axes=tilt*Basis(Vector3.UP,angle)
		lines[i].transform=Transform3D(axes,at-axes.y*DROP)

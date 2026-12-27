extends "res://scripts/campaign/residential_mesh.gd"
## A line worker's two-sided hanging protector. Only the straps wrap the
## crown: the bare centre belongs to the skinned hands of the real vault.
const Rail=preload("res://scripts/campaign/courtyard_rail.gd")
const MARK=Vector3(3.,Rail.CREST-.026,-47.6)
const WIDTH=.92
const FOLD=.03
const YELLOW=Color("ffc121")
const HEM=Color("523c26")
const WEB=Color("32312c")
const PATCH=Color("efede0")

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(finish)
	if finish==CLOTH:
		mat.roughness=.66
		mat.albedo_color=Color(2.48,2.58,2.62)
	if finish==PAINT:
		# Small reflective tabs stay legible under the existing street lights.
		mat.emission_enabled=true; mat.emission=Color("ffeb99"); mat.emission_energy_multiplier=.3
	return mat

# At the crest the webbing fits the 26 mm rail; below it the cloth drapes
# outside both the painted lip and the raised metalwork on either face.
func fold(x: float,d: float,extra:=0.) -> Vector3:
	var angle=clampf(d/FOLD,-PI*.5,PI*.5)
	var depth=maxf(0,absf(d)-FOLD*PI*.5)
	var stack=exp(-x*x*52.)
	var loose=1.-exp(-pow((absf(x)-.68)*14.,2))
	var slack=smoothstep(0.,.24,depth)
	var roll=.05+extra+slack*(.022*loose+.014*stack)
	roll+=loose*depth*(.021*sin(13.*x+3.*d)+.007*cos(38.*x-6.*d))
	var high=slack*(.013*stack-.013*pow(x/WIDTH,2)+.012*sin(9.*x)*depth)
	return Vector3(x,(FOLD+extra)*cos(angle)+high-depth,roll*sin(angle))

func band(left: float,right: float,start: float,end: float,n: int,rows: int,ink: Color,rise:=0.,finish:=CLOTH,slant:=0.):
	use(finish)
	for j in rows+1:
		var v=float(j)/rows
		var d=lerpf(start,end,v)
		for i in n+1:
			var x=lerpf(left,right,float(i)/n)+slant*(v-.5)
			var along=fold(x+.002,d,rise)-fold(x-.002,d,rise)
			var over=fold(x,d+.002,rise)-fold(x,d-.002,rise)
			point(fold(x,d,rise),over.cross(along),ink)
		if j: join(count-2*(n+1),n+1,false)

func build(parent: Node3D):
	for sign_x in [-1.,1.]:
		var strap=.68*sign_x
		band(strap-.039,strap+.039,-.80,.80,4,64,WEB,.005)
		for offset in [-.024,.024]:
			band(strap+offset-.002,strap+offset+.002,-.80,.80,1,64,YELLOW,.009)
	for side in [-1.,1.]:
		var start=minf(.17*side,.8*side)
		var end=maxf(.17*side,.8*side)
		band(-WIDTH,WIDTH,start,end,48,16,YELLOW)
		for edge in [WIDTH-.017,.017-WIDTH]:
			band(edge-.019,edge+.019,start,end,2,16,HEM,.004)
		band(-WIDTH,WIDTH,.181*side-.016,.181*side+.016,48,2,HEM,.004)
		band(-WIDTH,WIDTH,.78*side-.026,.78*side+.026,48,2,HEM,.004)
		# Diagonal stencilling, double stitching and reflector patches.
		for i in range(-2,3):
			var x=i*.212
			band(x-.05,x+.05,.53*side-.163,.53*side+.163,5,6,WEB,.004,CLOTH,.177)
		for edge in [-.805,.805]:
			band(edge-.045,edge+.045,.47*side-.16,.47*side+.16,3,8,PATCH,.006,PAINT)
		for x in [-.68,.68]:
			var origin=fold(x,side*.65,.011)
			var plane=Basis(Vector3.RIGHT,side*PI*.5)
			turn(origin,[Vector2(.012,0),Vector2(.025,0),Vector2(.027,.006),Vector2(.021,.01),Vector2(.013,.009),Vector2(.012,0)],BRASS,METAL,16,plane)
			var tie=PackedVector3Array([origin,origin+Vector3(.004,-.018,side*.021),fold(x+.017,side*.79,.027),fold(x+.015,side*.84),Vector3(x-.035,-.809,0.)])
			sweep(tie,.006,HEM,CLOTH)
	var node=mount(parent,"RailProtector",1,62.)
	node.position=MARK
	return node

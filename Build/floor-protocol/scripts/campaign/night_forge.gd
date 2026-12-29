extends "res://scripts/campaign/casting_surface.gd"
## Shared finishes for the last train. Group each static assembly by
## surface, and keep only the pieces with real motion on separate pivots.
enum { LIT=11, LIME, STONE, LACQUER, SCALES, WAX }
const PLASTER=preload("res://assets/fieldwork/rain_limewash.png")
const CONCRETE=preload("res://assets/library/residential_surfaces/Concrete033_2K_Color.jpg")
const ENAMEL=preload("res://assets/fieldwork/enamel.png")
const SOOT=Color("15171d")
const RUST=Color("963926")
const RED=Color("d21d18")
const MINT=Color("537875")
const NIGHT=Color("0f292e")
const PEARL=Color("dbd7b4")
const LEMON=Color("ffbd38")
const HONEY=Color("f79832")
const COLD=Color("84e7f8")
const BRIGHT=Color("d9fff0")
const STEEL=Color("999895")
const COAL=Color("2d2b29")
const LIVER=Color("480f1b")
const PARCHMENT=Color("edce95")

func surface(finish: int) -> StandardMaterial3D:
	if finish<LIT: return super.surface(finish)
	var m=super.surface(PAINT)
	if finish==LIT:
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		return m
	m.uv1_triplanar=true
	m.uv1_scale=Vector3.ONE*(.44 if finish in [LIME,STONE] else 1.74)
	m.albedo_texture=CONCRETE if finish==STONE else ENAMEL if finish in [LACQUER,SCALES] else PLASTER
	m.albedo_color=Color(1.6,1.6,1.64)
	m.metallic=.37 if finish in [LACQUER,SCALES] else 0.
	m.roughness={LIME:.85,STONE:.26,LACQUER:.41,SCALES:.13,WAX:.46}[finish]
	return m

func orb(at: Vector3,radius: Vector3,dye: Color,finish: int=PAINT,sides: int=12):
	var rings=[]
	for n in 8:
		var rot=PI*n/7.
		rings.append(Vector2(absf(sin(rot)), -cos(rot)))
	turn(at,rings,dye,finish,sides,Basis.from_scale(radius))

func ring(at: Vector3,r: float,ro: float,dye: Color,finish: int=ZINC,plane: Basis=Basis.IDENTITY,segments: int=20):
	var line=[]
	for n in 9:
		var a=n*TAU/8.
		line.append(Vector2(r+ro*cos(a),ro*sin(a)))
	turn(at,line,dye,finish,segments,plane)

func arrow(at: Vector3,length: float,dye: Color=COLD,yaw: float=0.):
	var orient=Basis(Vector3.UP,yaw)
	for s in [-1,1]:
		box(at+orient*Vector3(s*length*.24,0,0),Vector3(length*.619,.006,length*.133),dye,LIT,orient*Basis(Vector3.UP,-s*.57))

func rivets(at: Vector3,extent: Vector2):
	for s in [-1,1]:
		for t in [-1,1]:
			var m=at+Vector3(extent.x*.5*s,extent.y*.5*t,0)
			rod(m,m+Vector3.BACK*.016,.017,STEEL,ZINC,6)

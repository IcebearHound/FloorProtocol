extends "res://scripts/campaign/residential_mesh.gd"
## Tailored surfaces for the night shift. All dimensions are local metres.
## Adjacent panels share their ring positions, not a flat cylinder normal.
const WAX=5
const GLINT=6
const REFLECTOR=7
const STAIN=Color("74352b")
const TICKET=Color("d8c8a8")
const TAR=Color("242527")
const IRON=Color("7d7262")
const FRONT=Basis(Vector3.RIGHT,PI*.5)
static var finishes={}

func surface(finish: int) -> StandardMaterial3D:
	if not finishes.has(finish):
		var m=super.surface(finish if finish<=GLAZE else PAINT)
		if finish==CLOTH:
			m.uv1_scale=Vector3.ONE*1.9
			m.albedo_color=Color(2.18,2.26,2.51)
		if finish==WAX:
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.roughness=.53
		if finish==REFLECTOR:
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.emission_enabled=true
			m.emission=Color("e9cba1")
			m.emission_energy_multiplier=.064
		if finish==GLINT:
			m.emission_enabled=true
			m.emission=Color("ffb978")
			m.emission_energy_multiplier=.86
		finishes[finish]=m
	return finishes[finish]

func ring(row: Array,a: float,wrinkle: float) -> Vector3:
	var x=cos(a); var z=sin(a)
	var y=float(row[0])
	var crease=sin(a*7.+1.6*sin(9.*y))+.55*sin(19.*a-11.*y)+.54*cos(11.*a+19.*y)
	var r=1.+wrinkle*crease
	return Vector3((row[4] if row.size()>4 else 0.)+x*row[1]*r,y+wrinkle*.24*sin(2.*a+8.*y),(row[3] if row.size()>3 else 0.)+z*row[2]*r)

# Rings are listed from hem to collar: height, half-width, half-depth,
# optional fore and lateral offsets, optional dye value at the fold.
func cut(rows: Array,dye: Color,wrinkle=.028,sides=24,finish=CLOTH,closed=true):
	use(finish)
	var rings=[]
	for row in rows:
		var strip=PackedVector3Array()
		for i in sides: strip.append(ring(row,TAU*i/sides,wrinkle))
		rings.append(strip)
	var start=count
	for j in rows.size():
		var strip=rings[j]
		var row=rows[j]
		var shade=float(row[5]) if row.size()>5 else 1.
		for i in sides:
			var along=rings[mini(j+1,rows.size()-1)][i]-rings[maxi(j-1,0)][i]
			var across=strip[(i+1)%sides]-strip[(i+sides-1)%sides]
			var normal=along.cross(across).normalized()
			var value=shade*(.92+wrinkle*(2.2*sin(i*3.7+j*.54)+1.6*cos(i+j*1.24)))
			point(strip[i],normal,Color(dye.r*value,dye.g*value,dye.b*value))
		if j>0: join(count-2*sides,sides)
	if closed:
		cap(start,sides,false); cap(count-sides,sides,true)

func band(y: float,x: float,z: float,h: float,dye: Color,shift=0.,slope=0.,finish=WAX):
	var old=pose
	pose=old*Transform3D(Basis(Vector3.BACK,slope),Vector3(0,y,shift))
	cut([[-h*.5,x,z],[h*.5,x,z]],dye,.007,32,finish,false)
	pose=old

# A stiff, creased carbon copy. Punch, ruled fields and red stamp are
# actual geometry, so the reverse is blank as the slip turns over.
func receipt(at: Vector3,rotation: Basis,length: float,width: float):
	var old=pose
	pose=old*Transform3D(rotation,at)
	box(Vector3(0,-length*.5,0),Vector3(width,length,.0025),TICKET,WAX)
	for i in 4:
		box(Vector3(-.004,-.022-i*.009,.0018),Vector3(width*(.44 if i==2 else .63),.002,.001),IRON)
	box(Vector3(.007,-length*.78,.002),Vector3(width*.44,width*.41,.001),STAIN,WAX,Basis(Vector3.BACK,-.13))
	turn(Vector3(0,-.008,.002),[Vector2(.005,0),Vector2(.005,.002),Vector2(.002,.002)],IRON,METAL,10,FRONT)
	pose=old

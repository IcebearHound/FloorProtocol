extends "res://scripts/campaign/casting_surface.gd"
## Vitreous enamel over hollow castings. Use the same zinc and worn brass
## as the hardware on the real bench; keep the measuring face matte.
const VITREOUS=11
const PAPER_DIAL=12
const MILK=Color("c8b893")
const GREEN=Color("54786f")
const OXIDE=Color("9c6544")
const CORD=Color("4c2e23")
const DRY=Color("28231e")
const RUST=Color("944131")
const PATINA=preload("res://assets/fieldwork/rain_limewash.png")

func surface(finish: int) -> StandardMaterial3D:
	if finish!=VITREOUS and finish!=PAPER_DIAL: return super.surface(finish)
	var m=super.surface(GLAZE)
	m.albedo_texture=PATINA
	m.uv1_triplanar=true
	m.uv1_scale=Vector3.ONE*(1.63 if finish==VITREOUS else 2.8)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness=.38 if finish==VITREOUS else .78
	m.metallic_specular=.38 if finish==VITREOUS else .16
	return m

static func foot() -> ArrayMesh:
	var b=new()
	b.turn(Vector3.ZERO,[Vector2(.093,0),Vector2(.093,.022),Vector2(.073,.029),Vector2(.058,.029),
		Vector2(.055,.055),Vector2(.049,.078),Vector2(.039,.083),Vector2(.039,.17),
		Vector2(.031,.32),Vector2(.033,.708),Vector2(.044,.835),Vector2(.044,.925)],GREEN,ZINC,14)
	for side in [-1.,1.]:
		var screw=Vector3(.071*side,.023,.0)
		b.rod(screw,screw+Vector3.UP*.021,.012,OXIDE,ZINC,6)
		var vent=Vector3(0,.082,.038*side)
		b.sweep([vent,vent+Vector3(.011,.147,.025*side),vent+Vector3(-.032,.413,.031*side),
			vent+Vector3(-.01,.697,.024*side),vent+Vector3(0.,.841,0.)],.009,CORD,ZINC,6)
	b.turn(Vector3.ZERO,[Vector2(.04,.757),Vector2(.051,.764),Vector2(.05,.783),
		Vector2(.044,.79),Vector2(.044,.806),Vector2(.051,.813),Vector2(.051,.826)],OXIDE,ZINC,12)
	b.turn(Vector3.ZERO,[Vector2(.043,.887),Vector2(.058,.903),Vector2(.057,.919),Vector2(.067,.93),
		Vector2(.059,.968),Vector2(.044,.995),Vector2(0.,.999)],MILK,VITREOUS,14)
	return b.bake()

# The inside edge is broad at the root and scalloped under the metal
# staples. A real oval cross-section tapers down to a broken hollow end.
static func spine(t: float) -> Vector3:
	return Vector3(-.893*pow(t,2.183)-.008*sin(t*13.),1.404*sin(t*1.503),.027*sin(t*6.16))

static func radius(t: float) -> float:
	return .033+.016*sin(t*PI)+.007*(1.-t)+.004*cos(TAU*t*4.)

static func rib() -> ArrayMesh:
	const N=32
	const SIDES=12
	var b=new()
	var nerve=PackedVector3Array()
	var return_line=PackedVector3Array()
	var cap=Basis.IDENTITY
	b.use(VITREOUS)
	for k in N+1:
		var t=k/float(N)
		var center=spine(t)
		var axis=spine(maxf(0.,t-.013)).direction_to(spine(minf(1.,t+.013)))
		var across=Vector3.BACK.slide(axis).normalized()
		var inward=across.cross(axis)
		var r=radius(t)
		var pinch=cos(t*TAU*4.)
		for j in SIDES:
			var a=TAU*j/SIDES
			var flank=sin(a)
			var width=r*(1.+.084*sin(t*17.+a*3.))*cos(a)
			var relief=r*(1.09+.15*flank)*flank
			var p=center+across*width+inward*relief
			var n=(across*cos(a)+inward*.92*flank+axis*(.077*sin(t*TAU*4.))).normalized()
			var wear=.19*maxf(.0,pinch)+.17*maxf(.0,-flank)
			b.point(p,n,MILK.lerp(Color("835e44"),wear))
		if k: b.join(b.count-2*SIDES,SIDES)
		nerve.append(center+across*(r+.004)+inward*(r*.31))
		return_line.append(center-across*(r*.76)+inward*(r*.86))
		cap=Basis(across,axis,inward)
	b.sweep(nerve,.008,Color("743b28"),ZINC,6)
	b.sweep(return_line,.005,CORD,ZINC,5)
	# Unequally spaced ferrules with an external crimp on the return line.
	for f in [.138,.414,.694,.842]:
		var t=float(f)
		var center=spine(t)
		var axis=spine(t-.018).direction_to(spine(t+.018))
		var u=Vector3.BACK.slide(axis).normalized()
		var rot=Basis(u,axis,u.cross(axis))
		var r=radius(t)*1.16
		b.turn(center,[Vector2(r*.84,-.032),Vector2(r,-.026),Vector2(r+.002,-.019),
			Vector2(r,.019),Vector2(r+.003,.023),Vector2(r*.88,.028)],OXIDE if t<.5 else GREEN,ZINC,14,rot)
		var crimp=center+rot*Vector3(.0,.0,r-.01)
		b.rod(crimp,crimp+rot.z*.024,.012,Color("c39766"),ZINC,6)
	var end=spine(1.)
	b.turn(end,[Vector2(.039,-.064),Vector2(.051,-.05),Vector2(.047,-.034),Vector2(.045,.008),
		Vector2(.04,.015),Vector2(.023,.015),Vector2(.022,-.012),Vector2(.0,-.012)],DRY,ZINC,14,cap)
	b.turn(end,[Vector2(.045,-.019),Vector2(.047,-.016),Vector2(.047,-.008),Vector2(.044,-.006)],OXIDE,ZINC,14,cap)
	for i in 4:
		var s=(i-1.5)*.01
		var tip=Vector3(-.068-.032*sin(i*4.87),-.037-.054*absf(sin(i*2.17)),s*2.41)
		var root=end+Vector3(0.,.0,s)
		b.sweep([root,root+Vector3(-.033,.006*sin(i*4.2),s*.7),root+tip*.72+Vector3(.0,.017,.0),root+tip],.004 if i%2 else .0026,OXIDE if i%2 else CORD,ZINC,5)
	return b.bake()

static func hand(red: bool) -> ArrayMesh:
	var b=new()
	var color=RUST if red else DRY
	# The open eye of each pointer leaves its Chinese numeral readable.
	var center=Vector3(0.,.181,0.)
	b.turn(center,[Vector2(.023,-.003),Vector2(.029,-.003),Vector2(.029,.003),Vector2(.023,.003),
		Vector2(.023,-.003)],color,PAINT,24,FACE)
	for s in [-1.,1.]:
		b.rod(Vector3(.007*s,-.015,0.),Vector3(.004*s,.155,0.),.0032,color,PAINT,7)
		b.rod(center+Vector3(.011*s,.022,0.),Vector3(0.,.232,0.),.0026,color,PAINT,6)
	b.rod(Vector3.ZERO,Vector3(0.,-.084,.0),.008,color,PAINT,9)
	b.rod(Vector3(0.,-.077,-.005),Vector3(0.,-.077,.004),.013,color,PAINT,14)
	b.turn(Vector3.ZERO,[Vector2(0.,-.014),Vector2(.026,-.014),Vector2(.024,.009),
		Vector2(.018,.015),Vector2(0,.015)],Color.WHITE,COPPER,20,FACE)
	b.rod(Vector3(.0,.0,.014),Vector3(0.,0.,.017),.008,color,PAINT,8)
	return b.bake()

extends "res://scripts/campaign/residential_mesh.gd"
## A01 retrofit kit. All dimensions in metres; local +Z faces the pavement.
## Emit the important silhouette first. The two cheaper index lists share
## the vertex buffer; their transitions are evaluated for each camera.
enum { PAINTED, TILE, FRAME, FAN, QUILT, SHIRT, ZINC, SOFFIT, RUST }
const BONE=Color("d3c9ae")
const IVORY_TILE=Color("ffeeda")
const MOSS=Color("4d786d")
const DEEP=Color("334b4b")
const ALLOY=Color("c1c5ba")
const RAIL=Color("798584")
const OXIDE=Color("896551")
const BLIND=Color("616361")
const PITCH=.704
const PROJECTION=1.15
const SASH=1.102
const HALF=2.464
const CORBEL=2.323
var part=PAINTED
var coordinate=Vector2.ZERO
var far_mark=0
var mid_mark=0

func _init():
	use(PAINT)

func point(p: Vector3,n: Vector3,c: Color):
	tool.set_uv(coordinate)
	tool.set_uv2(Vector2(part,0))
	super.point(p,n,c)

func mesh() -> ArrayMesh:
	var arrays=tool.commit_to_arrays()
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var lods={}
	# All primitives own their vertices. Cut only at a complete primitive.
	for mark in [mid_mark,far_mark]:
		if mark<=0 or mark>=count: continue
		for i in range(0,indices.size(),3):
			if indices[i]<mark: continue
			lods[.042 if mark==mid_mark else .125]=indices.slice(0,i)
			break
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	return result

func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,dye: Color):
	var n=(c-a).cross(b-a).normalized()
	var k=count
	coordinate=Vector2(0,1); point(a,n,dye)
	coordinate=Vector2.ZERO; point(b,n,dye)
	coordinate=Vector2(1,0); point(c,n,dye)
	coordinate=Vector2.ONE; point(d,n,dye)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

# A pair of axial windows sit behind each five-metre casting. Raising the
# apron any further would cover the old 1.21 m stone sills from inside.
func landing() -> ArrayMesh:
	part=SOFFIT
	box(Vector3(0,-.117,.581),Vector3(5.096,.256,1.185),BONE)
	part=TILE
	box(Vector3(0,.487,1.069),Vector3(5.004,.951,.148),IVORY_TILE)
	for s in [-1.,1.]:
		box(Vector3(s*2.427,.487,.489),Vector3(.15,.951,1.012),IVORY_TILE)
		box(Vector3(s*2.421,2.339,.117),Vector3(.163,2.88,.25),IVORY_TILE)
	part=PAINTED
	box(Vector3(0,1.02,1.068),Vector3(5.041,.116,.176),MOSS)
	for s in [-1.,1.]: box(Vector3(s*2.43,1.02,.485),Vector3(.185,.116,1.),MOSS)
	box(Vector3(0,3.676,.572),Vector3(5.078,.156,1.177),BLIND)
	far_mark=count
	part=TILE
	box(Vector3(0,-.103,1.174),Vector3(5.106,.167,.027),Color("a6bcb4"))
	part=PAINTED
	box(Vector3(0,.927,1.15),Vector3(5.031,.083,.032),MOSS)
	box(Vector3(0,1.073,1.09),Vector3(5.094,.041,.186),BONE)
	for s in [-1.,1.]:
		box(Vector3(s*2.495,.923,.498),Vector3(.047,.093,1.041),MOSS)
		box(Vector3(s*2.439,1.073,.483),Vector3(.214,.041,1.04),BONE)
		# Deep concrete haunches under the projecting slab.
		box(Vector3(s*CORBEL,-.309,.397),Vector3(.22,.15,.81),BLIND)
		box(Vector3(s*CORBEL,-.407,.223),Vector3(.216,.179,.589),RAIL,PAINT,Basis(Vector3.RIGHT,-.381))
	mid_mark=count
	box(Vector3(0,-.208,1.183),Vector3(5.119,.041,.052),BONE)
	box(Vector3(0,3.619,1.156),Vector3(5.095,.061,.075),MOSS)
	for s in [-1.,1.]:
		box(Vector3(s*2.538,-.216,.57),Vector3(.042,.036,1.179),DEEP)
		box(Vector3(2.3*s,.184,1.16),Vector3(.12,.056,.054),DEEP)
	return mesh()

func sliders() -> ArrayMesh:
	part=FRAME
	for s in [-1.,1.]:
		box(Vector3(HALF*s,2.339,SASH),Vector3(.079,2.527,.084),ALLOY)
	for y in [1.134,2.926,3.552]:
		box(Vector3(0,y,SASH),Vector3(HALF*2.,.084,.093),ALLOY)
		for s in [-1.,1.]:
			box(Vector3(HALF*s,y,.655),Vector3(.083,.086,.878),ALLOY)
	for i in range(1,7):
		box(Vector3(i*PITCH-HALF,2.339,SASH),Vector3(.054,2.377,.061),ALLOY)
	far_mark=count
	for s in [-1.,1.]:
		box(Vector3(HALF*s,2.336,.634),Vector3(.044,2.356,.068),ALLOY)
	for y in [1.199,2.855,3.491]:
		box(Vector3(0,y,SASH+.009),Vector3(4.912,.03,.045),DEEP)
	mid_mark=count
	for i in [1,3,5]:
		var x=i*PITCH-HALF+.051
		box(Vector3(x,2.036,SASH+.031),Vector3(.039,1.683,.045),RAIL)
		box(Vector3(x,1.882,SASH+.069),Vector3(.052,.145,.043),DEEP)
	for s in [-1.,1.]:
		box(Vector3(HALF*s,1.136,1.16),Vector3(.09,.093,.018),RAIL)
	return mesh()

func glass() -> ArrayMesh:
	face(Vector3(-HALF,1.14,SASH),Vector3(-HALF,3.552,SASH),
		Vector3(HALF,3.552,SASH),Vector3(HALF,1.14,SASH),Color.WHITE)
	for s in [-1.,1.]:
		var a=.21 if s>0 else SASH
		var b=SASH if s>0 else .21
		face(Vector3(s*HALF,1.14,b),Vector3(s*HALF,3.552,b),
			Vector3(s*HALF,3.552,a),Vector3(s*HALF,1.14,a),Color.WHITE)
	return mesh()

func rails() -> ArrayMesh:
	part=RUST
	for s in [-1.,1.]:
		box(Vector3(HALF*s,2.335,SASH),Vector3(.05,2.516,.048),DEEP)
		box(Vector3(HALF*s,1.268,.63),Vector3(.042,.052,.954),RAIL)
	box(Vector3(0,1.268,SASH),Vector3(4.934,.052,.052),RAIL)
	far_mark=count
	for i in range(-6,7):
		box(Vector3(i*.372,1.172,SASH),Vector3(.022,.167,.021),DEEP)
	# The old channel left behind by the sliding screens.
	box(Vector3(0,3.524,SASH),Vector3(4.969,.136,.086),DEEP)
	for s in [-1.,1.]:
		box(Vector3(HALF*s,3.524,.62),Vector3(.066,.13,.966),DEEP)
	return mesh()

func cage() -> ArrayMesh:
	part=RUST
	for s in [-1.,1.]:
		box(Vector3(s*.77,2.229,.269),Vector3(.042,2.254,.039),RAIL)
	for y in [1.121,1.93,3.321]:
		box(Vector3(0,y,.269),Vector3(1.559,.035,.044),RAIL)
		for s in [-1.,1.]: box(Vector3(.766*s,y,.132),Vector3(.037,.039,.281),DEEP)
	for i in range(-6,7):
		box(Vector3(.109*i,2.212,.29),Vector3(.016,2.176,.016),ALLOY)
	mid_mark=count
	for s in [-1.,1.]:
		box(Vector3(.771*s,2.222,.125),Vector3(.016,2.158,.017),ALLOY)
	for y in [1.182,2.069,2.989]:
		box(Vector3(0,y,.282),Vector3(1.573,.019,.025),DEEP)
	for i in range(-3,4):
		var foot=Vector3(.218*i,2.006,.304)
		for s in [-1.,1.]:
			box(foot+Vector3(.045*s,0,0),Vector3(.014,.135,.017),RAIL,PAINT,Basis(Vector3.BACK,-.77*s))
	return mesh()

func hood() -> ArrayMesh:
	part=ZINC
	var pitch=Basis(Vector3.RIGHT,.274)
	box(Vector3(0,3.543,.359),Vector3(1.914,.045,.775),Color("628587"),PAINT,pitch)
	box(Vector3(0,3.396,.729),Vector3(1.944,.098,.036),MOSS)
	for s in [-1.,1.]:
		var x=s*.84
		box(Vector3(x,3.259,.031),Vector3(.064,.679,.065),DEEP)
		box(Vector3(x,3.461,.339),Vector3(.041,.057,.685),RAIL,PAINT,pitch)
		rod(Vector3(x,2.97,.051),Vector3(x,3.378,.621),.023,RAIL,PAINT,5)
	mid_mark=count
	for i in range(-5,6):
		box(Vector3(0,3.543,.359)+pitch*Vector3(i*.181,.034,0),Vector3(.019,.028,.768),RAIL,PAINT,pitch)
	return mesh()

func condenser() -> ArrayMesh:
	part=PAINTED
	box(Vector3(0,.687,.252),Vector3(.779,.671,.357),BONE)
	part=FAN
	face(Vector3(-.39,.351,.432),Vector3(-.39,1.023,.432),
		Vector3(.39,1.023,.432),Vector3(.39,.351,.432),Color.WHITE)
	part=RUST
	for s in [-1.,1.]:
		var x=.286*s
		box(Vector3(x,.31,.237),Vector3(.047,.054,.49),DEEP)
		box(Vector3(x,.532,.029),Vector3(.044,.503,.059),OXIDE)
		box(Vector3(x,.345,.251),Vector3(.099,.037,.29),RAIL)
	mid_mark=count
	for side in [-1.,1.]:
		for y in [.52,.575,.63,.685,.74,.795,.85]:
			box(Vector3(.391*side,y,.246),Vector3(.01,.024,.216),BLIND)
		box(Vector3(.286*side,.23,.153),Vector3(.039,.031,.286),OXIDE,PAINT,Basis(Vector3.RIGHT,-.412))
	part=PAINTED
	sweep(PackedVector3Array([Vector3(.368,.52,.167),Vector3(.485,.472,.181),
		Vector3(.57,.498,.172),Vector3(.607,.638,.152),Vector3(.61,.867,.12),
		Vector3(.629,.932,.04),Vector3(.638,.94,-.009)]),.032,IVORY,PAINT,6)
	box(Vector3(.395,.515,.149),Vector3(.038,.179,.164),BONE)
	return mesh()

# A welded rack beyond the window line, with pressed arms running back
# to the stiles. Cloth is attached to this tube, not to the glass.
func airer() -> ArrayMesh:
	part=RUST
	box(Vector3(0,2.69,1.785),Vector3(5.231,.04,.044),ALLOY)
	for s in [-1.,1.]:
		box(Vector3(s*HALF,2.676,1.45),Vector3(.038,.056,.773),RAIL)
	far_mark=count
	for s in [-1.,1.]:
		var x=s*HALF
		box(Vector3(x,2.368,1.134),Vector3(.066,.745,.064),DEEP)
		rod(Vector3(x,2.059,1.156),Vector3(x,2.657,1.772),.021,DEEP,PAINT,5)
	mid_mark=count
	for side in [-1.,1.]:
		box(Vector3(2.598*side,2.69,1.785),Vector3(.048,.06,.06),OXIDE)
		box(Vector3(HALF*side,2.728,1.798),Vector3(.039,.057,.088),ALLOY)
	rod(Vector3(-2.58,2.711,1.446),Vector3(2.58,2.711,1.446),.016,RAIL,PAINT,6)
	return mesh()

# Fold over the rail; use both sides so an upstairs tenant sees the lining.
func coverlet() -> ArrayMesh:
	part=QUILT
	var strips=18
	var rows=[Vector2(-1.16,-.113),Vector2(-.44,-.089),Vector2(.004,-.062),
		Vector2(.063,-.028),Vector2(.068,.025),Vector2(.027,.052),
		Vector2(-.248,.066),Vector2(-.788,.094),Vector2(-1.216,.127),Vector2(-1.533,.14)]
	for i in rows.size():
		var p: Vector2=rows[i]
		var d: Vector2=(rows[mini(i+1,rows.size()-1)]-rows[maxi(i-1,0)]).normalized()
		for j in strips+1:
			var u=float(j)/strips
			var weight=clampf(-p.x,0.,1.65)
			var sway=sin(18.*u+.48*weight)+.67*sin(33.*u-.34*weight)
			var delta=.039*weight*sway
			var at=Vector3((u-.5)*(1.777-.055*weight)+weight*.063,
				2.69+p.x+weight*(.018*sway+.042*u),1.785+p.y+delta)
			var n=Vector3(-weight*(.39*cos(18.*u)+.48*cos(33.*u)),d.y,-d.x).normalized()
			coordinate=Vector2(u,clampf((.066-p.x)/1.6,0.,1.))
			point(at,n,Color.WHITE)
			if i>0 and j>0:
				var k=count-1
				tri(k-strips-2,k-strips-1,k); tri(k-strips-2,k,k-1)
	return mesh()

func washing() -> ArrayMesh:
	# One old cotton jacket and a shorter underlayer.
	for row in [[-.48,1.,Color("bcc8c6")],[.504,.727,Color("d4d2af")]]:
		var x: float=row[0]
		var size: float=row[1]
		var dye: Color=row[2]
		part=PAINTED
		var hook=Vector3(x,2.627,1.789)
		box(hook,Vector3(.018,.165,.018),DEEP)
		for s in [-1.,1.]:
			var corner=hook+Vector3(.294*size*s,-.178,0)
			rod(hook+Vector3.DOWN*.073,corner,.011,RAIL,PAINT,4)
		part=SHIRT
		for j in 7:
			var t=float(j)/6.
			var px=(t-.5)*.621*size
			var fall=Vector3(x+px,2.526-.188*absf(px),1.786)
			var fold=sin(j*2.62)*.039
			var bottom=Vector3(x+px*.955-.047,2.484-.883*size+fold,1.789+fold)
			coordinate=Vector2(t,0); point(fall,Vector3.BACK,dye)
			coordinate=Vector2(t,1); point(bottom,Vector3(-fold*8.,0,1).normalized(),dye)
			if j:
				var k=count-1
				tri(k-3,k-1,k); tri(k-3,k,k-2)
		for s in [-1.,1.]:
			var root=Vector3(x+.298*size*s,2.431,1.788)
			box(root+Vector3(.033*s,-.134,0),Vector3(.17,.339,.06)*size,dye,PAINT,Basis(Vector3.BACK,s*.309))
		box(Vector3(x,2.5,1.795),Vector3(.135*size,.052,.06),RAIL)
	return mesh()

func herbs() -> ArrayMesh:
	part=PAINTED
	box(Vector3(0,1.154,1.225),Vector3(1.279,.051,.42),RAIL)
	for s in [-1.,1.]:
		box(Vector3(.481*s,1.037,1.22),Vector3(.041,.052,.417),DEEP,PAINT,Basis(Vector3.RIGHT,-.534))
	var pots=[Color("9a5b42"),Color("8b8365"),Color("ae7351")]
	for j in 3:
		var foot=Vector3((j-1)*.394,1.18,1.309)
		turn(foot,[Vector2(.097,0),Vector2(.141,.221),Vector2(.154,.223),Vector2(.154,.252),Vector2(.134,.257)],pots[j],PAINT,8)
		turn(foot,[Vector2(.137,.234),Vector2(0,.234)],INK,PAINT,8)
		for i in 13:
			var axis=Vector3(cos(i*4.72+j),0,sin(i*4.72+j))
			var r=axis.cross(Vector3.UP)*.044
			var start=foot+Vector3.UP*.22
			var leaf=Color("577052") if (j+i)%3 else Color("8c9559")
			var peak=start+axis*(.076+.041*(i%3))+Vector3.UP*(.18+.083*(i%4))
			var tip=peak+axis*(.108+.032*(i%3))-Vector3.UP*(.062*(i%5))
			face(start-r*.34,start+r*.34,peak+r,peak-r,leaf.darkened(.19))
			face(peak-r,peak+r,tip+r*.04,tip-r*.04,leaf)
	return mesh()

func geyser() -> ArrayMesh:
	# Evacuated tubes facing south and the horizontal insulated reservoir.
	part=PAINTED
	var tilt=Basis(Vector3.RIGHT,.861)
	var origin=Vector3(0,.808,.16)
	box(origin,Vector3(1.88,.074,1.83),DEEP,PAINT,tilt)
	turn(Vector3(0,1.562,-.517),[Vector2(0,-1.032),Vector2(.234,-1.032),
		Vector2(.273,-.959),Vector2(.273,.959),Vector2(.234,1.032),Vector2(0,1.032)],ALLOY,PAINT,12,Basis(Vector3.BACK,-PI*.5))
	for s in [-1.,1.]:
		box(Vector3(.826*s,.734,-.482),Vector3(.065,1.531,.076),RAIL)
		box(Vector3(.826*s,.04,.123),Vector3(.116,.132,1.627),BONE)
	far_mark=count
	for i in range(-8,9):
		var lower=Vector3(i*.107,.217,.813)
		var upper=Vector3(i*.107,1.423,-.23)
		rod(lower,upper,.048,Color("324456"),PAINT,6)
	box(Vector3(0,.184,.846),Vector3(1.928,.104,.087),ALLOY,PAINT,tilt)
	for s in [-1.,1.]:
		turn(Vector3(s*.953,1.562,-.517),[Vector2(.279,-.043),Vector2(.279,.043)],
			Color("883d32"),PAINT,12,Basis(Vector3.BACK,-PI*.5))
	return mesh()

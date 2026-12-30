extends "res://scripts/campaign/lost_architecture.gd"
## The half-storey. One mesh shared by all nine bays; only the slippers
## turn. All fixtures are measured from the same two ends as the camera.
const TERRAZZO=9
const FLOOR_SIGN=10
const NUMBER=11
const LEAF=12
const RAIN=13
const PITCH=Vector3(0,H,-Path.RUN)
const END=Vector3(0,H,-L)
const LANDING=(PITCH+END)*.5
const FLOOR=.026
const PAIR=LANDING+Vector3(.745,FLOOR+.038,-.01)
const RAIL=Color("823f27")
const IRON=Color("354b47")
const MILK=Color("dfd3b8")
const DADO=Color("699383")
const STONE=Color("bfb8a2")
const OXIDE=Color("6d5035")
const LEFT=-1.47
const RIGHT=1.21
const CEILING=3.055

func surface(finish: int) -> StandardMaterial3D:
	match finish:
		FLOOR_SIGN:
			return enamel_print(preload("res://assets/fieldwork/half_landing/half_floor.png"),.32)
		NUMBER:
			return enamel_print(preload("res://assets/fieldwork/half_landing/room_107.png"),.19)
		LEAF,RAIN:
			var mat=StandardMaterial3D.new()
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mat.texture_repeat=false
			if finish==RAIN:
				mat.albedo_texture=preload("res://assets/fieldwork/half_landing/courtyard_rain.png")
				mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color=Color("b9d4cf")
			else:
				mat.albedo_texture=preload("res://assets/fieldwork/half_landing/sunrise_door.png")
				mat.roughness=.45
				mat.metallic_specular=.26
			return mat
		TERRAZZO:
			var stone=super.surface(WET)
			stone.albedo_texture=preload("res://assets/fieldwork/huaiyin_aggregate.png")
			stone.uv1_scale=Vector3.ONE*.93
			stone.roughness=.39
			Surfaces.relief(stone,Surfaces.PLASTER,.21)
			return stone
	var m=super.surface(finish)
	if finish==WALL: Surfaces.relief(m,Surfaces.PLASTER,.37)
	return m

func flight():
	lining(Vector3.ZERO,PITCH)
	lining(PITCH,END)
	for i in 8: tread(i)
	span(PITCH+Vector3.UP*FLOOR,END+Vector3.UP*FLOOR,STONE,STONE)
	for z in [-.44,0.,.44]:
		box(LANDING+Vector3(-.13,FLOOR,z),Vector3(2.68,.002,.006),ASH)
	rails()
	casement()
	entrance()
	floor_marker()

# Front-to-back section. Narrow contact bands are baked into the vertices,
# not a stack of overlapping slabs or shadow lights per step.
func span(a: Vector3,b: Vector3,low: Color,high: Color,finish:=TERRAZZO):
	use(finish)
	var n=Vector3.RIGHT.cross(b-a).normalized()
	var first=count
	for x in [LEFT,-1.10,-.81,-.49,.49,.87,1.12,RIGHT]:
		var shade=smoothstep(.52,1.24,absf(x))*.34
		point(a+Vector3.RIGHT*x,n,low.darkened(shade))
		point(b+Vector3.RIGHT*x,n,high.darkened(shade))
		if count>first+2:
			tri(count-4,count-3,count-1)
			tri(count-4,count-1,count-2)

func tread(i: int):
	var a=Vector3(0,i*Path.RISE+FLOOR,-i*STEP)
	var top=a+Vector3.UP*Path.RISE
	var lip=top+Vector3(0,-.033,.014)
	var rise=Color("948e7e").darkened(.024*(i%3))
	span(a,a+Vector3.UP*.05,rise.darkened(.37),rise)
	span(a+Vector3.UP*.05,top-Vector3.UP*.033,rise,rise.darkened(.32))
	span(top-Vector3.UP*.033,lip,ASH,ASH)
	span(lip,lip+Vector3.UP*.024,STONE,IVORY)
	span(lip+Vector3.UP*.024,top+Vector3.BACK*.005,IVORY,STONE)
	span(top+Vector3.BACK*.005,top+Vector3.FORWARD*.19,STONE,STONE)
	span(top+Vector3.FORWARD*.19,top+Vector3.FORWARD*STEP,STONE,STONE if i==7 else STONE.darkened(.34))
	for z in [-.023,-.044]:
		box(top+Vector3(-.13,0,z),Vector3(2.60,.004,.011),OXIDE if z>-.03 else ASH,METAL)
	for side in [-1,1]:
		var x=LEFT+.025 if side<0 else RIGHT-.025
		box(top+Vector3(x,-.042,-STEP*.5),Vector3(.05,.285,STEP),IRON,TERRAZZO)
		box(top+Vector3(x,.103,-STEP*.5),Vector3(.054,.015,STEP),JADE,METAL)

func lining(a: Vector3,b: Vector3):
	# Reverse the ceiling span so its lit side looks down the pitch.
	span(b+Vector3.UP*CEILING,a+Vector3.UP*CEILING,MILK,MILK,WALL)
	use(WALL)
	for side in [-1,1]:
		var n=Vector3.LEFT*side
		var edge=Vector3.RIGHT*(RIGHT if side>0 else LEFT)
		var near=edge+(a if side<0 else b)
		var far=edge+(b if side<0 else a)
		var first=count
		for band in [[-.2,IRON],[.42,DADO],[1.20,DADO],[1.21,IRON],[1.25,IRON],
				[1.26,MILK],[1.38,MILK.darkened(.09)],[2.23,MILK],[2.92,MILK.darkened(.1)],[CEILING,MILK.darkened(.38)]]:
			var up=Vector3.UP*band[0]
			point(near+up,n,band[1])
			point(far+up,n,band[1])
			if count>first+2:
				tri(count-4,count-2,count-1)
				tri(count-4,count-1,count-3)
		var cornice=edge+n*.018+Vector3.UP*3.012
		rod(a+cornice,b+cornice,.046,JADE,PAINT)
		use(WALL)
	# Surface-mounted wiring goes up the slope and feeds the lamp at the flat.
	for y in [2.63,2.69]:
		var conduit=Vector3(RIGHT-.024,y,0)
		rod(a+conduit,b+conduit,.016,Color("786e59"))
	for t in [.18,.78]:
		box(a.lerp(b,t)+Vector3(RIGHT-.024,2.66,0),Vector3(.048,.12,.023),STEEL,METAL)

func rails():
	var start=Vector3(-1.02,1.04,0)
	# Put the join in a straight stretch, under the brass sleeve.
	var flat=(END-PITCH)*.5
	for d in [0.,-.26]:
		var o=start+Vector3.UP*d
		sweep(PackedVector3Array([o-flat,o+Vector3.BACK*.083,o+Vector3.UP*.018,
			o+PITCH*.045,o+PITCH*.955,o+PITCH-Vector3.UP*.016,o+PITCH+Vector3.FORWARD*.078,o+LANDING]),
			.044 if d==0. else .013,RAIL if d==0. else IRON,WOOD if d==0. else METAL,14)
		rod(o+LANDING-Vector3.BACK*.026,o+LANDING+Vector3.BACK*.026,.047 if d==0. else .017,BRASS)
	for i in 8:
		var t=(i+.5)/8.
		var foot=Vector3(start.x,(i+1)*Path.RISE+FLOOR,-(i+.5)*STEP)
		baluster(foot,start+PITCH*t,i==0 or i==7)
	for z in [-.17,.17]:
		var p=LANDING+Vector3(start.x,0,z)
		baluster(p+Vector3.UP*FLOOR,p+Vector3.UP*start.y,false)
	# Both ends of the right rail turn INTO the wall, not across 107.
	var grip=Vector3(1.026,1.04,0)
	var curve=PackedVector3Array()
	for t in [0.,1.]:
		var p=grip+PITCH*t
		var dir=PITCH.normalized()*(1.-2.*t)
		var bend=PackedVector3Array([p+Vector3.RIGHT*.188,p+Vector3.RIGHT*.066,
			p+Vector3.RIGHT*.019+dir*.018,p+dir*.060])
		if t>0.: bend.reverse()
		curve.append_array(bend)
		rod(p+Vector3.RIGHT*.156,p+Vector3.RIGHT*.186,.066,OXIDE)
	sweep(curve,.043,RAIL,WOOD,16)
	for t in [.19,.5,.81]:
		var p=grip+PITCH*t
		sweep(PackedVector3Array([p,p+Vector3.DOWN*.086,p+Vector3(.035,-.121,0),p+Vector3(.182,-.121,0)]),.015,IRON)
		rod(p+Vector3(.155,-.121,0),p+Vector3(.185,-.121,0),.047,BRASS)

func baluster(foot: Vector3,head: Vector3,heavy: bool):
	var r=.031 if heavy else .018
	rod(foot,head,r,IRON)
	rod(foot,foot+Vector3.UP*.033,r+.033,ASH)
	rod(foot+Vector3.UP*.033,foot+Vector3.UP*.10,r+.009,BRASS)
	rod(head-Vector3.UP*.15,head-Vector3.UP*.071,r+.008,OXIDE)
	rod(head-Vector3.UP*.071,head-Vector3.UP*.049,r+.013,BRASS)

func casement():
	# A continuous rain image behind two rebated steel sashes. The grille
	# and sill stand proud of the glass and move against it during the climb.
	pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(LEFT+.013,H+1.27,-Path.RUN-.18))
	transfer(Vector3.ZERO,Vector2(1.82,2.19),RAIN)
	var putty=Color("a2afa0")
	for x in [-.92,0.,.92]:
		box(Vector3(x,0,.044),Vector3(.064,2.32,.113),IRON,METAL)
		for s in [-1,1]:
			box(Vector3(x+.034*s,0,.021),Vector3(.014,2.25,.054),putty)
	for y in [-1.115,.612,1.115]:
		box(Vector3(0,y,.05),Vector3(1.87,.065,.115),IRON,METAL)
		box(Vector3(0,y-.032,.022),Vector3(1.87,.016,.051),putty)
	for s in [-1,1]:
		rod(Vector3(s*.46,-1.08,.022),Vector3(s*.46,1.09,.022),.014,IRON)
		var latch=Vector3(s*.023,-.057,.103)
		rod(latch,latch+Vector3.BACK*.045,.023,BRASS)
		rod(latch+Vector3.BACK*.045,latch+Vector3(.074*s,.024,.045),.012,OXIDE)
	soft(Vector3(0,-1.17,.088),Vector3(2.,.079,.255),.028,MILK,TERRAZZO)
	for x in [-.874,-.46,0.,.46,.874]:
		rod(Vector3(x,-1.134,.164),Vector3(x,1.126,.164),.012,ASH)
	for y in [-.422,-.078,1.126]:
		rod(Vector3(-.92,y,.164),Vector3(.92,y,.164),.014,IRON)
		for s in [-1,1]:
			rod(Vector3(.92*s,y,.083),Vector3(.92*s,y,.164),.019,IRON)
	for x in [-.667,-.23,.23,.667]:
		var p=Vector3(x,-.25,.164)
		var radius=.207 if absf(x)>.5 else .23
		var u=Vector3.RIGHT*radius
		var v=Vector3.UP*.172
		tube([p-u,p+v,p+u,p-v,p-u],.009,IRON)
	pose=Transform3D.IDENTITY

func entrance():
	# Local +Z points into the stairwell. Keep the opening clear of handrails.
	pose=Transform3D(Basis(Vector3.UP,-PI*.5),LANDING+Vector3(1.112,FLOOR,0))
	box(Vector3(0,1.121,-.053),Vector3(1.173,2.242,.098),SOOT)
	transfer(Vector3(0,1.104,0),Vector2(1.048,2.136),LEAF)
	for s in [-1,1]:
		box(Vector3(.57*s,1.135,-.025),Vector3(.079,2.27,.162),IRON,METAL)
		box(Vector3(.614*s,1.137,-.052),Vector3(.021,2.274,.116),OXIDE,WOOD)
		rod(Vector3(.538*s,0,.053),Vector3(.538*s,2.19,.053),.009,STEEL)
	box(Vector3(0,2.222,-.025),Vector3(1.077,.082,.162),IRON,METAL)
	box(Vector3(0,2.282,-.032),Vector3(1.28,.043,.134),OXIDE,WOOD)
	for y in [.21,1.082,1.969]:
		var hinge=Vector3(-.526,y,.029)
		rod(hinge,hinge+Vector3.UP*.126,.016,STEEL)
		rod(hinge+Vector3.UP*.06,hinge+Vector3.UP*.071,.018,BRASS)
	var vertical=Basis(Vector3.RIGHT,PI*.5)
	soft(Vector3(0,1.707,.009),Vector3(.329,.016,.144),.029,OXIDE,METAL,vertical)
	transfer(Vector3(0,1.707,.019),Vector2(.352,.153),NUMBER)
	# A turned brass peephole, a spring-loaded letter flap and a lever lock.
	var peephole=Vector3(0,1.445,0)
	turn(peephole,[Vector2(.029,0),Vector2(.029,.009),Vector2(.021,.017),Vector2(.014,.017),
		Vector2(.013,.01)],BRASS,METAL,20,vertical)
	rod(peephole,peephole+Vector3.BACK*.014,.014,SOOT,GLAZE,18)
	soft(Vector3(0,1.099,.011),Vector3(.354,.023,.092),.016,OXIDE,METAL,vertical)
	box(Vector3(0,1.099,.024),Vector3(.316,.061,.006),SOOT)
	box(Vector3(0,1.107,.029),Vector3(.31,.045,.008),BRASS,METAL,Basis(Vector3.RIGHT,-.16))
	var lock=Vector3(.444,.98,.015)
	soft(lock,Vector3(.068,.029,.243),.026,OXIDE,METAL,vertical)
	for y in [-.061,.059]:
		var seat=lock+Vector3.UP*y
		rod(seat,seat+Vector3.BACK*.031,.025,BRASS,METAL,16)
	box(lock+Vector3(0,-.061,.033),Vector3(.004,.021,.005),SOOT)
	var lever=lock+Vector3.UP*.059
	sweep(PackedVector3Array([lever,lever+Vector3.BACK*.063,lever+Vector3(-.022,0,.085),
		lever+Vector3(-.146,-.01,.085)]),.015,BRASS,METAL,12)
	# Light leaks only underneath the door. The red shoes sit on the mat,
	# never on the sill, with room to swing through a complete half turn.
	box(Vector3(0,.028,.002),Vector3(1.048,.009,.01),Color("ffc979"),LIT)
	soft(Vector3(0,.009,.024),Vector3(1.086,.018,.131),.015,STEEL,METAL)
	var mat=Vector3(0,.006,.367)
	soft(mat,Vector3(.885,.012,.558),.046,Color("60432e"),CLOTH)
	soft(mat+Vector3.UP*.006,Vector3(.828,.003,.508),.034,Color("b28a56"),CLOTH)
	soft(mat+Vector3.UP*.007,Vector3(.806,.003,.486),.022,Color("785637"),CLOTH)
	pose=Transform3D.IDENTITY

func floor_marker():
	var at=LANDING+Vector3(0,2.437,-.185)
	pose=Transform3D(Basis.IDENTITY,at)
	var vertical=Basis(Vector3.RIGHT,PI*.5)
	# Two pressed shoulders follow the stepped enamel silhouette.
	soft(Vector3.ZERO,Vector3(.98,.044,.357),.036,OXIDE,METAL,vertical)
	soft(Vector3.ZERO,Vector3(1.102,.04,.261),.041,OXIDE,METAL,vertical)
	transfer(Vector3.BACK*.024,Vector2(1.116,.372),FLOOR_SIGN)
	# Seven tapered gouges in the reverse, only readable from above.
	for i in 7:
		var x=(i-3)*.091+(.048 if i>4 else 0.)
		var p=Vector3(x,.012*cos(i*4.),-.023)
		var v=Vector3(.013*sin(i*7.),.092+.021*sin(i*9.),0)
		use(PAINT)
		var k=count
		point(p-v,Vector3.FORWARD,OXIDE)
		point(p+Vector3(.012,.018,0),Vector3.FORWARD,BONE)
		point(p+v,Vector3.FORWARD,IVORY)
		point(p-Vector3(.005,.025,0),Vector3.FORWARD,BONE)
		tri(k,k+1,k+2)
		tri(k,k+2,k+3)
	for s in [-1,1]:
		var base=Vector3(.364*s,.173,0)
		var top=Vector3(base.x,CEILING-2.437,0)
		rod(base,top,.011,IRON)
		rod(base,base+Vector3.UP*.047,.024,BRASS)
		rod(top-Vector3.UP*.045,top,.058,OXIDE)
	# Old porcelain tube, dark rolled reflector, clips and a visible supply.
	soft(Vector3(0,.343,.062),Vector3(1.143,.054,.199),.036,JADE,METAL)
	soft(Vector3(0,.311,.062),Vector3(1.162,.016,.205),.027,STEEL,METAL)
	rod(Vector3(-.506,.276,.087),Vector3(.506,.276,.087),.025,Color("ffe2ad"),LIT,18)
	for s in [-1,1]:
		rod(Vector3(s*.49,.276,.087),Vector3(s*.527,.276,.087),.034,MILK)
		box(Vector3(.524*s,.3,.084),Vector3(.042,.089,.088),IRON,METAL)
		sweep(PackedVector3Array([Vector3(.364*s,.376,0),Vector3(.364*s,.336,0),
			Vector3(.364*s,.316,.17),Vector3(.364*s,.291,.17)]),.009,OXIDE)
	box(Vector3(1.155,.219,0),Vector3(.113,.155,.164),JADE,METAL)
	sweep(PackedVector3Array([Vector3(1.11,.219,0),Vector3(.99,.219,0),Vector3(.72,.277,0),
		Vector3(.637,.343,0),Vector3(.537,.343,0)]),.012,SOOT)
	pose=Transform3D.IDENTITY

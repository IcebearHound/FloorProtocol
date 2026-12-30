extends "res://scripts/campaign/feast_fittings.gd"
## Fitted scenery in the same timber, silk and porcelain as the first
## supper. Each part that can answer the player gets its own pivot.
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const RED=Color("ae2018")
const SOOT=Color("26191c")
const WALNUT=Color("583028")
const DUSK=Color("373f48")
const CYAN=Color("739190")
const LIGHT=11
const THREAD=12

func surface(finish: int) -> StandardMaterial3D:
	if finish not in [LIGHT,THREAD]: return super.surface(finish)
	var mat=super.surface(PAINT)
	mat.emission_enabled=true
	mat.emission=Color("ffab36") if finish==LIGHT else Color("f52613")
	mat.emission_energy_multiplier=.4 if finish==LIGHT else .32
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat

func finish_at(parent: Node3D,key: String,white=false,layer=1) -> MeshInstance3D:
	var mesh=mount(parent,key,layer,32.)
	mourning(white)
	return mesh

func floorboards(night: int):
	var white=night==3
	for i in (Rite.BAYS+3)*Rite.SLATS:
		var wood=Color("635051") if white else Color("8f5640")
		var z=Rite.GATE-(i+.5)*Rite.BOARD
		var width=3.18 if z>Rite.MOUTH else 6.53
		if white and i>=Rite.PIER_BAYS*Rite.SLATS and z>Rite.MOUTH: width=1.23
		box(Vector3(0,-.046,z),Vector3(width,.091,Rite.BOARD-.004),wood.darkened(.06*(i*37%6)),WOOD)
	var span=Rite.GATE-Rite.MOUTH
	var halfway=(Rite.GATE+Rite.MOUTH)*.5
	box(Vector3(0,-.129,halfway),Vector3(1.23 if white else 3.12,.09,span+.14),SOOT)
	box(Vector3(0,-.129,-7.55),Vector3(6.6,.09,7.81),SOOT)
	for s in [-1.,1.]:
		box(Vector3((1.55 if white else 1.32)*s,-.296,halfway),Vector3(.14 if white else .26,.38,span),WALNUT,WOOD)
		for i in Rite.BAYS:
			var z=Rite.GATE-(i+.5)*Rite.BAY
			if white and i>=Rite.PIER_BAYS:
				# An open bronze grating still supports a player who steps off
				# the runner after the wooden shutters underfoot give way.
				for x in [.63,1.16,1.49]:
					box(Vector3(x*s,-.024,z),Vector3(.03,.026,Rite.BAY),CYAN,METAL)
				for j in Rite.SLATS:
					var step_z=z+(j-4)*Rite.BOARD
					box(Vector3(1.06*s,-.039,step_z),Vector3(.91,.051,.021),DUSK,WOOD)
				continue
			for d in [-.035,.035]:
				box(Vector3(s*1.26+d,.006,z),Vector3(.009,.006,2.33),CYAN if white else GOLD)
			for j in [-1.,1.]:
				box(Vector3(s*1.263,.007,z+j*1.22),Vector3(.082,.008,.082),CYAN if white else GOLD,PAINT,Basis(Vector3.UP,PI*.25))
	if night==4:
		box(Vector3(0,.006,-6.72),Vector3(4.92,.008,1.81),Color("cb8136"),WOOD)
		for side in [-1.,1.]:
			for r in [.804,.881]:
				box(Vector3(0,.012,-6.72+side*r),Vector3(4.92,.006,.027),GOLD,LIGHT)
			for x in 20:
				box(Vector3((x-9.5)*.245,.012,-6.72+side*.691),Vector3(.083,.007,.083),GOLD,PAINT,Basis(Vector3.UP,PI*.25))
		turn(Rite.LIGHT,[Vector2(.48,0),Vector2(.44,.007),Vector2(.41,.007)],GOLD,LIGHT,48)
		for s in [-1.,1.]:
			for i in 23:
				box(Vector3(s*.131,.015,Rite.GATE-.72-i*.859),Vector3(.01,.007,.748),GOLD)
		return
	var mid=Rite.GATE*.5-5.55
	box(Vector3(0,.003,mid),Vector3(1.16,.008,Rite.GATE+11.05),Color.WHITE,SILK)
	for s in [-1.,1.]:
		for x in [.458,.482,.544]:
			box(Vector3(s*x,.01,mid),Vector3(.012,.005,Rite.GATE+11.05),Color.WHITE,BORDER)
	if not white:
		var at=Rite.CUSHION
		soft(at,Vector3(1.63,.055,1.42),.085,RED,CLOTH)
		for r in [.51,.552,.595]:
			turn(at,[Vector2(r,.029),Vector2(r-.016,.03)],GOLD,PAINT,48)
		for i in 12:
			var a=TAU*i/12.
			var d=Vector3(cos(a),0,sin(a))
			turn(at+d*.284,[Vector2(.125,.03),Vector2(.106,.031)],GOLD,PAINT,24,Basis(Vector3.UP,-a).scaled_local(Vector3(1.4,1,.64)))
		turn(at,[Vector2(.16,.03),Vector2(.139,.031),Vector2(.09,.032),Vector2(0,.032)],GOLD)

func envelope(night: int):
	var white=night==3
	var wood=DUSK if white else WALNUT
	var trim=CYAN if white else GOLD
	# A fixed guardrail traces the actual collision boundary. The tall
	# screens outside it are independent and may leave the bridge entirely.
	for s in [-1.,1.]:
		for row in [[1.571,Rite.GATE,Rite.BAYS],[3.19,Rite.MOUTH,3]]:
			var length=Rite.BAY*row[2]
			var at=Vector3(s*row[0],0,row[1]-length*.5)
			for y in [.08,.215,.681,.793]:
				box(at+Vector3.UP*y,Vector3(.14,.064,length),wood,WOOD)
			box(at+Vector3.UP*.832,Vector3(.137,.016,length),trim,METAL)
			for i in row[2]+1:
				var post=Vector3(s*row[0],0,row[1]-i*Rite.BAY)
				box(post+Vector3.UP*.411,Vector3(.164,1.17,.164),wood,WOOD)
				for y in [.12,.847,.941]:
					box(post+Vector3.UP*y,Vector3(.18,.024,.18),trim)
				if i==row[2]: continue
				for j in 8:
					var bar=post+Vector3(0,.45,-(.5+j)*Rite.BAY/8.)
					box(bar,Vector3(.052,.444,.047),wood,WOOD)
					box(bar,Vector3(.058,.143,.143),trim if j%4==1 else SOOT,PAINT,Basis(Vector3.RIGHT,PI*.25))
		for y in [.11,.65,.809]:
			box(Vector3(s*2.36,y,Rite.MOUTH),Vector3(1.65,.079,.135),wood,WOOD)
		box(Vector3(s*1.26,1.8,Rite.GATE+.03),Vector3(.79,3.6,.085),wood,WOOD)
	# The memorial is now an island. Nothing covers the sky or the wings.
	box(Vector3(0,.19,-11.36),Vector3(6.6,.56,.12),wood,WOOD)

func beam(night: int,width: float,z: float,with_lamps: bool):
	var wood=DUSK if night==3 else RED
	var trim=CYAN if night==3 else GOLD
	var span=width*2.+.23
	box(Vector3(0,3.18,z),Vector3(span,.52,.26),wood,WOOD)
	for y in [2.93,3.058,3.38]:
		box(Vector3(0,y,z),Vector3(span+.028,.032,.285),trim)
	for s in [-1.,1.]:
		var p=Vector3(s*width,0,z)
		turn(p,[Vector2(.195,0.),Vector2(.18,.223),Vector2(.133,.273),Vector2(.133,2.689),Vector2(.196,2.774),Vector2(.195,2.99)],wood,WOOD,20)
		for y in [.262,.339,2.558,2.68]:
			turn(p,[Vector2(.142,y),Vector2(.15,y+.024),Vector2(.14,y+.058)],trim,PAINT,20)
		for j in 3:
			box(p+Vector3.UP*(2.733+j*.078),Vector3(.42+j*.23,.088,.368),SOOT if j!=1 else wood,WOOD)
			box(p+Vector3(-s*(.195+j*.109),2.733+j*.078,0),Vector3(.027,.093,.379),trim)
		if with_lamps: lantern(p+Vector3(-s*.369,2.254,.136),2.967,.74 if width>2 else .58)
		if z< -3.4 or night!=3: swag(Vector3(0,3.11,z+.172),Vector3(width*s,3.11,z+.172),.2 if width>2 else .08)
	rosette(Vector3(0,3.097,z+.243),.175)

func threshold(night: int):
	var white=night==3
	var trim=CYAN if white else GOLD
	pose=Transform3D(Basis(Vector3.UP,PI),Vector3.BACK*Rite.GATE)
	box(Vector3(0,3.15,.025),Vector3(1.93,1.04,.075),SOOT,WOOD)
	for side in [-1.,1.]:
		var p=Vector3(side*.453,1.28,0.)
		box(p,Vector3(.898,2.58,.108),DUSK if white else Color("822017"),WOOD)
		for x in 5: box(p+Vector3((x-2)*.163,0,.063),Vector3(.02,2.56,.028),SOOT,WOOD)
		for y in [.26,.629,1.925,2.376]:
			box(Vector3(.455*side,y,.098),Vector3(.9,.1,.058),SOOT)
			for x in [.11,.428,.767]:
				var pin=Vector3(side*x,y,.127)
				rod(pin,pin+Vector3.BACK*.032,.027,trim,PAINT)
		var at=Vector3(.202*side,1.27,.104)
		turn(at,[Vector2(.128,0.),Vector2(.128,.023),Vector2(.088,.036),Vector2(0,.041)],trim,METAL,28,FACE)
		turn(at+Vector3(0,-.074,.072),[Vector2(.113,0),Vector2(.102,.016),Vector2(.081,0.)],trim,PAINT,32,FACE)
		rod(at,at+Vector3.BACK*.092,.034,trim,PAINT)
		box(Vector3(.929*side,1.47,.055),Vector3(.153,3.01,.14),WALNUT,WOOD)
		box(Vector3(.891*side,1.47,.143),Vector3(.024,2.93,.034),trim)
		lantern(Vector3(1.211*side,1.966,.269),3.44,.676)
	box(Vector3(0,2.606,.11),Vector3(2.08,.246,.132),WALNUT,WOOD)
	for y in [2.508,2.701]: box(Vector3(0,y,.186),Vector3(2.06,.017,.021),trim)
	pose=Transform3D.IDENTITY

func coin(at: Vector3,r: float,rot=Basis.IDENTITY):
	# A square cut-out, not a black dot: the floor or the next sheet
	# remains visible through the punched hole.
	use(PAINT)
	for i in 24:
		var a=TAU*i/24.
		var v=Vector3(cos(a),sin(a),0.)
		point(at+rot*v*r,rot.z,MILK)
		point(at+rot*v*(r*.31/maxf(absf(v.x),absf(v.y))),rot.z,MILK)
		var k=count-2
		var j=k+2 if i<23 else k-46
		tri(k,k+1,j); tri(j,k+1,j+1)
		tri(k,j,k+1); tri(j,j+1,k+1)

func streamers(at: Vector3,length: float):
	for i in 3:
		var start=at+Vector3(.061*(i-1),0,.015*i)
		var end=start+Vector3(.044*sin(i*5.),-length*(.88+.08*cos(i*2.83)),.019)
		rod(start,end,.0039,IVORY,PAINT,4)
		for j in 5:
			var center=start.lerp(end,.134+.194*j)
			coin(center,.049+.019*(j%2),Basis(Vector3.UP,.4*cos(j+i)))
		box(end,Vector3(.049,.224,.005),IVORY,CLOTH,Basis(Vector3.BACK,.099*(i-1)))

func memorial(white: bool):
	pose=Transform3D(Basis.IDENTITY,Vector3(0,0,-11.23))
	# The shrine is free-standing. Leave the sky visible through its wings.
	var wood=DUSK if white else WALNUT
	for y in [.136,.353,3.231]:
		box(Vector3(0,y,-.084),Vector3(4.95,.152,.208),wood,WOOD)
		box(Vector3(0,y+.054,.022),Vector3(4.96,.013,.027),GOLD,METAL)
	box(Vector3(0,1.37,-.078),Vector3(.61,2.51,.117),SOOT,WOOD)
	for ring in [.713,.774]:
		turn(Vector3(0,2.305,-.038),[Vector2(ring,0.),Vector2(ring,.064),Vector2(ring-.021,.063)],GOLD,METAL,64,FACE)
	medallion()
	for s in [-1.,1.]:
		for x in [.917,1.624,2.328]:
			box(Vector3(s*x,1.75,-.071),Vector3(.106,3.42,.135),wood,WOOD)
			for y in [.29,.478,2.967,3.14]:
				box(Vector3(s*x,y,-.068),Vector3(.161,.054,.171),GOLD,METAL)
		for i in 5:
			box(Vector3(.48*s,.579+.162*i,.006),Vector3(.915,.026,.041),wood,WOOD)
		drape(1.979*s)
		for x in [1.1,1.42]:
			box(Vector3(x*s,1.768,.014),Vector3(.19,2.813,.022),Color.WHITE,SILK)
		if white: streamers(Vector3(s*1.773,3.1,.317),2.157)
		rosette(Vector3(s*2.012,1.762,.218),.196)
		swag(Vector3(0,3.356,.207),Vector3(s*2.391,3.383,.207),.278)
	pose=Transform3D.IDENTITY

func rail():
	for s in [-1.,1.]:
		var at=Vector3(1.269*s,0,-8.358)
		turn(at,[Vector2(.114,0),Vector2(.131,.11),Vector2(.069,.139),Vector2(.065,1.044),Vector2(.112,1.078),Vector2(.091,1.113),Vector2(0,1.131)],WALNUT,WOOD,12)
		for y in [.141,.793,1.02]:
			turn(at,[Vector2(.084,y),Vector2(.085,y+.031)],GOLD)
		var path=PackedVector3Array()
		for i in 25:
			var t=i/24.
			path.append(Vector3(s*t*2.79,.944+.166*t-.284*sin(t*TAU),-8.182-.149*t))
		sweep(path,.026,RED,THREAD)

func bouquet():
	rosette(Vector3.ZERO,.186)
	for side in [-1.,1.]:
		for i in 2:
			var path=PackedVector3Array()
			for j in 16:
				var t=j/15.
				path.append(Vector3(side*(.076+.05*i+.049*sin(t*5.05)),-t*(.441+.111*i),.02+.04*sin(t*8.14+i)))
			sweep(path,.016,RED,CLOTH,5)
			rod(path[-1],path[-1]-Vector3.UP*.044,.019,GOLD)

func candle(at: Vector3):
	turn(at,[Vector2(.105,0),Vector2(.118,.029),Vector2(.039,.061),Vector2(.025,.184),Vector2(.087,.242),Vector2(.101,.269),Vector2(.045,.276)],BRASS,METAL)
	turn(at,[Vector2(.048,.271),Vector2(.049,.519),Vector2(.044,.54),Vector2(0,.531)],MILK)
	rod(at+Vector3.UP*.52,at+Vector3.UP*.579,.005,NIGHT,PAINT)
	turn(at,[Vector2(0,.566),Vector2(.029,.589),Vector2(.018,.627),Vector2(0,.701)],WAX,FLAME,12)

func altar():
	for side in [-1.,1.]:
		for z in [-9.13,-9.764]:
			box(Vector3(1.314*side,.426,z),Vector3(.137,.857,.137),WALNUT,WOOD)
		candle(Vector3(1.281*side,.947,-9.462))
		var p=Vector3(side*Rite.RICE.x,.951,Rite.RICE.z)
		pose=Transform3D(Basis.from_scale(Vector3.ONE*1.48),p)
		bowl(Vector3.ZERO)
		pose=Transform3D.IDENTITY
	box(Vector3(0,.844,-9.434),Vector3(3.,.18,.92),WALNUT,WOOD)
	box(Vector3(0,.94,-9.434),Vector3(2.846,.012,.879),Color.WHITE,SILK)
	box(Vector3(0,.635,-8.976),Vector3(2.643,.596,.021),Color.WHITE,SILK)
	for y in [.375,.424,.808]:
		box(Vector3(0,y,-8.956),Vector3(2.645,.021,.021),Color.WHITE,BORDER)
	rosette(Vector3(0,.779,-8.93),.154)
	for s in [-1.,1.]: swag(Vector3(0,.825,-8.952),Vector3(1.253*s,.837,-8.952),.127)

func pair():
	for side in [-1.,1.]:
		var foot=Vector3(side*.022,0,0)
		var axis=Vector3(side*.009,.413,0)
		rod(foot,foot+axis,.012,RED,PAINT,8)
		for frac in [.711,.766,.922]:
			rod(foot+axis*frac,foot+axis*(frac+.037),.013,GOLD,PAINT,8)

# Only this wrist crosses into first person. Its borrowed sleeve and white
# knuckles echo the hands underneath the veil. The right hand stays free
# for the resident's own light. Local units are scaled with the camera rig.
func borrowed_hand(white: bool):
	var wrist=Vector3(-.231,-.217,-.389)
	var direction=Vector3(.43,.55,-.72).normalized()
	var cuff=Basis(Quaternion(Vector3.UP,direction))
	var skin=Color("ead5bf")
	var stitch=SOOT if white else GOLD
	var lining=IVORY if white else Color("902119")
	turn(wrist,[Vector2(.11,-.303),Vector2(.072,-.093),Vector2(.082,-.018),Vector2(.078,.0),Vector2(.034,.005)],lining,CLOTH,24,cuff)
	for y in [-.069,-.051,-.012]:
		turn(wrist,[Vector2(.083,y),Vector2(.084,y+.004)],stitch,PAINT,24,cuff)
	turn(wrist,[Vector2(.037,-.012),Vector2(.035,.031),Vector2(.044,.063),Vector2(.048,.089),Vector2(.038,.118),Vector2(.0,.13)],skin,PAINT,16,cuff.scaled_local(Vector3(1.,1.,.61)))
	var grip=wrist+direction*.102
	if white:
		pose=Transform3D(Basis(Vector3.FORWARD,.59).rotated(Vector3.RIGHT,-.86).scaled_local(Vector3(.56,.735,.56)),grip+Vector3(-.025,-.033,.033))
		pair()
		pose=Transform3D.IDENTITY
	else:
		rosette(grip+Vector3(.022,.02,-.033),.053)
		for s in [-1.,1.]:
			var thread=PackedVector3Array()
			for j in 19:
				var u=j/18.
				thread.append(grip+Vector3(.028+s*.018+.026*sin(u*6.+s),.027-.271*u,-.042+.024*sin(u*10.)))
			sweep(thread,.007,RED,THREAD,6)
	# Tips turn around the carried object instead of intersecting its stem.
	for i in 4:
		var knuckle=grip+Vector3(-.042+.002*i,.029-.016*i,-.004)
		var joint=knuckle+Vector3(.014+.002*i,.013,.034)
		var end=joint+Vector3(.038-.004*i,.004,-.009)
		rod(knuckle,joint,.009,skin,PAINT,8)
		rod(joint,end,.008,skin,PAINT,8)
		rod(end,end+Vector3(.007,-.001,-.008),.0065,SOOT,PAINT,7)
	var thumb=wrist+Vector3(.037,.022,-.017)
	var bend=grip+Vector3(.035,-.019,.027)
	rod(thumb,bend,.015,skin,PAINT,10)
	rod(bend,bend+Vector3(-.011,.034,-.006),.012,skin,PAINT,10)
	if not white:
		turn(wrist,[Vector2(.046,.009),Vector2(.046,.019)],RED,THREAD,20,cuff)
		rosette(wrist+Vector3(-.004,.036,.024),.017)

func seventh_seat():
	for x in [-.254,.254]:
		for z in [-.218,.218]: box(Vector3(x,-.489,z),Vector3(.068,.882,.068),WALNUT,WOOD)
	soft(Vector3(0,-.069,0),Vector3(.743,.093,.631),.047,WALNUT,WOOD)
	soft(Vector3(0,-.012,0),Vector3(.702,.023,.579),.019,RED,WOOD)
	for x in [-.136,.136]:
		soft(Vector3(x,.011,.165),Vector3(.046,.021,.153),.021,MILK,GLAZE)
	var at=Vector3(0,0,-.096)
	for row in [[.025,.441,.05,.177],[.078,.369,.061,.144],[.63,.353,.06,.139]]:
		soft(at+Vector3.UP*row[0],Vector3(row[1],row[2],row[3]),.014,NIGHT,WOOD)
	box(at+Vector3.UP*.373,Vector3(.305,.557,.084),NIGHT,PAINT)
	for x in [-.14,.14]:
		box(at+Vector3(x,.36,.047),Vector3(.011,.512,.008),GOLD)
	for y in [.116,.611,.665]:
		box(at+Vector3(0,y,.016),Vector3(.352,.012,.124),GOLD)

func mourner():
	# Folded paper robe, a scalloped hem and two long, empty sleeves.
	var flat=Basis.from_scale(Vector3(1.,1.,.634))
	turn(Vector3.ZERO,[Vector2(.29,.039),Vector2(.282,.428),Vector2(.197,.886),Vector2(.249,1.304),Vector2(.173,1.377),Vector2(.071,1.41)],DUSK,CLOTH,10,flat)
	for y in [.103,.144,.827,.902]:
		var r=.293 if y<.3 else .222
		turn(Vector3.ZERO,[Vector2(r,y),Vector2(r,y+.021)],IVORY,PAINT,10,flat)
	for s in [-1.,1.]:
		var arm=Vector3(s*.224,.739,.026)
		turn(arm,[Vector2(.114,0),Vector2(.083,.16),Vector2(.108,.487),Vector2(.073,.59),Vector2(0,.614)],CYAN,CLOTH,8,Basis(Vector3.BACK,.165*s))
		box(Vector3(s*.263,.707,.079),Vector3(.151,.119,.111),IVORY,CLOTH)
		box(Vector3(s*.085,1.164,.166),Vector3(.088,.473,.017),MILK,CLOTH,Basis(Vector3.BACK,-s*.502))
		for i in 4: box(Vector3(s*(.227+.02*i),.593+i*.009,.101),Vector3(.016,.127,.032),MILK)
		soft(Vector3(s*.152,.046,.043),Vector3(.16,.085,.382),.043,NIGHT,WOOD)
	rod(Vector3.UP*1.295,Vector3.UP*1.534,.081,IVORY,PAINT,9)

func head():
	soft(Vector3.ZERO,Vector3(.364,.417,.268),.031,IVORY,PAINT)
	soft(Vector3(0,.186,-.021),Vector3(.392,.149,.307),.053,NIGHT,PAINT)
	for s in [-1.,1.]:
		turn(Vector3(s*.208,.217,-.047),[Vector2(.048,-.091),Vector2(.104,-.053),Vector2(.11,.047),Vector2(.084,.092),Vector2(0,.116)],SOOT,PAINT,9)
		box(Vector3(s*.19,.06,-.028),Vector3(.039,.291,.206),NIGHT)
		rosette(Vector3(s*.215,.17,.063),.076)
		rod(Vector3(s*.204,.14,.074),Vector3(s*.204,-.114,.074),.005,GOLD,PAINT)
		rod(Vector3(s*.204,-.114,.074),Vector3(s*.204,-.189,.074),.014,RED,PAINT)

func proscenium():
	# The silk tears all the way through. Keep a frame but no backing wall.
	for s in [-1.,1.]:
		box(Vector3(s*2.64,1.617,-10.458),Vector3(.25,3.251,.29),WALNUT,WOOD)
	for y in [.29,3.013]:
		box(Vector3(0,y,-10.268),Vector3(5.72,.258,.145),RED,WOOD)
		for dy in [-.106,.106]:
			box(Vector3(0,y+dy,-10.188),Vector3(5.72,.018,.029),GOLD)
		for i in 30:
			box(Vector3((i-14.5)*.185,y,-10.174),Vector3(.089,.089,.039),GOLD,PAINT,Basis(Vector3.BACK,PI*.25))
	for s in [-1.,1.]:
		pose=Transform3D(Basis.IDENTITY,Vector3(0,0,-10.203))
		drape(s*2.52)
		rosette(Vector3(2.532*s,1.843,.169),.26)
		swag(Vector3(0,3.452,.14),Vector3(s*2.633,3.435,.14),.305)
		pose=Transform3D.IDENTITY
		# Plum branches against the translucent stage.
		for i in 4:
			var p=Vector3(s*(2.536-.19*i),2.349+.157*i,-10.148)
			rod(p,p+Vector3(-s*.207,.167,.014),.028-.004*i,SOOT,PAINT,5)
			var shoot=p+Vector3(-s*.206,-.103,.013)
			rod(p,shoot,.012,SOOT,PAINT,5)
			for j in 5:
				var a=TAU*j/5.
				var petal=shoot+Vector3(.047*sin(a),.047*cos(a),0.)
				rod(petal,petal+Vector3.BACK*.016,.037,RED,PAINT,8)
			rod(shoot,shoot+Vector3.BACK*.026,.022,GOLD,PAINT,8)

func tie():
	for side in [-1.,1.]:
		rod(Vector3(0,0,0),Vector3(side*.048,1.873,0),.011,RED,THREAD)
		var path=PackedVector3Array()
		for j in 25:
			var a=TAU*j/24.
			path.append(Vector3(.154*side*sin(a*.5),.106*sin(a),.025*cos(a)))
		sweep(path,.014,RED,THREAD)
		rod(Vector3(0,-.027,0),Vector3(.053*side,-.331,0),.009,RED,THREAD)
		turn(Vector3(.053*side,-.334,0),[Vector2(.052,-.226),Vector2(.032,-.04),Vector2(.015,.012)],RED,THREAD,16)
		rod(Vector3(.053*side,-.384,0),Vector3(.053*side,-.351,0),.038,GOLD,PAINT)
	turn(Vector3.ZERO,[Vector2(.081,0),Vector2(.064,.057),Vector2(.033,.068),Vector2(0,.068)],GOLD,METAL,16,FACE)

extends "res://scripts/campaign/casting_surface.gd"
## The two donated benches are 2 m across, with a 1.95 x 1.13 m insert.
## The local origin is the top of that insert. The clerk and doctor sit
## on -Z; the player sees that side from the dormitory in the morning.
const TOP=.955
const ENAMEL=Color("4779b0")
const BOTTLE=Color("254579")
const TAR=Color("283141")
const BONE=Color("f3ecd4")
const OCHRE=Color("d4a763")
const RUST=Color("984635")
const DIAL=Basis(Vector3.RIGHT,-1.39)

static func install(ward: Node3D):
	if ward.has_node("PulseStation"): return
	for medical in [false,true]:
		var at=Vector3(7 if medical else -7,TOP,3)
		var station=new()
		station.pedestals(medical)
		if medical: station.pressure_set()
		else: station.sorter()
		station.attach(ward,"PulseStation" if medical else "RegistryStation").position=at
		# Use the existing shift parents. No process, additional light, solid
		# or interaction target; idle night service follows the same ownership.
		var closed=new()
		closed.after_hours(medical)
		closed.attach(ward.vacant,"SealedKit" if medical else "ReturnedFiles").position=at
		var work=new()
		if medical: work.dressing_tray()
		else: work.seal()
		work.attach(ward.serving,"Dressings" if medical else "StampPad").position=at

func pedestals(medical: bool):
	var shade=ENAMEL if medical else Color("736256")
	# Rolled return and dark gasket finish the white laminate without
	# covering either printed mark or the plate on the visitor's side.
	for side in [-1,1]:
		box(Vector3(0,-.024,side*.573),Vector3(1.98,.036,.014),LIGHT,ZINC)
		box(Vector3(0,-.045,side*.575),Vector3(1.98,.008,.016),TAR)
		box(Vector3(side*.982,-.024,0),Vector3(.014,.036,1.132),LIGHT,ZINC)
		var x=.556*side
		# Wheels sit inside the workbench legs, leaving a clear knee well.
		for dx in [-.153,.153]:
			for z in [-.348,.205]:
				var axle=Vector3(x+dx,-TOP+.039,z)
				rod(axle-Vector3.RIGHT*.014,axle+Vector3.RIGHT*.014,.039,TAR,PAINT,12)
				box(axle+Vector3.UP*.035,Vector3(.044,.038,.031),LIGHT,ZINC)
		for y in [-.852,-.224]:
			soft(Vector3(x,y,-.063),Vector3(.414,.034,.684),.016,shade)
		for dx in [-.192,.192]:
			box(Vector3(x+dx,-.538,-.064),Vector3(.022,.60,.66),shade)
		box(Vector3(x,-.538,.238),Vector3(.378,.60,.026),TAR)
		if side>0:
			for i in 3:
				var y=-.335-i*.201
				box(Vector3(x,y,-.37),Vector3(.361,.196,.049),BOTTLE)
				box(Vector3(x,y,-.402),Vector3(.34,.18,.019),shade)
				box(Vector3(x,y-.033,-.415),Vector3(.119,.043,.008),LIGHT,ZINC)
				box(Vector3(x,y-.033,-.42),Vector3(.101,.029,.004),BONE if i else OCHRE)
				var a=Vector3(x,y+.037,-.414)
				sweep(PackedVector3Array([a+Vector3(-.082,0,0),a+Vector3(-.073,0,-.03),a+Vector3(.073,0,-.03),a+Vector3(.082,0,0)]),.008,LIGHT,ZINC)
		else:
			box(Vector3(x,-.545,-.061),Vector3(.38,.019,.66),shade)
			for i in 2:
				var level=-.835+.30*i
				for j in 3:
					var pos=Vector3(x+.009*sin(i+j),level+.039+.077*j,-.133+.018*sin(3*j+i))
					if medical:
						soft(pos,Vector3(.32,.077,.474),.035,BONE if j!=1 else Color("a8cbe6"),CLOTH,Basis.IDENTITY,.026)
						box(pos+Vector3(0,0,-.237),Vector3(.256,.005,.003),ENAMEL)
					else:
						box(pos,Vector3(.33,.075,.455),OCHRE if (i+j)%2 else BONE)
						box(pos+Vector3(0,0,-.229),Vector3(.064,.076,.006),shade)

func pressure_set():
	# Aneroid dial faces the clinician. Its shell and hose swivel remain
	# readable from the other side, behind the live green queue terminal.
	var base=Vector3(.764,0,-.309)
	soft(base+Vector3.UP*.017,Vector3(.271,.034,.209),.029,TAR)
	soft(base+Vector3.UP*.033,Vector3(.241,.018,.185),.022,ENAMEL)
	rod(base+Vector3.UP*.038,base+Vector3.UP*.202,.022,LIGHT,ZINC,16)
	var centre=base+Vector3.UP*.224
	turn(centre,[Vector2(0,-.06),Vector2(.087,-.06),Vector2(.107,-.042),Vector2(.107,.024),Vector2(.102,.034),Vector2(.09,.034),Vector2(.09,.02)],BOTTLE,PAINT,32,DIAL)
	turn(centre,[Vector2(.104,.031),Vector2(.101,.038),Vector2(.09,.038),Vector2(.088,.026)],LIGHT,ZINC,32,DIAL)
	turn(centre,[Vector2(.09,.026),Vector2(0,.026)],BONE,PAINT,32,DIAL)
	for i in 31:
		var angle=-2.29+.151*i
		var rot=DIAL*Basis(Vector3.UP,angle)
		var major=i%5==0
		box(centre+rot*Vector3(0,.027,-.074),Vector3(.003 if major else .002,.001,.017 if major else .009),RUST if i>23 else TAR,PAINT,rot)
	var needle=DIAL*Basis(Vector3.UP,-2.29)
	box(centre+needle*Vector3(0,.029,-.023),Vector3(.004,.003,.086),RUST,PAINT,needle)
	rod(centre+DIAL.y*.029,centre+DIAL.y*.036,.009,TAR,PAINT)
	# Folded cuff, webbing and the hand bulb rest on the doctor's side.
	var cuff=Vector3(.474,0,-.232)
	for y in [.024,.065]:
		soft(cuff+Vector3.UP*y,Vector3(.17,.044,.225),.022,Color("59717d"),CLOTH,Basis.IDENTITY,.013)
	box(cuff+Vector3.UP*.088,Vector3(.169,.005,.064),TAR)
	box(cuff+Vector3(.039,.092,0),Vector3(.063,.004,.048),IVORY)
	sweep(PackedVector3Array([centre+Vector3(-.083,-.064,0),base+Vector3(-.124,.091,.015),base+Vector3(-.144,.029,.048),cuff+Vector3(.104,.014,.053),cuff+Vector3(.078,.022,.06)]),.007,TAR,PAINT)
	var bulb=Vector3(.407,.035,-.422)
	turn(bulb,[Vector2(0,0),Vector2(.022,.008),Vector2(.034,.038),Vector2(.032,.077),Vector2(.012,.109),Vector2(.011,.127)],TAR,PAINT,16,AXLE)
	rod(bulb+Vector3.RIGHT*.115,bulb+Vector3.RIGHT*.143,.009,LIGHT,ZINC)
	sweep(PackedVector3Array([bulb+Vector3.RIGHT*.14,bulb+Vector3(.174,-.015,.009),bulb+Vector3(.178,-.023,.047),cuff+Vector3(.065,.022,-.098)]),.006,TAR,PAINT)

func sorter():
	# Folded steel sorter; tabs and loose sheets, not more floating signage.
	var at=Vector3(.699,0,-.332)
	soft(at+Vector3.UP*.011,Vector3(.445,.022,.277),.018,BOTTLE)
	for i in 3:
		var back=at+Vector3(0,.075,(i-1)*.076)
		box(back,Vector3(.413,.138,.014),ENAMEL)
		var paper=back+Vector3(.009*(i-1),.04+.033*i,-.033)
		var col=[OCHRE,BONE,Color("be7953")][i]
		box(paper,Vector3(.365,.19,.024),col)
		box(paper+Vector3(0,.015,0),Vector3(.33,.19,.011),BONE)
		box(paper+Vector3((i-1)*.118,.104,-.009),Vector3(.095,.036,.006),col)
	for side in [-1,1]:
		box(at+Vector3(.209*side,.089,0),Vector3(.012,.15,.249),BOTTLE)
		rod(at+Vector3(-.21,.145,.119*side),at+Vector3(.21,.145,.119*side),.006,LIGHT,ZINC)

func after_hours(medical: bool):
	# Weighted feet straddle the old shift board; preserve both printed faces.
	for side in [-1,1]:
		soft(Vector3(.527*side,.006,.196),Vector3(.073,.012,.214),.015,TAR)
		box(Vector3(.545*side,.014,.14),Vector3(.041,.016,.028),LIGHT,ZINC)
	var at=Vector3(-.715,0,-.25)
	if medical:
		soft(at+Vector3.UP*.082,Vector3(.428,.164,.286),.031,ENAMEL)
		soft(at+Vector3.UP*.143,Vector3(.43,.013,.288),.032,TAR)
		soft(at+Vector3.UP*.173,Vector3(.432,.049,.29),.031,BONE)
		for side in [-1,1]:
			box(at+Vector3(side*.139,.128,-.147),Vector3(.037,.061,.012),LIGHT,ZINC)
			box(at+Vector3(side*.139,.123,-.155),Vector3(.022,.028,.007),TAR)
		for size in [Vector3(.091,.028,.005),Vector3(.028,.092,.005)]:
			box(at+Vector3(0,.077,-.145),size,BONE)
		sweep(PackedVector3Array([at+Vector3(-.083,.196,0),at+Vector3(-.071,.238,0),at+Vector3(.071,.238,0),at+Vector3(.083,.196,0)]),.011,BOTTLE,PAINT)
	else:
		for i in 3:
			var centre=at+Vector3(.012*i,.029+.058*i,.005*i)
			box(centre,Vector3(.347,.055,.414),BONE)
			box(centre+Vector3.UP*.028,Vector3(.366,.005,.424),OCHRE)
			box(centre+Vector3.FORWARD*.209,Vector3(.362,.059,.007),OCHRE)
			box(centre+Vector3.FORWARD*.214,Vector3(.17,.025,.003),IVORY)
		for dx in [-.121,.121]:
			box(at+Vector3(dx,.091,.005),Vector3(.016,.181,.438),BOTTLE)

func dressing_tray():
	# Low enamel tray on the visitor's left, clear of the apothecary and
	# the transfer chart. Rolled gauze has a real open centre.
	var at=Vector3(-.669,0,.346)
	soft(at+Vector3.UP*.014,Vector3(.471,.028,.256),.035,BOTTLE)
	soft(at+Vector3.UP*.021,Vector3(.448,.017,.235),.029,BONE)
	for i in 2:
		var roll=at+Vector3(-.125+.089*i,.029,.03-.066*i)
		turn(roll,[Vector2(.041,0),Vector2(.044,.005),Vector2(.044,.074),Vector2(.041,.078),Vector2(.018,.078),Vector2(.017,.075),Vector2(.017,0)],BONE,CLOTH,20)
		turn(roll,[Vector2(.045,.024),Vector2(.045,.046)],ENAMEL,PAINT,20)
	for side in [-1,1]:
		var handle=at+Vector3(.118+side*.026,.036,.07)
		turn(handle,[Vector2(.024,0),Vector2(.024,.006),Vector2(.018,.006),Vector2(.018,0)],LIGHT,ZINC,16)
		rod(handle+Vector3(0,.003,-.021),at+Vector3(.118-side*.007,.04,-.091),.004,LIGHT,ZINC)

func seal():
	var at=Vector3(-.637,0,.364)
	soft(at+Vector3.UP*.014,Vector3(.198,.028,.137),.023,TAR)
	soft(at+Vector3.UP*.027,Vector3(.176,.012,.114),.019,RUST)
	var stamp=at+Vector3(-.192,0,.022)
	turn(stamp,[Vector2(.057,0),Vector2(.057,.017),Vector2(.042,.025),Vector2(.021,.042),Vector2(.019,.092),Vector2(.035,.101),Vector2(.041,.13),Vector2(.033,.147),Vector2(0,.154)],RUST,PAINT,18)
	turn(stamp,[Vector2(.058,.009),Vector2(.058,.018),Vector2(.036,.028)],LIGHT,ZINC,18)
	# A tethered pen angled away from the moving carbon copy.
	var pen=at+Vector3(.189,.011,.077)
	var end=pen+Vector3(-.042,0,-.173)
	rod(pen,end,.009,BOTTLE,PAINT)
	rod(pen,pen+Vector3(.006,0,.025),.005,LIGHT,ZINC)
	sweep(PackedVector3Array([end,end+Vector3(.02,-.006,-.029),end+Vector3(.055,-.006,-.017),end+Vector3(.082,-.006,.052),end+Vector3(.098,-.005,.061)]),.003,TAR,PAINT,6)

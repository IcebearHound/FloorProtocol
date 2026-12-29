extends "res://scripts/campaign/safe07_joinery.gd"
## The two arms of the cross hall are deliberately different: the west
## receives baggage from the yard, the east is a lighted waiting room.
## Both connect to the night corridor without entering the staff booths.
const WOOD_TOP=Color("c89b68")

static func install(plant: Node3D,materials: Dictionary):
	for key in ["DiningHall","ReceivingLock","Freight","DayRoom"]:
		var wing=new()
		wing.begin(plant,key,materials)
		match key:
			"DiningHall": wing.dining()
			"ReceivingLock": wing.receiving()
			"Freight": wing.freight()
			"DayRoom": wing.day_room()
		wing.finish()

func beam(at: Vector3,w: float):
	box(at,Vector3(w,.386,.345),SAGE,SHEET)
	box(at+Vector3.DOWN*.181,Vector3(w+.026,.063,.402),OXIDE,GLAZED)
	for side in [-1,1]:
		box(at+Vector3(0,-.131,side*.177),Vector3(w,.016,.019),GOLD,BRUSH)

func post(x: float,z: float):
	var at=Vector3(x,1.6,z)
	box(at,Vector3(.242,3.2,.244),MOSS,SHEET)
	solid(at,Vector3(.248,3.2,.248))
	for y in [.152,2.761]:
		box(Vector3(x,y,z),Vector3(.297,.302,.299),OXIDE,GLAZED)
		box(Vector3(x,y+.135,z),Vector3(.317,.034,.317),GOLD,METAL)
	for side in [-1,1]:
		box(Vector3(x,1.467,z+.126*side),Vector3(.133,2.346,.027),SAGE,GLAZED)

func ceiling_panel(at: Vector3,width: float,length: float):
	locate(at)
	var span=Vector3(width,.083,length)
	box(Vector3(0,3.062,0),Vector3(width+.123,.229,length+.123),OXIDE,SHEET)
	box(Vector3(0,2.914,0),span,MILK,STRIP)
	for side in [-1,1]:
		box(Vector3(.5*width*side,2.933,0),Vector3(.07,.126,length),ALLOY,BRUSH)
	for i in 6: box(Vector3(0,2.876,(i-2.5)*length*.2),Vector3(width,.064,.041),OXIDE,GLAZED)
	box(Vector3(0,2.877,0),Vector3(.044,.063,length),MOSS,GLAZED)
	task_light(room,at+Vector3.UP*2.77,4.4,1.59,false)

func dining():
	# The hot pass and the accessible place sit inside the north alcove.
	# Keep the original 1.9 m central approach plus a cook's side aisle.
	locate(Vector3(0,0,-2))
	beam(Vector3(.226,2.989,0),7.537)
	for side in [-1,1]:
		post(1.082*side,0.)
		var edge=3.506 if side<0 else 2.41
		var x=(edge+1.13)*side*.5
		var span=edge-1.13
		box(Vector3(x,.518,0),Vector3(span,1.036,.169),MOSS,SHEET)
		solid(Vector3(x,.518,0),Vector3(span,1.036,.176))
		box(Vector3(x,1.057,0),Vector3(span,.07,.228),WOOD_TOP,WOOD)
		box(Vector3(x,.114,0),Vector3(span,.227,.195),OXIDE,GLAZED)
		box(Vector3(x,1.95,0),Vector3(span,1.718,.014),ALLOY,SCREEN)
		for y in [1.24,2.231,2.684]:
			box(Vector3(x,y,0),Vector3(span,.025,.068),ALLOY,BRUSH)
	post(2.471,0.)
	plaque(Vector3(0,2.653,.204),2.416,"03","集 中 配 餐",CLARET,.322)
	box(Vector3(0,2.814,.192),Vector3(2.548,.132,.044),OXIDE,GLAZED)
	# Two long trestles give the dining room capacity for the full intake.
	for side in [-1,1]:
		locate(Vector3(2.459*side,0,1.77),PI*.5)
		soft(Vector3(0,.754,0),Vector3(2.224,.076,.76),.072,WOOD_TOP,WOOD)
		solid(Vector3(0,.401,0),Vector3(2.22,.802,1.641),"seat")
		for dz in [-.645,.645]:
			soft(Vector3(0,.427,dz),Vector3(2.118,.07,.333),.057,MOSS if side>0 else CLAY,GLAZED)
			for x in [-.865,.865]:
				var foot=Vector3(x,.037,dz)
				rod(foot,foot+Vector3.UP*.383,.029,ALLOY,BRUSH)
				rod(foot,foot-Vector3.BACK*dz,.033,OXIDE,BRUSH)
				rod(Vector3(x,.037,dz*.266),Vector3(x,.732,dz*.266),.041,ALLOY,BRUSH)
		box_light(Vector3(0,2.767,0),1.689)
		task_light(room,Vector3(2.459*side,2.667,1.77),3.7,1.28)
		if side<0:
			tray(Vector3(-.695,.796,.05),.48,.316,IVORY)
			mug(Vector3(-.693,.813,-.021),MOSS)
			mug(Vector3(-.531,.813,.092),MILK)
			for j in 4: book(Vector3(.781,.792+j*.038,.084),[JADE,CLAY,MOSS,IVORY][j],.092*j,1.06)
		else:
			mug(Vector3(.563,.797,.191),MILK)
			pot(Vector3(.873,.793,-.106),MOSS,1.114)
			tray(Vector3(-.531,.796,.07),.481,.313,MOSS)
	locate(Vector3(0,0,3.368))
	beam(Vector3(0,2.976,0),7.138)
	for side in [-1,1]:
		post(side*1.528,0.)
		var sign_x=2.53*side
		box(Vector3(sign_x,2.607,0),Vector3(1.783,.417,.149),MOSS,GLAZED)
		words(Vector3(sign_x,2.621,.078),"←   西 寝 室" if side<0 else "东 寝 室   →",.166)
		box(Vector3(sign_x,2.427,0),Vector3(1.761,.026,.167),ALLOY,BRUSH)
	plaque(Vector3(0,2.634,.124),2.756,"03","餐厅  /  住宿区",OXIDE,.377)
	words(Vector3(0,2.644,.082),"值 守 直 线    ↑      七 号 梯    ↖",.147,MILK,PI)
	ceiling_panel(Vector3(-2.563,0,5.407),1.547,2.293)

func receiving():
	# Glazed draught lobby: the 3.6 m centre opening serves two abreast.
	screen(Vector3(-9.877,0,7.256),0.,2.108)
	screen(Vector3(-3.398,0,7.256),0.,3.652)
	locate(Vector3(-7.,0,7.256))
	beam(Vector3(0,2.994,0),3.802)
	for side in [-1,1]:
		post(side*1.81,0.)
		# Kick plates rise from the foot; the brass handrails really return.
		var x=side*1.8
		tube([Vector3(x,1.257,.124),Vector3(x,1.257,.246),Vector3(x,.643,.246),Vector3(x,.643,.124)],.022,ALLOY,BRUSH)
		box(Vector3(x,2.242,.136),Vector3(.112,.232,.025),SAGE,STRIP)
	locate(Vector3(-7,0,11.658),PI)
	for x in [-2.693,2.746]:
		box(Vector3(x,1.567,-.132),Vector3(1.613,1.602,.097),OXIDE,GLAZED)
		box(Vector3(x,1.567,-.064),Vector3(1.524,1.491,.043),SAGE,GLAZED)
		for i in 22:
			box(Vector3(x,.872+i*.066,-.021),Vector3(1.477,.083,.027),ALLOY,BRUSH,Basis(Vector3.RIGHT,-.627))
		for j in [-.363,.363]:
			box(Vector3(x+j,1.581,.001),Vector3(.084,1.479,.033),OXIDE,GLAZED)
	# Actual lower rail and shoe mat separate the outside transfer doors.
	runner(Vector3(0,.007,.778),Vector2(3.481,1.483),Color("5c6256"))
	locate(Vector3(-12.193,0,1.076),-PI*.5)
	box_light(Vector3(0,2.765,0),2.294)
	task_light(room,Vector3(-12.192,2.643,1.098),3.83,1.45)
	locate(Vector3(-12.157,0,-1.862))
	plaque(Vector3(0,2.054,0),1.991,"西","寝 室    →",MOSS,.323)

func suitcase(at: Vector3,tint: Color):
	soft(at+Vector3.UP*.18,Vector3(.637,.356,.353),.062,tint,SHEET,Basis.IDENTITY,.047)
	for dx in [-.207,.207]:
		soft(at+Vector3(dx,.184,0),Vector3(.048,.359,.36),.009,KRAFT,WOOD)
	tube([at+Vector3(-.087,.347,0),at+Vector3(-.087,.416,0),at+Vector3(.089,.416,0),at+Vector3(.089,.347,0)],.017,RUBBER)
	box(at+Vector3(.137,.224,.181),Vector3(.156,.089,.009),MILK,GLAZED,Basis(Vector3.BACK,-.143))
	for i in 6: box(at+Vector3(.091+.012*i,.227,.187),Vector3(.008,.033,.003),INK)

func freight():
	screen(Vector3(-15.38,0,4.224),PI*.5,1.633)
	staff_door(Vector3(-15.38,0,7.091),PI*.5,1.447,"转 运 库")
	locate(Vector3(-15.38,0,5.705),PI*.5)
	solid(Vector3(0,1.545,0),Vector3(1.358,3.09,.157))
	box(Vector3(0,2.576,0),Vector3(1.354,1.248,.158),MOSS,SHEET)
	box(Vector3(0,.288,0),Vector3(1.342,.576,.152),MOSS,GLAZED)
	for j in 14:
		box(Vector3(.089*j-.576,1.749,.022),Vector3(.086,.519,.024),RUBBER)
	# Roller conveyor through a strip curtain into the fenced store.
	solid(Vector3(0,.338,.211),Vector3(1.133,.685,2.899),"counter")
	for j in 21:
		var z=-1.138+j*.137
		rod(Vector3(-.51,.657,z),Vector3(.51,.657,z),.059,ALLOY,BRUSH,16)
	for side in [-1,1]:
		box(Vector3(.531*side,.603,.229),Vector3(.067,.203,2.951),OXIDE,GLAZED)
		box(Vector3(.529*side,.701,.229),Vector3(.082,.044,2.978),GOLD,GLAZED)
		for z in [-.946,1.504]:
			box(Vector3(.518*side,.276,z),Vector3(.047,.551,.108),ALLOY,BRUSH)
	# Read the same queue number on the travelling case and its register.
	plaque(Vector3(.371,2.221,.117),1.987,"B","行李转运",CLARET,.321)
	locate(Vector3(-14.627,0,5.688),PI*.5)
	suitcase(Vector3(0,.72,0),CLAY)
	box(Vector3(0,.896,.187),Vector3(.228,.106,.008),MILK,GLAZED)
	words(Vector3(0,.898,.195),"B–07",.077,INK)
	locate(Vector3(-17.454,0,5.728),PI*.5)
	counter(Vector3(.121,0,.294),3.734,.747,.556)
	for i in 5:
		box(Vector3((i-2)*.749,1.762,.266),Vector3(.063,2.069,.551),OXIDE,BRUSH)
	for j in 3:
		var h=.773+j*.622
		box(Vector3(0,h-.028,.273),Vector3(3.076,.056,.554),ALLOY,BRUSH)
		for i in 4:
			if i==3 and j==0: continue
			suitcase(Vector3((i-1.5)*.749,h,.279),[NAVY,CLAY,SAGE,KRAFT][(i+j)%4])
	box_light(Vector3(0,2.939,1.163),2.926)
	task_light(room,Vector3(-16.247,2.782,5.73),3.46,1.17)
	ceiling_panel(Vector3(-12.296,0,5.25),1.392,2.053)
	seats(Vector3(-12.346,0,7.294),PI,4)

func day_room():
	# Keep the stretcher-width link between clinic and the lift clear.
	# In the return, the bench looks across a low reading table to water.
	ceiling_panel(Vector3(12.661,0,5.568),1.536,2.561)
	seats(Vector3(13.226,0,7.298),PI,5)
	locate(Vector3(13.246,0,6.251))
	soft(Vector3(0,.448,0),Vector3(1.971,.069,.62),.084,WOOD_TOP,WOOD)
	for dx in [-.811,.811]:
		for dz in [-.205,.205]:
			rod(Vector3(dx,.018,dz),Vector3(dx,.428,dz),.026,ALLOY,BRUSH)
	solid(Vector3(0,.236,0),Vector3(1.973,.472,.62),"seat")
	for i in 3: book(Vector3(-.577,.482+.038*i,-.033),[MOSS,CLAY,NAVY][i],i*.132,1.128)
	mug(Vector3(.615,.484,-.061),MILK)
	locate(Vector3(15.483,0,5.873),-PI*.5)
	counter(Vector3(0,0,.321),1.898,.827,.626,MOSS)
	solid(Vector3(0,.418,.321),Vector3(1.891,.833,.633),"counter")
	print_frame(Vector3(0,1.786,.026),1.619,MOSS,5)
	tray(Vector3(-.361,.828,.331),.747,.395,MILK)
	for x in [-.573,-.368,-.166]:
		mug(Vector3(x,.849,.309),MOSS)
	pot(Vector3(.513,.83,.356),CLAY,1.546)
	locate(Vector3(13.44,0,1.054),-PI*.5)
	box_light(Vector3(0,2.823,1.145),2.81)
	task_light(room,Vector3(12.225,2.713,1.067),4.05,1.48,false)
	# Thick frosted glass set above the return rail, backlit by the yard.
	box(Vector3(0,1.994,.047),Vector3(4.485,1.387,.087),OXIDE,GLAZED)
	for i in 4:
		var x=(i-1.5)*1.10
		box(Vector3(x,1.991,.102),Vector3(1.033,1.304,.032),SAGE,STRIP)
		for j in 8: box(Vector3(x+.121*j-.419,1.99,.13),Vector3(.018,1.29,.029),ALLOY,BRUSH)
		box(Vector3(x,2.265,.131),Vector3(1.1,.051,.036),MOSS,GLAZED)
	box(Vector3(0,1.317,.108),Vector3(4.594,.067,.215),ALLOY,BRUSH)
	locate(Vector3(12.172,0,-1.861))
	plaque(Vector3(0,2.054,0),1.991,"东","←    寝 室",MOSS,.323)

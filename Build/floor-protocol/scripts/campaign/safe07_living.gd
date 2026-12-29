extends "res://scripts/campaign/safe07_joinery.gd"
## The cross-aisle in each four-bed ward ends in a private wash lobby.
## A fixed return hides the WC and shower from the beds. The dry side is
## for changing and laundry; no plumbing crosses a bedroom doorway.
const TILE=Color("ccd9cb")
const TOWELLING=Color("b5ccc3")
const CERAMIC=Color("ebeadc")
const COVE=Color("35615b")

static func install(plant: Node3D,materials: Dictionary):
	for side in [-1,1]:
		var suite=new()
		suite.begin(plant,"WestBath" if side<0 else "EastBath",materials)
		suite.threshold(side)
		suite.wash(side)
		suite.privy(side)
		suite.shower(side)
		suite.change(side)
		suite.laundry(side)
		suite.finish()

func threshold(side: int):
	locate(Vector3(side*10.89,0,-6.68),-side*PI*.5)
	for x in [-.833,.833]:
		box(Vector3(x,1.185,0),Vector3(.073,2.37,.238),OXIDE,GLAZED)
		box(Vector3(x,.484,0),Vector3(.084,.954,.245),ALLOY,BRUSH)
	box(Vector3(0,2.778,0),Vector3(1.68,.844,.181),MILK,GLAZED)
	box(Vector3(0,2.372,0),Vector3(1.728,.079,.235),OXIDE,GLAZED)
	plaque(Vector3(0,2.675,.112),1.552,"水","盥洗 / 更衣",MOSS,.267)
	# Flush sill and removable floor grid beneath the wet-side rail.
	box(Vector3(0,.004,0),Vector3(1.599,.008,.242),ALLOY,BRUSH)
	for x in [-.68,-.34,0.,.34,.68]:
		box(Vector3(x,.009,0),Vector3(.282,.003,.094),OXIDE)
	locate(Vector3(side*12.137,0,-6.68),side*PI*.5)
	box_light(Vector3(-.24*side,2.845,0),2.23)
	task_light(room,Vector3(12.134*side,2.772,-6.459),4.,1.23,false)
	locate(Vector3(10.789*side,0,-4.016),-side*PI*.5)
	print_frame(Vector3(0,1.818,0),1.565,MOSS,2 if side>0 else 4)
	if side<0:
		seats(Vector3(-10.416,0,-4.013),PI*.5,3)

func wash(side: int):
	locate(Vector3(side*12.222,0,-9.905))
	box(Vector3(0,.776,.346),Vector3(2.415,.079,.687),TILE,GLAZED)
	box(Vector3(0,.889,.033),Vector3(2.416,.207,.052),TILE,GLAZED)
	box(Vector3(0,.737,.689),Vector3(2.414,.093,.017),ALLOY,BRUSH)
	solid(Vector3(0,.419,.34),Vector3(2.412,.838,.69),"counter")
	for x in [-.604,.604]:
		var sink=Vector3(x,.815,.363)
		# The glaze turns back down from the lip to a recessed drain.
		turn(sink,[Vector2(.143,0),Vector2(.182,.022),Vector2(.223,.093),Vector2(.224,.109),Vector2(.22,.116),Vector2(.198,.116),Vector2(.19,.11),Vector2(.171,.064),Vector2(.121,.026),Vector2(0,.019)],CERAMIC,GLAZE,36,Basis.IDENTITY.scaled(Vector3(1.743,1.,1.)))
		rod(sink+Vector3.UP*.019,sink+Vector3.UP*.024,.042,ALLOY,BRUSH,16)
		rod(sink+Vector3.UP*.024,sink+Vector3.UP*.025,.024,OXIDE,GLAZED,16)
		rod(sink+Vector3(0,0,-.234),sink+Vector3(0,.027,-.234),.039,ALLOY,BRUSH)
		sweep(PackedVector3Array([sink+Vector3(0,.024,-.234),sink+Vector3(0,.216,-.234),sink+Vector3(0,.258,-.216),sink+Vector3(0,.278,-.172),sink+Vector3(0,.276,-.069),sink+Vector3(0,.231,-.049)]),.018,ALLOY,BRUSH)
		box(sink+Vector3(.051,.196,-.233),Vector3(.126,.027,.054),ALLOY,BRUSH)
		sweep(PackedVector3Array([sink,sink+Vector3(0,-.413,0),sink+Vector3(0,-.454,-.044),sink+Vector3(0,-.456,-.106),sink+Vector3(0,-.38,-.176),sink+Vector3(0,-.38,-.373)]),.034,ALLOY,BRUSH)
		for dx in [-.486,.486]:
			rod(Vector3(x+dx,.293,.017),Vector3(x+dx,.733,.571),.022,OXIDE,BRUSH)
		box(Vector3(x,1.596,.044),Vector3(1.031,1.113,.083),OXIDE,GLAZED)
		box(Vector3(x,1.596,.091),Vector3(.992,1.068,.023),ALLOY,BRUSH)
		box(Vector3(x,1.596,.105),Vector3(.943,1.026,.009),Color("749399"),GLAZE)
		for j in 5:
			box(Vector3(x-.304+j*.161,1.578,.111),Vector3(.02 if j%2 else .074,.965,.003),Color("91aaa9"),SCREEN,Basis(Vector3.BACK,-.208))
		box(Vector3(x,1.071,.133),Vector3(1.047,.028,.149),ALLOY,BRUSH)
	flask(Vector3(.047,.816,.319),MOSS,1.36,true)
	mug(Vector3(-.927,1.089,.134),MILK)
	box_light(Vector3(0,2.42,.498),1.79)
	task_light(room,Vector3(side*12.222,2.307,-9.37),2.39,.94,false)
	towel(Vector3(-1.242*side,1.58,1.115),TOWELLING,side*PI*.5)

func divider(at: Vector3,yaw: float,w: float):
	locate(at,yaw)
	box(Vector3(0,1.147,0),Vector3(w,2.061,.06),COVE,SHEET)
	box(Vector3(0,2.181,0),Vector3(w,.056,.079),ALLOY,BRUSH)
	for x in [w*.5-.041,.041-w*.5]:
		box(Vector3(x,1.135,0),Vector3(.066,2.121,.086),OXIDE,GLAZED)
		rod(Vector3(x,0,0),Vector3(x,.167,0),.027,ALLOY,BRUSH)
	solid(Vector3(0,1.09,0),Vector3(w,2.18,.08))

func privy(side: int):
	divider(Vector3(side*14.52,0,-8.307),0,2.014)
	divider(Vector3(side*13.557,0,-7.014),-side*PI*.5,.466)
	# A retracted folding door occupies the return, not the 0.95 m opening.
	for i in 5:
		box(Vector3((i-2)*.069,1.153,-.076),Vector3(.103,2.001,.018),TOWELLING,SHEET,Basis(Vector3.UP,.829 if i%2 else -.829))
	rod(Vector3(0,2.18,0),Vector3(-side*1.327,2.18,0),.025,ALLOY,BRUSH)
	words(Vector3(0,1.685,.053),"厕 位",.107)
	locate(Vector3(side*15.505,0,-7.582),-side*PI*.5)
	soft(Vector3(0,.523,.118),Vector3(.465,.577,.238),.069,CERAMIC,GLAZE)
	soft(Vector3(0,.828,.118),Vector3(.478,.052,.252),.072,CERAMIC,GLAZE)
	rod(Vector3(0,.849,.112),Vector3(0,.862,.112),.033,ALLOY,BRUSH)
	pose*=Transform3D(Basis.IDENTITY.scaled(Vector3(.748,1.,1.)),Vector3(0,0,.453))
	turn(Vector3.ZERO,[Vector2(.206,0),Vector2(.202,.035),Vector2(.16,.17),Vector2(.173,.216),Vector2(.246,.321),Vector2(.261,.395),Vector2(.242,.407),Vector2(.193,.4),Vector2(.134,.246),Vector2(0,.228)],CERAMIC,GLAZE)
	turn(Vector3.ZERO,[Vector2(.226,.406),Vector2(.258,.422),Vector2(.256,.444),Vector2(.244,.451),Vector2(.181,.452),Vector2(.173,.438),Vector2(.181,.41)],MILK,GLAZE)
	rod(Vector3(0,.246,0),Vector3(0,.254,0),.13,Color("81b6ac"),GLAZE)
	locate(Vector3(side*15.505,0,-7.582),-side*PI*.5)
	solid(Vector3(0,.376,.359),Vector3(.476,.752,.716),"seat")
	var p=Vector3(-.598*side,.688,.782)
	rod(p-Vector3.BACK*.094,p+Vector3.BACK*.094,.074,MILK,CLOTH,24)
	rod(p-Vector3.BACK*.108,p+Vector3.BACK*.108,.026,OXIDE)
	box(p-Vector3(.033*side,-.086,0),Vector3(.192,.027,.238),ALLOY,BRUSH)
	tube([Vector3(.532*side,.791,.023),Vector3(.532*side,.791,.681),Vector3(.532*side,1.247,.723),Vector3(.696*side,1.247,.723)],.027,ALLOY,BRUSH)

func shower(side: int):
	locate(Vector3(side*13.556,0,-9.102),-side*PI*.5)
	rod(Vector3(-.804,2.31,0),Vector3(.805,2.31,0),.024,ALLOY,BRUSH)
	for x in [-.796,.796]: rod(Vector3(x,2.31,0),Vector3(x,3.2,0),.014,OXIDE)
	for j in 11:
		var p=Vector3(-side*(.744-j*.047),1.226,0)
		var rot=Basis(Vector3.UP,.918 if j%2 else -.918)
		box(p,Vector3(.086,2.057,.014),TOWELLING,CLOTH,rot)
		for y in [-.876,.576,.646]:
			box(p+Vector3.UP*y,Vector3(.087,.032,.021),OXIDE,CLOTH,rot)
		rod(p+Vector3.UP*1.01,p+Vector3.UP*1.097,.008,ALLOY,BRUSH)
	solid(Vector3(-.501*side,1.14,0),Vector3(.572,2.23,.093))
	locate(Vector3(side*15.505,0,-9.102),-side*PI*.5)
	var pipe=Vector3(0,1.04,.113)
	tube([pipe,Vector3(0,2.185,.113),Vector3(0,2.214,.169),Vector3(0,2.216,.472),Vector3(0,2.184,.497)],.018,ALLOY,BRUSH)
	rod(Vector3(0,2.191,.495),Vector3(0,2.149,.495),.124,ALLOY,BRUSH,24)
	rod(Vector3(0,2.149,.495),Vector3(0,2.14,.495),.109,OXIDE,GLAZE,24)
	rod(pipe-Vector3.RIGHT*.182,pipe+Vector3.RIGHT*.182,.041,ALLOY,BRUSH)
	for x in [-.125,.125]:
		rod(pipe+Vector3(x,0,-.125),pipe+Vector3(x,0,.042),.028,ALLOY,BRUSH)
		box(pipe+Vector3(x,0,.048),Vector3(.039,.071,.033),CLAY if x<0 else MOSS)
	box(Vector3(0,.003,.839),Vector3(1.347,.006,.124),OXIDE,GLAZED)
	for i in 24: box(Vector3((i-11.5)*.056,.007,.839),Vector3(.021,.003,.103),ALLOY,BRUSH)
	box(Vector3(.454,1.264,.126),Vector3(.387,.024,.229),ALLOY,BRUSH)
	flask(Vector3(.389,1.278,.136),CLAY,1.1)
	flask(Vector3(.529,1.278,.136),MILK,1.36,true)

func change(side: int):
	locate(Vector3(side*10.987,0,-3.917),side*PI*.5)
	box(Vector3(0,.978,.272),Vector3(2.821,1.956,.531),OXIDE,GLAZED)
	solid(Vector3(0,.978,.272),Vector3(2.821,1.956,.552),"counter")
	for i in 4:
		var p=Vector3((i-1.5)*.69,1.012,.547)
		box(p,Vector3(.668,1.804,.043),MOSS,SHEET)
		if i==2: box(p+Vector3.BACK*.024,Vector3(.647,1.787,.01),SAGE,SHEET)
		for j in 6:
			box(p+Vector3(0,.466+.032*j,.033),Vector3(.343,.016,.034),OXIDE)
		rod(p+Vector3(-.229,.013,.024),p+Vector3(-.229,.013,.061),.028,GOLD,METAL)
		box(p+Vector3(-.229,-.056,.065),Vector3(.038,.142,.02),ALLOY,BRUSH)
		box(p+Vector3(0,.273,.041),Vector3(.308,.16,.029),MILK,GLAZED)
		words(p+Vector3(0,.275,.058),"%02d"%(([3,4,7,8] if side>0 else [1,2,5,6])[i]),.124,INK)
	# Slatted changing bench with a lower shoe rack.
	for z in [2.085,2.216,2.347]:
		for y in [.145,.427]:
			soft(Vector3(0,y,z),Vector3(2.165,.047,.119),.026,MILK if y<.2 else KRAFT,WOOD)
	for x in [-.931,.931]:
		for z in [2.085,2.347]: rod(Vector3(x,.005,z),Vector3(x,.42,z),.028,ALLOY,BRUSH)
	solid(Vector3(0,.223,2.216),Vector3(2.168,.446,.398),"seat")
	for j in 3:
		soft(Vector3(.729,.482+j*.057,2.22),Vector3(.448,.065,.29),.038,SAGE if j==2 else MILK,CLOTH,Basis(Vector3.UP,j*.036),.027)
	box_light(Vector3(0,2.813,1.246),1.788)
	task_light(room,Vector3(side*12.234,2.734,-3.92),3.67,1.05)

func laundry(side: int):
	locate(Vector3(15.497*side,0,-4.433),-side*PI*.5)
	solid(Vector3(0,.481,.402),Vector3(3.572,.962,.807),"counter")
	counter(Vector3(0,0,.326),3.537,.942,.632,SAGE)
	for x in [-.85,0.]:
		box(Vector3(x,.456,.39),Vector3(.814,.912,.755),TILE,GLAZED)
		box(Vector3(x,.771,.773),Vector3(.73,.126,.014),OXIDE,GLAZED)
		rod(Vector3(x,.387,.768),Vector3(x,.387,.811),.27,ALLOY,BRUSH,28)
		rod(Vector3(x,.387,.811),Vector3(x,.387,.822),.226,RUBBER,GLAZE,28)
		rod(Vector3(x,.387,.822),Vector3(x,.387,.829),.178,COVE,GLAZE,28)
		rod(Vector3(x+.263,.769,.776),Vector3(x+.263,.769,.812),.052,MILK,GLAZED)
		box(Vector3(x-.216,.769,.784),Vector3(.191,.058,.018),SAGE,STRIP)
	box(Vector3(.264,.935,.405),Vector3(2.98,.05,.813),CERAMIC,GLAZED)
	crate(Vector3(1.097,.96,.435),COVE)
	for j in 3: flask(Vector3(-.683+.185*j,.96,.223),TILE if j%2 else OXIDE,1.412,j==1)
	towel(Vector3(.282,1.689,0),MILK)
	towel(Vector3(1.018,1.689,0),MOSS)
	plaque(Vector3(-.765,1.711,.032),1.152,"衣","洗  涤",COVE,.221)
	box_light(Vector3(0,2.74,.847),1.719)
	task_light(room,Vector3(side*14.643,2.669,-4.432),3.25,.94,false)

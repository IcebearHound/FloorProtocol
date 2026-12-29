extends "res://scripts/campaign/safe07_joinery.gd"
## Fixed equipment shared by linked departments. +Z is the operator side.
## All tall or freestanding pieces have a real floor footprint.

func stretcher(at: Vector3,angle: float):
	locate(at,angle)
	solid(Vector3(0,.47,0),Vector3(2.14,.936,.79),"counter")
	# Trundle, locking castors, a hydraulic scissor lift and fold-down rails.
	for side in [-1,1]:
		for end in [-1,1]:
			var axle=Vector3(.765*side,.081,.254*end)
			rod(axle-Vector3.BACK*.024,axle+Vector3.BACK*.024,.081,RUBBER)
			rod(axle-Vector3.BACK*.031,axle+Vector3.BACK*.031,.046,STEEL,BRUSH)
			rod(axle,axle+Vector3(.052,.134,0),.022,STEEL,BRUSH)
		var rail=Vector3(0,0,.309*side)
		box(rail+Vector3.UP*.201,Vector3(1.747,.078,.094),OXIDE,SHEET)
		for end in [-1,1]:
			rod(rail*.823+Vector3(.621*end,.215,0),rail*.823+Vector3(-.621*end,.72,0),.037,ALLOY,BRUSH)
		for y in [.752,.927]:
			rod(rail*1.183+Vector3(-.769,y,0),rail*1.183+Vector3(.769,y,0),.018,ALLOY,BRUSH)
		for i in 7:
			var pin=rail*1.18+Vector3((i-3)*.246,.737,0)
			rod(pin,pin+Vector3.UP*.19,.013,ALLOY,BRUSH)
		var grip=Vector3(side*1.049,0,0)
		for end in [-1,1]:
			rod(grip+Vector3(-side*.123,.721,.219*end),grip+Vector3(0,.906,.219*end),.021,MOSS,GLAZED)
		rod(grip+Vector3(0,.906,-.219),grip+Vector3(0,.906,.219),.022,MOSS,GLAZED)
	soft(Vector3(0,.693,0),Vector3(2.023,.073,.738),.099,ALLOY,BRUSH)
	soft(Vector3(0,.772,0),Vector3(1.98,.103,.692),.058,Color("749597"),CLOTH)
	pillowcase(Vector3(-.722,.882,0),Vector3(.397,.108,.568),MILK,.033)
	throw_over(Vector3(.469,.83,0),.689,.619,IVORY,PI*.5)

func oxygen(at: Vector3,angle: float):
	locate(at,angle)
	solid(Vector3(0,.847,0),Vector3(1.57,1.694,.542),"counter")
	box(Vector3(0,.087,0),Vector3(1.57,.174,.553),OXIDE,BRUSH)
	box(Vector3(0,.995,-.193),Vector3(1.539,1.911,.091),MOSS,SHEET)
	for j in 4:
		var center=Vector3((j-1.5)*.362,.173,.046)
		turn(center,[Vector2(.15,0),Vector2(.15,1.151),Vector2(.142,1.213),Vector2(.097,1.258),Vector2(.041,1.27)],ENAMEL if j<3 else CLAY,GLAZED,16)
		for h in [.672,.716,1.155]:
			rod(center+Vector3.UP*h,center+Vector3.UP*(h+.023),.151,MILK)
		rod(center+Vector3.UP*1.238,center+Vector3.UP*1.405,.034,GOLD,BRUSH)
		dial(center+Vector3.UP*1.36,.074,.38*j)
		rod(center+Vector3.UP*1.402,center+Vector3.UP*1.444,.073,OXIDE,BRUSH)
	for y in [.405,1.141]:
		rod(Vector3(-.789,y,.218),Vector3(.789,y,.218),.017,ALLOY,BRUSH)
	for x in [-.77,.77]:
		rod(Vector3(x,.114,.219),Vector3(x,1.211,.219),.027,ALLOY,BRUSH)
	plaque(Vector3(0,1.815,-.114),1.466,"O₂","医 用 供 氧",OXIDE,.228)

func wash(at: Vector3,angle: float):
	locate(at,angle)
	solid(Vector3(0,.438,0),Vector3(1.71,.876,.69),"counter")
	counter(Vector3.ZERO,1.71,.809,.696,SAGE)
	box(Vector3(0,1.023,-.248),Vector3(1.71,.661,.11),MILK,GLAZED)
	soft(Vector3(-.141,.823,.04),Vector3(.936,.093,.534),.092,ALLOY,BRUSH)
	soft(Vector3(-.141,.866,.04),Vector3(.826,.012,.448),.088,OXIDE,BRUSH)
	rod(Vector3(-.141,.871,-.042),Vector3(-.141,.879,-.042),.047,STEEL,BRUSH)
	tube([Vector3(-.141,.894,-.204),Vector3(-.141,1.17,-.204),Vector3(-.141,1.23,-.103),Vector3(-.141,1.23,.027),Vector3(-.141,1.157,.027)],.023,STEEL,BRUSH)
	for x in [-.311,.038]:
		rod(Vector3(x,1.,-.217),Vector3(x,1.,-.123),.046,STEEL,BRUSH)
		box(Vector3(x+.028,1.,-.116),Vector3(.144,.024,.036),CLAY if x<0 else NAVY)
	flask(Vector3(.595,.813,.056),ENAMEL,1.227,true)
	box(Vector3(.42,1.602,-.258),Vector3(.887,.553,.144),MOSS,SHEET)
	box(Vector3(.42,1.549,-.179),Vector3(.749,.031,.023),RUBBER)
	box(Vector3(.42,1.491,-.156),Vector3(.491,.129,.019),MILK,CLOTH)
	towel(Vector3(-.442,1.861,-.298),SAGE)

func lockers(at: Vector3,angle: float,n: int):
	locate(at,angle)
	var width=.462*n
	solid(Vector3(0,1.092,0),Vector3(width,2.184,.562),"counter")
	box(Vector3(0,1.092,0),Vector3(width,2.184,.549),OXIDE,BRUSH)
	box(Vector3(0,.07,.193),Vector3(width,.14,.178),RUBBER)
	for i in n:
		var x=.462*(i-(n-1)*.5)
		box(Vector3(x,1.125,.277),Vector3(.446,2.008,.04),MOSS if i%3 else SAGE,SHEET)
		for y in [.275,1.867]:
			for j in 4:
				box(Vector3(x,y+j*.043,.302),Vector3(.291,.019,.027),OXIDE)
		box(Vector3(x-.135,1.12,.312),Vector3(.063,.167,.048),ALLOY,BRUSH)
		rod(Vector3(x-.135,1.11,.331),Vector3(x-.135,1.11,.357),.021,OXIDE,BRUSH)
		box(Vector3(x,1.721,.305),Vector3(.187,.088,.023),MILK)
		words(Vector3(x,1.721,.319),"07–%02d"%(i+1),.058,INK)
		for h in [.49,1.141,1.708]:
			box(Vector3(x+.212,h,.311),Vector3(.033,.092,.039),ALLOY,BRUSH)

func files_chest(at: Vector3,angle: float,n: int):
	locate(at,angle)
	var width=.58*n
	solid(Vector3(0,.754,0),Vector3(width,1.508,.602),"counter")
	box(Vector3(0,.717,0),Vector3(width,1.44,.612),OXIDE,BRUSH)
	box(Vector3(0,1.47,0),Vector3(width+.079,.061,.663),Color("8b6147"),WOOD)
	for i in n:
		for j in 4:
			var center=Vector3(.58*(i-(n-1)*.5),.247+.336*j,.307)
			box(center,Vector3(.564,.32,.039),MOSS if i%2==0 else SAGE,SHEET)
			box(center+Vector3(0,.069,.024),Vector3(.187,.093,.024),GOLD,BRUSH)
			box(center+Vector3(0,.069,.036),Vector3(.148,.068,.005),IVORY)
			box(center+Vector3(0,.064,.039),Vector3(.086,.014,.003),OXIDE)
			for x in [-.09,.09]:
				box(center+Vector3(x,-.048,.056),Vector3(.023,.045,.084),ALLOY,BRUSH)
			box(center+Vector3(0,-.048,.091),Vector3(.209,.029,.031),ALLOY,BRUSH)
	for j in 4: book(Vector3(-width*.29,1.506+.042*j,.096),[NAVY,KRAFT,CLAY,IVORY][j],.05*j,1.23)
	tray(Vector3(width*.236,1.506,.02),.491,.379,MOSS)

func records_cart(at: Vector3,angle: float):
	locate(at,angle)
	solid(Vector3(0,.543,0),Vector3(1.413,1.086,.607),"counter")
	for end in [-1,1]:
		for side in [-1,1]:
			var wheel=Vector3(.665*side,.077,.239*end)
			rod(wheel-Vector3.BACK*.022,wheel+Vector3.BACK*.022,.077,RUBBER)
			rod(wheel-Vector3.BACK*.027,wheel+Vector3.BACK*.027,.034,STEEL,BRUSH)
			rod(wheel,wheel+Vector3.UP*1.01,.017,ALLOY,BRUSH)
		rod(Vector3(.665*end,1.087,-.244),Vector3(.665*end,1.087,.244),.024,OXIDE,GLAZED)
	for y in [.211,.611,1.01]:
		box(Vector3(0,y,0),Vector3(1.414,.061,.565),SAGE,SHEET)
		for signum in [-1,1]:
			box(Vector3(0,y+.041,signum*.277),Vector3(1.409,.056,.017),ALLOY,BRUSH)
		if y<1.:
			for signum in [-1,1]: crate(Vector3(signum*.293,y+.034,0),NAVY if y>.5 else KRAFT)
	clipboard(Vector3(-.34,1.046,.003),-.158)
	for j in 3: book(Vector3(.197,1.048+j*.046,-.059),[MILK,CLAY,KRAFT][j],.067*j,1.18)

func instruments(at: Vector3,angle: float):
	# A console pushed up against fixed glazing or a wall, with an
	# accessible run of cable, task light and glazed chart cupboard.
	locate(at,angle)
	counter(Vector3.ZERO,2.781,.868,.779,NAVY)
	solid(Vector3(0,.434,0),Vector3(2.781,.868,.779),"counter")
	soft(Vector3(-.525,1.284,-.026),Vector3(1.31,.821,.55),.064,OXIDE,GLAZED)
	solid(Vector3(-.525,1.284,-.026),Vector3(1.31,.821,.55),"")
	box(Vector3(-.596,1.329,.249),Vector3(1.016,.588,.027),INK)
	for j in 13:
		box(Vector3(-.596,1.068+j*.041,.265),Vector3(.982,.005,.004),ENAMEL)
	for i in 11:
		box(Vector3(-1.055+i*.092,1.329,.265),Vector3(.005,.551,.004),ENAMEL)
	for n in 3:
		var x=-.988+n*.295
		tube([Vector3(x,1.273,.269),Vector3(x+.061,1.279,.269),Vector3(x+.085,1.313,.269),Vector3(x+.122,1.195,.269),Vector3(x+.154,1.541,.269),Vector3(x+.182,1.277,.269),Vector3(x+.295,1.273,.269)],.005,MILK,STRIP)
	for j in 4: rod(Vector3(.025,1.14+j*.121,.247),Vector3(.025,1.14+j*.121,.288),.038,KRAFT if j==3 else ALLOY,BRUSH)
	tube([Vector3(.031,.981,.219),Vector3(.205,.907,.235),Vector3(.218,.897,-.352),Vector3(.218,1.091,-.352)],.014,RUBBER)
	clipboard(Vector3(.554,.873,.095),.171)
	box(Vector3(.674,1.024,-.244),Vector3(.924,.314,.132),MOSS,SHEET)
	files(Vector3(.346,.872,-.101),8,3)
	box_light(Vector3(0,2.661,0),2.31)
	task_light(room,at+Vector3.UP*2.547,3.1,1.13,false)

func notice(at: Vector3,yaw: float,w: float,text: String,back: String,top=3.2):
	locate(at,yaw)
	for x in [-.37,.37]: rod(Vector3(x*w,2.673,0),Vector3(x*w,top-.005,0),.015,ALLOY,BRUSH)
	box(Vector3(0,2.658,0),Vector3(w,.351,.111),OXIDE,GLAZED)
	box(Vector3(0,2.505,0),Vector3(w,.026,.128),GOLD,BRUSH)
	words(Vector3(0,2.675,.062),text,.151,MILK)
	words(Vector3(0,2.675,-.062),back,.151,MILK,PI)

# The little three-dimensional status bars and pilot remain the live
# outputs of FacilityTasks. Build the terminal around them in its local
# frame, never move the editable interaction or duplicate its controls.
static func instrument(root: Node3D,key: String):
	if root.has_node("Housing"): return
	var rack=new()
	rack.begin(root,"Housing",{})
	rack.console(root,key)
	rack.finish()

func console(root: Node3D,key: String):
	locate(Vector3.ZERO)
	var office=key=="facility_office"
	var cold=key=="facility_cold"
	var tint=SAGE if cold else KRAFT if key=="facility_dense" else MOSS
	var depth=.65 if office else .219
	var body=Vector3(0,.04,-depth*.5+.048)
	soft(body,Vector3(.717,.675,depth),.036,tint,GLAZED)
	box(Vector3(0,.001,.054),Vector3(.629,.485,.011),OXIDE,BRUSH)
	box(Vector3(0,-.129,.068),Vector3(.447,.071,.009),RUBBER)
	for side in [-1,1]:
		for y in [-.176,.175]:
			var bolt=Vector3(.291*side,y,.059)
			rod(bolt,bolt+Vector3.BACK*.019,.012,GOLD,BRUSH)
		for line in 8:
			box(Vector3(.359*side,-.12+line*.044,body.z),Vector3(.004,.016,depth*.67),OXIDE,BRUSH)
	box(Vector3(0,.306,.04),Vector3(.651,.137,.044),OXIDE,GLAZED)
	var label=root.get_node("Label")
	label.billboard=BaseMaterial3D.BILLBOARD_DISABLED
	label.position=Vector3(0,.308,.066); label.pixel_size=.00295
	label.outline_size=0; label.double_sided=false; label.modulate=MILK
	if cold:
		# Insulated door and probe bracket on the inherited refrigerator.
		soft(Vector3(0,-.403,-.224),Vector3(.823,1.851,.171),.041,MILK,GLAZED)
		box(Vector3(0,-.122,-.113),Vector3(.745,1.153,.066),OXIDE,BRUSH)
		for i in 7:
			box(Vector3(0,-.831-.062*i,-.132),Vector3(.615,.024,.014),SAGE,SHEET)
		for x in [-.286,.286]:
			rod(Vector3(x,-.467,-.114),Vector3(x,-.467,.018),.027,ALLOY,BRUSH)
		rod(Vector3(-.307,-.467,.018),Vector3(.307,-.467,.018),.03,ALLOY,BRUSH)
		dial(Vector3(-.121,.048,.057),.124,-.96)
		words(Vector3(.127,.047,.064),"°C",.113,MILK)
		tube([Vector3(.242,-.232,.048),Vector3(.261,-.411,.072),Vector3(.309,-.534,.07),Vector3(.403,-.452,-.167)],.012,RUBBER,PAINT)
		return
	var base=-.52 if office else -.507 if key=="facility_dense" else -.414
	if office:
		# A swivel base, perforated back and full mechanical keyboard.
		root.get_node("ProgressBack").position.z=-depth+.041
		box(Vector3(0,base+.031,-.295),Vector3(.611,.068,.592),SAGE,SHEET)
		rod(Vector3(0,base+.042,-.3),Vector3(0,-.267,-.3),.191,OXIDE,BRUSH)
		soft(Vector3(0,base+.027,.162),Vector3(.621,.057,.213),.016,SAGE,GLAZED)
		for row in 4:
			for col in 13: box(Vector3((col-6)*.043,base+.061,.085+.049*row),Vector3(.037,.02,.036),INK if row else OXIDE)
	else:
		box(Vector3(0,base*.5,-.079),Vector3(.584,-base,.174),OXIDE,SHEET)
		box(Vector3(0,base+.031,-.021),Vector3(.702,.062,.299),SAGE,GLAZED)
		for i in 9: box(Vector3((i-4)*.058,base+.091,.029),Vector3(.039,.051,.052),CLAY if i==8 else MILK)
	box(Vector3(0,.035,.064),Vector3(.454,.225,.009),RUBBER)
	for row in 5:
		var count=6 if row==0 else 4+row
		for col in count:
			var pos=Vector3(-.173+.042*col,.103-.035*row,.069)
			box(pos,Vector3(.019+.005*((row+col)%3),.014,.003),SAFFRON if row==0 else SAGE,STRIP)

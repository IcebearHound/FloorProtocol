extends "res://scripts/campaign/casting_surface.gd"
## SAFE-07. The ward, the meal hatch and the attendance clock all use
## the same wrap of blue enamel, rubber seals and turned brass collars.
const SALT=Color("acbdbd")
const OLD=Color("b6aaa2")
const STAIN=Color("7a8586")
const HAIR=Color("83bba7")
const BLACK=Color("484f56")
const COCOA=Color("a28a78")

func faceplate(u: float):
	# Ink and signal elements are separate. Their hit areas and readback
	# do not change when the plate turns.
	casting(Vector3(.0,0,-.014),Vector3(.171,.377,.021),.058,RUBBER)
	casting(Vector3(.0,0,-.004),Vector3(.161,.365,.034),.054,ZINC)
	casting(Vector3(.0,0,.012),Vector3(.148,.349,.03),.049,IRON,IVORY)
	for y in [-.145,.145]: stud(Vector3(0,y,.028),.56)
	casting(Vector3(0,.108,.029),Vector3(.098,.035,.014),.011,RUBBER)
	var hub=Vector3(0,-.01,.034)
	turn(hub,[Vector2(.058,-.009),Vector2(.06,0),Vector2(.058,.009),Vector2(.044,.01),Vector2(.043,.02),Vector2(0,.02)],LIGHT,COPPER,28,FACE)
	rod(hub+Vector3.BACK*.019,hub+Vector3.BACK*.03,.032,IVORY,RUBBER,24)
	for i in 9:
		var a=u*(.49+i*.17)
		box(hub+Vector3(sin(a)*.052,cos(a)*.052,.009),Vector3(.002,.007 if i%4 else .012,.002),Color.WHITE,RUBBER,Basis(Vector3.FORWARD,a))
	var lock=Vector3(0,-.105,.032)
	turn(lock,[Vector2(.034,-.008),Vector2(.032,.008),Vector2(.028,.01),Vector2(0,.01)],LIGHT,ZINC,24,FACE)
	rod(lock+Vector3.BACK*.01,lock+Vector3.BACK*.011,.016,STAIN,COPPER,24)
	box(lock+Vector3.BACK*.012,Vector3(.005,.023,.003),INK,RUBBER)

func spindle(side: float):
	turn(Vector3.ZERO,[Vector2(.03,-.009),Vector2(.032,.009),Vector2(.027,.023),Vector2(.023,.048),Vector2(.022,.072),Vector2(0,.079)],Color.WHITE,ZINC,26,FACE)
	var across=Basis(Vector3.FORWARD,PI*.5*side)
	var hub=Vector3(0,0,.058)
	turn(hub,[Vector2(.0,-.025),Vector2(.021,-.022),Vector2(.027,-.013),Vector2(.027,.025),Vector2(.021,.063),Vector2(.024,.19),Vector2(.022,.205),Vector2(0,.208)],IVORY,COPPER,24,across)
	turn(hub,[Vector2(.023,.057),Vector2(.025,.07),Vector2(.024,.19),Vector2(.023,.194)],IVORY,ZINC,24,across)
	for x in [.055,.065,.178,.19]:
		turn(hub,[Vector2(.021,x-.003),Vector2(.026,x),Vector2(.025,x+.003)],STAIN,RUBBER,20,across)
	tube([hub+across.y*.194,hub+across.y*.215-Vector3.BACK*.006,hub+across.y*.223-Vector3.BACK*.026,hub+across.y*.222-Vector3.BACK*.045],.021,IVORY,COPPER)

func stile(n: float):
	# The head and skirt of the pressed plate stop clear of both the
	# original hinge seam and the numbered meal slip / pilot lights.
	for sign_y in [-1.,1.]:
		var y=-.899 if sign_y<0. else .9
		var pad=SALT if sign_y<0. else Color("ad977a")
		casting(Vector3(0,y,.004),Vector3(1.218,.49,.013),.024,ZINC,pad)
		casting(Vector3(0,y,.011),Vector3(1.174,.442,.009),.021,IRON,SALT)
		for x in [-.554,0.,.554]:
			for t in [-1.,1.]: stud(Vector3(x,y+.193*t,.016),.72)
		if sign_y<0.:
			for i in 7:
				var yy=y+.042*(i-3)
				casting(Vector3(0,yy,.015),Vector3(.76,.028,.009),.011,RUBBER)
				var louvre=Basis(Vector3.RIGHT,1.03)
				soft(Vector3(0,yy+.01,.028),Vector3(.799,.009,.032),.006,OLD,ZINC,louvre)
		else:
			for t in [-1.,1.]:
				for j in 3:
					var x=t*(.489+.026*j)
					rod(Vector3(x,y-.106,.014),Vector3(x,y+.106,.014),.008,LIGHT,ZINC)
			# A reinforced crossbar runs across the top window blank.
			casting(Vector3(0,y,.022),Vector3(.935,.064,.016),.013,ZINC)
			casting(Vector3(0,y,.033),Vector3(.83,.016,.003),.004,COPPER)
	for x in [-.621,.621]:
		casting(Vector3(x,0,.002),Vector3(.038,2.293,.018),.008,ZINC,OLD)
		for y in [-1.15,-.658,0.,.658,1.15]: stud(Vector3(x,y,.011),.72)
	for y in [-.84,.68]:
		var x=-n*.638
		var a=Vector3(x,y,.024)
		for q in [-1,0,1]:
			rod(a+Vector3.UP*(q*.069-.033),a+Vector3.UP*(q*.069+.033),.021,LIGHT,ZINC,16)
			box(a+Vector3(n*.009,q*.069,-.017),Vector3(.049,.055,.017),STAIN,ZINC)
	# Narrow enamel gasket beneath the original copy.
	casting(Vector3(0,.425,-.006),Vector3(1.099,.436,.022),.024,ZINC,OLD)
	for x in [-.502,.502]:
		for y in [.257,.59]: stud(Vector3(x,y,.012),.64)

func reader():
	# Quarter-hour attendance clock. The punch only denotes a stored
	# time, never the simulation clock or the time of reading.
	casting(Vector3(0,0,-.014),Vector3(.781,.693,.123),.057,RUBBER)
	casting(Vector3(0,0,.012),Vector3(.764,.664,.115),.046,ZINC)
	casting(Vector3(0,0,.038),Vector3(.74,.639,.121),.043,JADE,LIGHT)
	casting(Vector3(0,0,.081),Vector3(.712,.605,.048),.037,IRON)
	for x in [-.325,.325]:
		for y in [-.27,.27]: stud(Vector3(x,y,.105),.88)
	# Porcelain masthead and a protective rubber hood.
	casting(Vector3(0,.221,.109),Vector3(.565,.083,.023),.013,COPPER)
	casting(Vector3(0,.221,.119),Vector3(.548,.069,.011),.008,IRON)
	for x in [-.256,.256]: stud(Vector3(x,.222,.125),.66)
	casting(Vector3(-.098,.006,.117),Vector3(.477,.284,.043),.022,ZINC)
	casting(Vector3(-.098,.006,.129),Vector3(.456,.268,.031),.024,RUBBER)
	soft(Vector3(-.1,.148,.146),Vector3(.502,.014,.089),.006,STAIN,JADE,Basis(Vector3.RIGHT,.05))
	for i in 6:
		var y=.133-.051*i
		for x in [-.314,.117]:
			rod(Vector3(x,y,.139),Vector3(x,y,.147),.004,IVORY,ZINC,10)
	# Concentric bezel and engraved minute marks.
	var center=Vector3(.241,.047,.121)
	turn(center,[Vector2(.094,-.019),Vector2(.099,-.005),Vector2(.095,.014),Vector2(.087,.031),Vector2(.078,.032),Vector2(.071,.028),Vector2(.069,.018),Vector2(0,.018)],LIGHT,COPPER,40,FACE)
	rod(center+Vector3.BACK*.018,center+Vector3.BACK*.019,.071,Color("ffe1a4"),PAINT,40)
	for i in 60:
		var a=i*TAU/60.
		var basis=Basis(Vector3.FORWARD,a)
		var bold=i%5==0
		box(center+basis.y*(.06 if bold else .065)+Vector3.BACK*.0199,Vector3(.0038 if bold else .002,.014 if bold else .006,.001),INK,PAINT,basis)
	# Mechanical authorisation key below the clock.
	casting(Vector3(.246,-.087,.119),Vector3(.148,.062,.026),.023,ZINC)
	casting(Vector3(.246,-.087,.132),Vector3(.125,.03,.01),.009,RUBBER)
	for x in [-.242,-.105,.033]:
		casting(Vector3(x,-.24,.116),Vector3(.118,.053,.024),.012,IRON,OLD)
		for j in 5:
			casting(Vector3(x-.044+.022*j,-.24,.126),Vector3(.009,.038,.01),.004,RUBBER)
	casting(Vector3(-.066,-.176,.122),Vector3(.493,.056,.039),.015,ZINC)
	casting(Vector3(-.066,-.175,.142),Vector3(.457,.028,.014),.01,RUBBER)
	rod(Vector3(-.284,-.178,.148),Vector3(.151,-.178,.148),.009,OLD,RUBBER)
	var plunger=Vector3(.261,-.209,.128)
	turn(plunger,[Vector2(.062,-.024),Vector2(.064,.011),Vector2(.057,.024),Vector2(0,.026)],LIGHT,COPPER,22,FACE)
	turn(plunger,[Vector2(.047,.022),Vector2(.046,.052),Vector2(.037,.057),Vector2(0,.057)],Color("dd6438"),PAINT,24,FACE)

func stamp():
	var hub=Vector3(.241,.047,.142)
	for value in [8.+1./3.,4.]:
		var a=value*PI/6.
		var r=.053 if value==4. else .035
		var hand=Basis(Vector3.FORWARD,a)
		box(hub+hand.y*(.43*r),Vector3(.004 if value==4. else .007,r,.002),INK,PAINT,hand)
	rod(hub,hub+Vector3.BACK*.006,.009,Color("ae3221"),PAINT,20)

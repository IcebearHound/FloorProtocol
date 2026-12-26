extends "res://scripts/campaign/casting_surface.gd"
## All dimensions in metres. Gate ironwork moves as one batch with the
## original 06 plate; only its six answering slits are independently lit.
const GREY=Color("a4afa8")
const AGED=Color("ddd9c7")
const MOSS=Color("b2c8aa")

func pressure_door(width: float):
	# The back of the seal sits across the return of the original pressed
	# steel panel. Keep the collars clear of its meeting edge and hinge.
	casting(Vector3(0,0,-.009),Vector3(.555,.282,.024),.025,RUBBER)
	casting(Vector3(0,0,.002),Vector3(.54,.267,.021),.02,ZINC)
	casting(Vector3(0,0,.013),Vector3(.517,.247,.015),.016,JADE)
	casting(Vector3(-.127,0,.021),Vector3(.182,.19,.009),.011,ZINC)
	casting(Vector3(-.127,0,.026),Vector3(.169,.178,.007),.008,GLAZE,IVORY)
	for x in [-.234,.234]:
		for y in [-.103,.103]: stud(Vector3(x,y,.021),.73)
	rod(Vector3(.006,-.011,.021),Vector3(.188,-.011,.021),.003,LIGHT,ZINC)
	casting(Vector3(0,-.303,-.009),Vector3(.351,.242,.026),.027,RUBBER)
	casting(Vector3(0,-.303,.001),Vector3(.341,.229,.022),.019,ZINC)
	casting(Vector3(0,-.303,.011),Vector3(.294,.199,.009),.009,RUBBER)
	for x in [-.155,.155]:
		for y in [-.388,-.218]: stud(Vector3(x,y,.013),.62)
	for i in 6:
		var y=-.231-.029*i
		soft(Vector3(0,y,.025),Vector3(.268,.014,.024),.006,GREY,IRON,Basis(Vector3.RIGHT,.27))
		rod(Vector3(-.13,y-.003,.036),Vector3(.13,y-.003,.036),.0025,AGED,ZINC)
	# A push bar, exactly as deep as the old block grip (63 mm), on
	# machined stand-offs. A scuffed band meets the corridor handrail.
	casting(Vector3(0,-.644,-.008),Vector3(width-.048,.236,.018),.017,JADE,MOSS)
	for y in [-.537,-.751]:
		rod(Vector3(-width*.5+.04,y,.001),Vector3(width*.5-.04,y,.001),.004,AGED,ZINC)
	for x in [-.209,.209]:
		var seat=Vector3(x,-.605,.001)
		turn(seat,[Vector2(.048,-.003),Vector2(.049,.003),Vector2(.043,.008),Vector2(.031,.009),Vector2(.023,.013),Vector2(.018,.042),Vector2(0,.043)],LIGHT,ZINC,24,FACE)
		for sign_y in [-1,1]: stud(seat+Vector3(0,.034*sign_y,.008),.45)
	var axis=Vector3(0,-.605,.041)
	rod(axis-Vector3.RIGHT*.237,axis+Vector3.RIGHT*.237,.019,LIGHT,ZINC,20)
	turn(axis,[Vector2(.019,-.16),Vector2(.022,-.152),Vector2(.022,.152),Vector2(.019,.16)],MOSS,JADE,20,AXLE)
	for sign_x in [-1,1]:
		var end=axis+Vector3.RIGHT*.159*sign_x
		rod(end-Vector3.RIGHT*.004,end+Vector3.RIGHT*.004,.022,IVORY,RUBBER,20)
		end=axis+Vector3.RIGHT*.234*sign_x
		rod(end-Vector3.RIGHT*.005,end+Vector3.RIGHT*.005,.021,IVORY,ZINC,20)
	# Wheel and foot scuffs belong below the handle, not at eye level.
	casting(Vector3(0,-1.455,-.012),Vector3(width-.08,.303,.02),.012,ZINC,GREY)
	for x in [-width*.5+.069,0.,width*.5-.069]:
		for y in [-1.57,-1.34]: stud(Vector3(x,y,-.002),.74)

func desk_holder():
	casting(Vector3.ZERO,Vector3(.454,.268,.018),.021,ZINC)
	casting(Vector3(0,.004,.0095),Vector3(.441,.245,.005),.014,JADE)
	casting(Vector3(0,.008,.013),Vector3(.417,.22,.003),.007,GLAZE,IVORY)
	for x in [-.196,.196]:
		for y in [-.085,.101]: stud(Vector3(x,y,.015),.43)
	rod(Vector3(-.192,.039,.015),Vector3(.192,.039,.015),.002,GREY,IRON)

func side_passage():
	casting(Vector3(0,0,.002),Vector3(1.14,.241,.023),.023,ZINC)
	casting(Vector3(0,0,.013),Vector3(1.114,.22,.014),.018,JADE,MOSS)
	for x in [-.518,.518]:
		for y in [-.071,.071]: stud(Vector3(x,y,.021),.8)
	soft(Vector3(0,.121,.025),Vector3(1.163,.018,.073),.008,GREY,ZINC)

func timepiece():
	turn(Vector3.ZERO,[Vector2(.221,-.004),Vector2(.237,.003),Vector2(.239,.041),Vector2(.23,.061),Vector2(.21,.069),Vector2(.206,.061),Vector2(0,.06)],MOSS,JADE,48,FACE)
	rod(Vector3.BACK*.06,Vector3.BACK*.062,.206,IVORY,GLAZE,48)
	turn(Vector3.ZERO,[Vector2(.216,.068),Vector2(.211,.071),Vector2(.205,.071),Vector2(.203,.062)],LIGHT,ZINC,48,FACE)
	for i in 60:
		var axis=Basis(Vector3.FORWARD,TAU*i/60.)
		var hour=i%5==0
		box(axis.y*(.179 if hour else .187)+Vector3.BACK*.063,Vector3(.008 if hour else .003,.031 if hour else .012,.002),INK,PAINT,axis)
	rod(Vector3.BACK*.062,Vector3.BACK*.082,.013,Color("963b2c"),PAINT,16)

func strip_light():
	soft(Vector3(0,-.011,0),Vector3(1.114,.024,.209),.021,AGED,IRON)
	soft(Vector3(0,-.021,0),Vector3(1.088,.024,.185),.018,LIGHT,ZINC)
	for x in [-.499,.499]: soft(Vector3(x,-.042,0),Vector3(.049,.034,.169),.009,GREY,JADE)
	for x in [-.431,0.,.431]:
		rod(Vector3(x,-.064,-.082),Vector3(x,-.064,.082),.004,GREY,ZINC)

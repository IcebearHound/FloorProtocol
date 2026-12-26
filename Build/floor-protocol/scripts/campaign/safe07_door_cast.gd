extends "res://scripts/campaign/watch_clock.gd"
## Matched, through-bolted faces. Local +Z points out of each face of the
## existing leaf. Keep every fixed casting behind the spindle's reach.
const BADGE=Vector3(-.344,0,.023)
const PEACOCK=Color("538e83")

static func socket(index: int) -> Vector3:
	return Vector3(.008+.126*index,-.029,.023)

static func pilot(line: int,index: int) -> Vector3:
	return Vector3(-.035+.074*index,.068-.048*line,.031)

func register_plate():
	# Steel return, rolled brass keyline and a compressible rubber seal.
	casting(Vector3(0,0,.002),Vector3(1.072,.406,.015),.033,RUBBER)
	casting(Vector3(0,0,.01),Vector3(1.06,.395,.012),.032,COPPER)
	casting(Vector3(0,0,.016),Vector3(1.042,.377,.012),.025,JADE)
	for x in [-.492,.492]:
		for y in [-.154,.154]: stud(Vector3(x,y,.022),.86)
	# The round 07 is a building seal, separate from the four bed cards.
	turn(BADGE,[Vector2(.135,-.005),Vector2(.142,.001),Vector2(.138,.008),Vector2(.131,.016),Vector2(.12,.016),Vector2(.114,.01),Vector2(0,.01)],LIGHT,COPPER,48,FACE)
	rod(BADGE+Vector3.BACK*.01,BADGE+Vector3.BACK*.012,.116,PEACOCK,IRON,48)
	for side in [-1,1]:
		for y in [-.022,0.,.022]:
			var at=BADGE+Vector3(.146*side,y,.001)
			rod(at,at+Vector3(.015*side,0,0),.0035,IVORY,COPPER)
	for i in 4:
		var at=socket(i)
		casting(at,Vector3(.116,.1,.011),.015,ZINC)
		casting(at+Vector3.BACK*.005,Vector3(.104,.084,.009),.009,RUBBER)
		for side in [-1,1]:
			box(at+Vector3(side*.041,.041,.008),Vector3(.012,.014,.008),LIGHT,COPPER)
	rod(Vector3(-.163,-.095,.022),Vector3(.427,-.095,.022),.003,IVORY,COPPER)

func hatch(inside: bool,columns: int):
	casting(Vector3.ZERO,Vector3(.784,.225,.026),.042,RUBBER)
	casting(Vector3(0,0,.011),Vector3(.769,.219,.026),.038,ZINC)
	casting(Vector3(0,0,.02),Vector3(.75,.203,.021),.031,IRON)
	for x in [-.344,.344]:
		for y in [-.061,.061]: stud(Vector3(x,y,.031),.78)
	casting(Vector3(0,-.053,.031),Vector3(.616,.078,.009),.016,COPPER)
	casting(Vector3(0,-.053,.035),Vector3(.588,.065,.007),.011,RUBBER)
	for x in [-.283,.283]:
		casting(Vector3(x,-.035,.041),Vector3(.019,.039,.02),.008,ZINC)
	# Axle coincides with the animated shutter's pivot. The hall has
	# the same throat without the private pair of reply indicators.
	rod(Vector3(-.302,-.026,.044),Vector3(.302,-.026,.044),.006,IVORY,COPPER,12)
	if not inside:
		casting(Vector3(0,.043,.032),Vector3(.58,.081,.011),.013,COPPER)
		casting(Vector3(0,.043,.038),Vector3(.564,.069,.009),.009,JADE)
		for x in [-.255,.255]: stud(Vector3(x,.043,.043),.56)
		return
	rod(Vector3(-.147,.009,.03),Vector3(-.147,.079,.03),.0035,LIGHT,COPPER)
	for line in 2:
		for i in columns:
			var at=pilot(line,i)
			turn(at,[Vector2(.022,-.002),Vector2(.022,.005),Vector2(.019,.011),Vector2(.016,.011),Vector2(.015,.008),Vector2(0,.008)],IVORY,COPPER if not line else ZINC,16,FACE)
			rod(at+Vector3.BACK*.008,at+Vector3.BACK*.01,.0158,INK,RUBBER,16)
			rod(at+Vector3(-.007,.008,.01),at+Vector3(-.007,.008,.011),.0026,LIGHT,ZINC,8)

func shutter():
	casting(Vector3(0,-.019,0),Vector3(.541,.039,.011),.007,ZINC,STAIN)
	rod(Vector3(-.27,-.036,.005),Vector3(.27,-.036,.005),.005,LIGHT,COPPER,12)
	for x in [-.224,.224]:
		rod(Vector3(x-.026,0,0),Vector3(x+.026,0,0),.009,LIGHT,ZINC,12)
		casting(Vector3(x,-.014,.005),Vector3(.044,.029,.004),.005,COPPER)
		stud(Vector3(x,-.018,.007),.44)

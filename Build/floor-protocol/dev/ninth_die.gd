extends "res://dev/registry_fascia.gd"
## Punch 09: a Bakelite accumulator and spring carriage on the old 580 mm
## switch block. The nine glass lenses and the tongue are animated in play.
const BLACK=Color("332c24")
const BRONZE=Color("d5ba86")
const ENAMEL=Color("47675c")
const PAPER=Color("eddabe")
const COOL=Color("899a85")
const CHERRY=Color("b83723")

func case() -> ArrayMesh:
	casting(Vector3(0,0,-.137),Vector3(.562,.574,.24),.031,ZINC,ENAMEL)
	casting(Vector3(0,0,-.244),Vector3(.599,.589,.032),.026,ZINC,BLACK)
	casting(Vector3(0,0,-.04),Vector3(.628,.656,.13),.045,JADE,ENAMEL)
	casting(Vector3(0,0,.024),Vector3(.609,.633,.021),.039,ZINC,BRONZE)
	casting(Vector3(0,0,.034),Vector3(.585,.61,.018),.035,JADE,ENAMEL)
	for side in [-1.,1.]:
		for post in [-1.,1.]:
			stud(Vector3(side*.261,post*.272,.044),1.03)
		for k in 6:
			var y=-.14+.039*k
			box(Vector3(side*.283,y,-.145),Vector3(.008,.013,.113),BLACK,RUBBER)
	# A gunmetal escutcheon bevels down toward nine recessed milk lenses.
	casting(Vector3(-.069,.02,.047),Vector3(.405,.408,.021),.024,ZINC,BLACK)
	casting(Vector3(-.069,.02,.061),Vector3(.389,.393,.014),.021,ZINC,COOL)
	for i in 9:
		var at=Vector3(-.193+(i%3)*.124,.144-(i/3)*.124,.069)
		var seat=[Vector2(.058,0),Vector2(.059,.009),Vector2(.054,.016),Vector2(.047,.018),Vector2(.044,.01),Vector2(0,.008)]
		turn(at,seat,Color.WHITE,COPPER,22,FACE)
		if i==8:
			turn(at,[Vector2(.058,.007),Vector2(.058,.014),Vector2(.052,.017)],CHERRY,PAINT,24,FACE)
	# The press runs down the slot at the right of the number bank.
	casting(Vector3(.207,.022,.056),Vector3(.112,.397,.031),.016,ZINC,BLACK)
	casting(Vector3(.207,.022,.075),Vector3(.03,.322,.01),.008,RUBBER,BLACK)
	for side in [-1.,1.]:
		rod(Vector3(.207+side*.037,-.137,.083),Vector3(.207+side*.037,.177,.083),.008,Color.WHITE,COPPER,12)
	box(Vector3(.207,-.082,.098),Vector3(.096,.023,.014),CHERRY,PAINT)
	metal_text(Vector3(-.069,.263,.046),"替 班 钟",.213,.046,.004,MILK,Sans)
	metal_text(Vector3(.194,.261,.049),"09",.052,.045,.004,TEA,Narrow)
	# Slot for the eighth card. The duplicate can emerge in front of it.
	casting(Vector3(0,-.235,.052),Vector3(.459,.074,.023),.013,ZINC,BRONZE)
	box(Vector3(0,-.235,.066),Vector3(.394,.035,.011),BLACK,RUBBER)
	rod(Vector3(-.20,-.255,.066),Vector3(.2,-.255,.066),.007,Color.WHITE,COPPER,14)
	for i in 6:
		box(Vector3((i-2.5)*.035,-.285,.046),Vector3(.027,.006,.012),BLACK,RUBBER)
	return bake()

func press() -> ArrayMesh:
	box(Vector3(0,0,.013),Vector3(.031,.05,.09),Color.WHITE,ZINC)
	casting(Vector3(0,0,.032),Vector3(.113,.064,.024),.014,ZINC,BLACK)
	rod(Vector3(-.069,0,.075),Vector3(.069,0,.075),.034,Color.WHITE,COPPER,18)
	rod(Vector3(-.06,0,.075),Vector3(.06,0,.075),.038,CHERRY,PAINT,24)
	for i in 8:
		var x=(i-3.5)*.013
		rod(Vector3(x,0,.075),Vector3(x+.003,0,.075),.0384,Color("922f1c"),PAINT,18)
	return bake()

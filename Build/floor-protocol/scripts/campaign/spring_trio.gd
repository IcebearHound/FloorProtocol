extends "res://scripts/campaign/casting_surface.gd"
## Three sealed household draws and their returnable bottle carrier.
const Bottle=preload("res://scripts/campaign/spring_bottle.gd")
const TEAL=Color("bed3bc")
const WAX=Color("ffe9b3")
const PITCH=.069

func press():
	soft(Vector3(0,.006,0),Vector3(.228,.012,.090),.013,TEAL,JADE,Basis.IDENTITY,.002)
	for x in [-PITCH,0.,PITCH]:
		turn(Vector3(x,.012,0),[Vector2(.030,0),Vector2(.031,.013),Vector2(.033,.014),Vector2(.034,.011),Vector2(.034,0)],TEAL,JADE,40)
	for side in [-1,1]:
		soft(Vector3(side*.109,.067,0),Vector3(.008,.122,.071),.003,TEAL,JADE,Basis.IDENTITY,.002)
		for s in [-1.,1.]:
			soft(Vector3(side*.105,.068,s*.0355),Vector3(.016,.124,.013),.004,TEAL,JADE,Basis.IDENTITY,.003)
			soft(Vector3(side*.099,.002,s*.032),Vector3(.018,.004,.018),.007,SHADE,RUBBER,Basis.IDENTITY,.001)
		# Pressed spine around the outside pin of the moving bail.
		rod(Vector3(side*.104,.096,0),Vector3(side*.122,.096,0),.014,WAX,ZINC,24)
		rod(Vector3(side*.122,.096,0),Vector3(side*.125,.096,0),.008,SHADE,ZINC,6)
		box(Vector3(side*.1251,.096,0),Vector3(.0004,.002,.008),Color.WHITE,RUBBER)
		var rail=Vector3(side*.117,.096,0)
		var hand=Vector3(side*.096,.249,0)
		var elbow=Vector3(side*.117,.228,0)
		tube([rail,elbow,elbow.lerp(hand,.5)+Vector3(side*.006,.006,0),hand],.004,Color.WHITE,ZINC)
		var z=.04*side
		for y in [.023,.067,.129]:
			casting(Vector3(0,y,z),Vector3(.220,.014,.007),.005,JADE,TEAL)
			if y==.067:
				casting(Vector3(0,y,z+side*.00375),Vector3(.195,.004,.001),.001,PAINT,WAX)
		for x in [-1,1]:
			casting(Vector3(x*.0345,.077,z),Vector3(.012,.114,.008),.004,JADE,TEAL)
			for y in [.023,.129]:
				stud(Vector3(x*.0345,y,z+side*.004),.245,Basis(Vector3.RIGHT,side*PI*.5))
	rod(Vector3(-.096,.249,0),Vector3(.096,.249,0),.004,Color.WHITE,ZINC)
	turn(Vector3(0,.249,0),[Vector2(.004,-.066),Vector2(.011,-.062),Vector2(.012,-.055),Vector2(.010,-.048),Vector2(.01,.048),Vector2(.012,.055),Vector2(.011,.062),Vector2(.004,.066)],Color.WHITE,ORANGE,18,AXLE)
	for i in range(-7,8):
		rod(Vector3(i*.006,.249,0),Vector3(i*.006+.002,.249,0),.0105,Color("ffdcb0"),ORANGE,18)

func fill() -> Node3D:
	var crate=Node3D.new(); crate.name="SpringTrio"
	for i in range(-1,2):
		var sealed=Bottle.make()
		crate.add_child(sealed,true)
		sealed.position=Vector3(i*PITCH,.112,0)
		sealed.rotation.y=i*.28
	press()
	attach(crate,"BailAndCups")
	return crate

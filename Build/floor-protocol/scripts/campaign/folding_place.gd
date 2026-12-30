extends "res://scripts/campaign/casting_surface.gd"
## SAFE-07. A folding field table, not a second place setting. Only the
## player side has a mat. The rubbed circle on the other side is old.
const GREEN=Color("2762a2")
const SUEDE=Color("bc8656")
const DEEP=Color("132b56")
const TAPE=Color("f6d599")

func table():
	soft(Vector3(0,.006,0),Vector3(1.4,.106,1.1),.047,GREEN,IRON,Basis.IDENTITY,.012)
	soft(Vector3(0,.046,0),Vector3(1.395,.028,1.095),.046,Color("f7d19e"),WOOD,Basis.IDENTITY,.004)
	soft(Vector3(0,.017,0),Vector3(1.404,.019,1.104),.047,IVORY,ZINC)
	soft(Vector3(0,-.034,0),Vector3(1.404,.013,1.104),.045,LIGHT,RUBBER)
	for side in [-1.,1.]:
		for edge in [-1.,1.]:
			var leg=Vector3(side*.61,0,edge*.46)
			# Socket, safety clip, scuffed sleeve and a levelling shoe.
			rod(leg+Vector3.DOWN*.778,leg+Vector3.DOWN*.097,.034,Color.WHITE,ZINC,18)
			rod(leg+Vector3.DOWN*.77,leg+Vector3.DOWN*.215,.036,GREEN,JADE,18)
			turn(leg,[Vector2(0,-.85),Vector2(.047,-.85),Vector2(.049,-.844),
				Vector2(.049,-.81),Vector2(.039,-.799),Vector2(.039,-.74),
				Vector2(.045,-.737),Vector2(.045,-.713),Vector2(.03,-.71)],Color.WHITE,RUBBER,20)
			for dy in [-.731,-.723]:
				rod(leg+Vector3.UP*dy,leg+Vector3.UP*(dy+.0024),.0451,SHADE,IRON,20)
			soft(leg+Vector3.DOWN*.135,Vector3(.093,.168,.093),.026,IVORY,ZINC)
			stud(leg+Vector3(side*.046,-.15,0),1.26,Basis(Vector3.FORWARD,side*PI*.5))
			var a=leg+Vector3.DOWN*.372
			var b=leg+Vector3(-.283*side,-.099,0)
			rod(a,b,.012,Color.WHITE,ZINC)
			rod(a.lerp(b,.4),a.lerp(b,.61),.015,Color.WHITE,COPPER)
			rod(a.lerp(b,.535),a.lerp(b,.57),.016,Color.WHITE,RUBBER)
			stud(Vector3(.698*side,.001,.494*edge),.68,Basis(Vector3.FORWARD,side*PI*.5))
			# Drainage slots. Kept outside both the printed bowl and the mat.
			for i in 4:
				soft(Vector3((.606-i*.043)*side,.0601,.492*edge),Vector3(.034,.001,.012),.006,IVORY,IRON)
		var rim=Vector3(.61*side,-.103,0)
		soft(rim,Vector3(.071,.13,.968),.023,DEEP,IRON)
		rod(Vector3(.61*side,-.62,-.46),Vector3(.61*side,-.62,.46),.018,Color.WHITE,ZINC)
		rod(Vector3(.61*side,-.62,-.216),Vector3(.61*side,-.62,.216),.023,Color.WHITE,RUBBER,16)
		soft(Vector3(0,-.098,.46*side),Vector3(1.22,.104,.053),.014,GREEN,IRON)
	# Low, baked-on coaster. Its centre is exactly under the other bowl.
	turn(Vector3(.274,.06,.025),[Vector2(0,.0),Vector2(.144,.0),Vector2(.143,.003),
		Vector2(.141,.0048),Vector2(0,.0048)],Color("ccaa84"),WOOD,48)
	for size in [.077,.137]:
		turn(Vector3(.274,.0649,.025),[Vector2(size,.0),Vector2(size-.002,.0)],SUEDE,WOOD,48)

func tray():
	soft(Vector3.ZERO,Vector3(.72,.008,.487),.036,Color("356fb6"),CLOTH)
	for i in [-1.,1.]:
		soft(Vector3(0,.0045,.223*i),Vector3(.65,.001,.007),.002,TAPE,CLOTH)
		for j in 17:
			box(Vector3(i*.337,.0047,.022*(j-8)),Vector3(.002,.001,.014),TAPE,CLOTH)
	# The chopsticks still lift from the existing recess.
	for x in [.217,.273]:
		soft(Vector3(x,.0044,0),Vector3(.003,.001,.365),.001,TAPE,CLOTH)
	casting(Vector3(0,-.072,.304),Vector3(.433,.108,.018),.022,IRON,DEEP)
	for x in [-.186,.186]:
		stud(Vector3(x,-.072,.313),.55)

func docket():
	# Fold-out prop on the breakfast ledger and its spring clip.
	casting(Vector3.ZERO,Vector3(.53,.386,.039),.032,WOOD,TAPE)
	casting(Vector3(0,.174,.034),Vector3(.198,.043,.024),.009,ZINC)
	for x in [-1.,1.]:
		rod(Vector3(.081*x,.162,.046),Vector3(.081*x,.195,.047),.004,IVORY,METAL)
		stud(Vector3(.064*x,.172,.047),.49)
	rod(Vector3(-.085,.195,.047),Vector3(.085,.195,.047),.005,IVORY,COPPER,14)
	rod(Vector3(-.082,.158,.049),Vector3(.082,.158,.049),.004,SHADE,RUBBER,14)
	for x in [-.167,.167]:
		rod(Vector3(x,.063,-.019),Vector3(x,-.1174,-.221),.007,IVORY,ZINC)
		rod(Vector3(x,-.182,-.023),Vector3(x,-.1174,-.221),.004,IVORY,ZINC)
		rod(Vector3(x,-.10,-.205),Vector3(x,-.1106,-.217),.013,Color.WHITE,RUBBER)
	rod(Vector3(-.17,-.1174,-.221),Vector3(.17,-.1174,-.221),.006,LIGHT,RUBBER,14)

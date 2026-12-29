extends "res://scripts/campaign/field_hardware.gd"
## Held copy of the green binder. The world copy remains on the floor or
## in the other actor's hands; it must never cover its own reader.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
var serial: Digits

func build():
	plate(self,Vector3(0,0,-.026),Vector3(.235,.3,.005),TEAL)
	for i in 4:
		plate(self,Vector3(.002+i*.0006,.001*i,-.020+i*.005),Vector3(.222,.292,.0045),PAPER)
	plate(self,Vector3.ZERO,Vector3(.231,.296,.005),Color("244d46"))
	plate(self,Vector3(-.112,0,-.012),Vector3(.015,.301,.034),Color("183530"))
	plate(self,Vector3(-.099,0,.003),Vector3(.003,.295,.002),INK)
	plate(self,Vector3(.083,.153,-.015),Vector3(.05,.022,.004),PAINT)
	plate(self,Vector3(.008,.059,.004),Vector3(.172,.112,.003),PAPER)
	Press.face(self,Vector3(.008,.059,.0065),Vector2(.172,.112),"records/custody",Rect2i(614,840,635,409))
	serial=Digits.put(self,Vector3(-.028,.026,.0075),"07",.0138,INK)
	for y in [.11,-.11]:
		plate(self,Vector3(-.088,y,.004),Vector3(.01,.007,.002),TRIM)
	plate(self,Vector3(0,-.064,.005),Vector3(.234,.014,.004),INK)

func mark(game):
	var c=game.campaign
	var code=str(c.public.get("code","")) if is_instance_valid(c) and c.enabled else ""
	var number="07" if code.is_empty() else "S-"+code
	if serial.text!=number: serial.text=number

func pose(p,offset: Vector3):
	mark(p.game)
	var reach=smoothstep(0.,p.game.director.filing_time(),p.hold_progress) if p.hold_key=="exit" else 0.
	rotation=Vector3(-.39+reach*.17,-.21,-.13+reach*.21)
	position=Vector3(-.238,-.163,-.668)+offset+Vector3(.041,.045,-.082)*reach

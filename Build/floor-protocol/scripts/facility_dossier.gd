extends "res://scripts/campaign/field_hardware.gd"
## Held copy of the green binder. The world copy remains on the floor or
## in the other actor's hands; it must never cover its own reader.
var serial: Label3D

func build():
	plate(self,Vector3(0,0,-.026),Vector3(.235,.3,.005),TEAL)
	for i in 4:
		plate(self,Vector3(.002+i*.0006,.001*i,-.020+i*.005),Vector3(.222,.292,.0045),PAPER)
	plate(self,Vector3.ZERO,Vector3(.231,.296,.005),Color("244d46"))
	plate(self,Vector3(-.112,0,-.012),Vector3(.015,.301,.034),Color("183530"))
	plate(self,Vector3(-.099,0,.003),Vector3(.003,.295,.002),INK)
	plate(self,Vector3(.083,.153,-.015),Vector3(.05,.022,.004),PAINT)
	plate(self,Vector3(.008,.059,.004),Vector3(.172,.122,.003),PAPER)
	plate(self,Vector3(.008,.105,.006),Vector3(.172,.03,.002),WIRE)
	print_on(self,Vector3(.008,.104,.0075),"07   /   隔 离 区",.016)
	print_on(self,Vector3(.008,.065,.0065),"出楼档案",.027,INK)
	serial=print_on(self,Vector3(-.03,.025,.0065),"",.017,INK)
	for i in 13:
		plate(self,Vector3(.014+i*.0054,.025,.0065),Vector3(.0014+.0011*(i%2),.021,.001),INK)
	for y in [.11,-.11]:
		plate(self,Vector3(-.088,y,.004),Vector3(.01,.007,.002),TRIM)
	plate(self,Vector3(0,-.064,.005),Vector3(.234,.014,.004),INK)

func pose(p,offset: Vector3):
	var c=p.game.campaign
	serial.text="S-"+str(c.public.code) if is_instance_valid(c) and c.enabled else "07"
	var reach=smoothstep(0.,p.game.director.filing_time(),p.hold_progress) if p.hold_key=="exit" else 0.
	rotation=Vector3(-.39+reach*.17,-.21,-.13+reach*.21)
	position=Vector3(-.235,-.261,-.545)+offset+Vector3(.041,.045,-.082)*reach

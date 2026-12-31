extends "res://scripts/campaign/field_hardware.gd"

func fit(parent: Node3D,spare: bool):
	parent.add_child(self)
	# Same lathed ferrules on the rack, in the hand and across the latch.
	var grip=Castings.new()
	var half=.155 if spare else .105
	grip.turn(Vector3.ZERO,[Vector2(.032,-half),Vector2(.041,-half+.007),Vector2(.041,half-.007),Vector2(.032,half)],Color("637fb4") if spare else Color("cd3921"),grip.PAINT,24)
	for i in range(-4,5):
		var at=Vector3.UP*(i*half*.19)
		grip.rod(at-Vector3.UP*.004,at+Vector3.UP*.004,.043,Color("364779") if spare else Color("922715"),grip.PAINT,24)
	for side in [-1,1]:
		for distance in ([.155,.50,.55] if spare else [.111]):
			var at=Vector3.UP*distance*side
			grip.rod(at-Vector3.UP*.014,at+Vector3.UP*.014,.044,Color.WHITE,Castings.ZINC,24)
			grip.rod(at-Vector3.UP*.01,at+Vector3.UP*.01,.045,GOLD if spare else PAPER,grip.PAINT,24)
	grip.attach(self,"YellowCollars" if spare else "EmergencyGrip")

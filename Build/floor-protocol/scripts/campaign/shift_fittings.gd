extends "res://scripts/campaign/route_objects.gd"
## Small reverse set for the archived breakfast film. The live station
## and the dormitory beds are the editable P sheet.
const Press=preload("res://scripts/campaign/safe07_print.gd")

static func counter_medallions(parent: Node3D):
	for i in 3:
		var desk=[Vector3(-7,.507,3),Vector3(7,.507,3),Vector3(0,.507,-5)][i]
		var icon=Rect2i(34,Press.COUNTERS[i]+11,204,Press.COUNTERS[i+1]-Press.COUNTERS[i]-18)
		Press.face(parent,desk+Vector3.BACK*.583,Vector2(.359,.249),"counters",icon)

func intake_hall():
	for side in [-1,1]:
		# Cove the public side of each opening; stop at the door leaves.
		for span in [[5.52,3.01],[11.12,4.18]]:
			var x=span[0]*side
			box(Vector3(x,1.049,-1.875),Vector3(span[1],.102,.067),ENAMEL)
			box(Vector3(x,1.103,-1.863),Vector3(span[1],.017,.076),STEEL,METAL)
			box(Vector3(x,.186,-1.885),Vector3(span[1],.045,.061),JADE)
		for x in [7.018,8.987]:
			box(Vector3(x*side,1.28,-1.881),Vector3(.064,2.56,.068),ENAMEL)
	for i in 3:
		var at=[Vector3(-7,.955,3),Vector3(7,.955,3),Vector3(0,.955,-5)][i]
		var tint=[ENAMEL,CLAY,NAVY][i]
		locate(at)
		box(Vector3(0,-.429,.516),Vector3(1.746,.666,.076),tint)
		for y in [-.177,-.696]:
			box(Vector3(0,y,.558),Vector3(1.743,.024,.012),IVORY)
		for x in [-.788,.788]:
			box(Vector3(x,-.446,.563),Vector3(.052,.623,.03),STEEL,METAL)
		soft(Vector3(0,-.448,.569),Vector3(.428,.256,.022),.017,BRASS,METAL)
		# A flat inlaid waiting line, never a physical step.
		for side in [-1,1]:
			box(Vector3(side*.851,-.95,1.273),Vector3(.038,.008,.814),tint)
			box(Vector3(side*.682,-.95,1.68),Vector3(.378,.008,.038),tint)
		box(Vector3(0,-.95,1.68),Vector3(.798,.008,.038),tint)
	pose=Transform3D.IDENTITY
	for side in [-1,1]:
		box(Vector3(side*1.273,.004,2.49),Vector3(.044,.006,8.61),JADE)
		box(Vector3(side*1.341,.004,2.49),Vector3(.015,.006,8.61),IVORY)
	# Canteen rack on the far wall, not on the chapter's serving surface.
	locate(Vector3(-2.254,0,-7.909))
	for x in [-1.065,1.065]:
		box(Vector3(x,1.79,.04),Vector3(.063,1.566,.08),STEEL,METAL)
	for level in 2:
		var h=1.291+.617*level
		box(Vector3(0,h-.026,.188),Vector3(2.322,.052,.378),JADE)
		for i in 3:
			var p=Vector3(-.743+.743*i,h,.181)
			if i==level:
				for j in 4: flask(p+Vector3(.166*j-.25,0,0),JADE if level else CLAY,1.48)
			else: crate(p,[ENAMEL,IVORY,NAVY,CLAY][i])
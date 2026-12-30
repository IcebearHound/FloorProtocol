extends "res://scripts/campaign/safe07_joinery.gd"
## Only the two operable instruments. The installation cabinets and the
## other fixed equipment live on the B1 and B2 section sheets.

static func instrument(root: Node3D,key: String):
	if root.has_node("Housing"): return
	var rack=new()
	rack.begin(root,"Housing",{})
	rack.console(root,key)
	rack.finish()

func console(root: Node3D,key: String):
	locate(Vector3.ZERO)
	var cold=key=="facility_cold"
	var tint=Color("84899c") if cold else Color("36476c")
	var depth=.217 if cold else .148
	var body=Vector3(0,.04,-depth*.5+.048)
	soft(body,Vector3(.717,.675,depth),.036,tint,GLAZED)
	box(Vector3(0,.001,.054),Vector3(.629,.485,.011),OXIDE,BRUSH)
	box(Vector3(0,-.129,.068),Vector3(.447,.071,.009),RUBBER)
	for side in [-1,1]:
		for y in [-.176,.175]:
			var bolt=Vector3(.291*side,y,.059)
			rod(bolt,bolt+Vector3.BACK*.019,.012,GOLD,BRUSH)
		for line in 8:
			box(Vector3(.359*side,-.12+line*.044,body.z),Vector3(.004,.016,depth*.67),OXIDE,BRUSH)
	box(Vector3(0,.306,.04),Vector3(.651,.137,.044),OXIDE,GLAZED)
	var label=root.get_node("Label")
	label.billboard=BaseMaterial3D.BILLBOARD_DISABLED
	label.position=Vector3(0,.308,.066); label.pixel_size=.00295
	label.outline_size=0; label.double_sided=false; label.modulate=MILK
	if cold:
		# The insulated cabinet and glass door now belong to the cold-room model.
		dial(Vector3(-.121,.048,.057),.124,-.96)
		token(Vector3(.127,.047,.064),.19,.101,28)
		tube([Vector3(.242,-.232,.048),Vector3(.261,-.411,.072),Vector3(.309,-.534,.07),Vector3(.403,-.452,-.167)],.012,RUBBER,PAINT)
		return
	# Fold-down keyboard on a shallow wall unit, not a CRT buried through
	# the wall of the adjacent office.
	var base=-.52
	root.get_node("ProgressBack").hide()
	for side in [-1,1]:
		box(Vector3(side*.238,-.361,-.044),Vector3(.039,.336,.051),OXIDE,BRUSH)
		box(Vector3(side*.238,base-.012,.095),Vector3(.039,.037,.318),OXIDE,BRUSH)
	soft(Vector3(0,base+.027,.148),Vector3(.621,.057,.277),.016,Color("bcbab1"),GLAZED)
	for row in 4:
		for col in 13: box(Vector3((col-6)*.043,base+.061,.085+.049*row),Vector3(.037,.02,.036),INK if row else OXIDE)
	box(Vector3(0,.035,.064),Vector3(.454,.225,.009),RUBBER)
	for row in 5:
		var count=6 if row==0 else 4+row
		for col in count:
			var pos=Vector3(-.173+.042*col,.103-.035*row,.069)
			box(pos,Vector3(.019+.005*((row+col)%3),.014,.003),SAFFRON if row==0 else SAGE,STRIP)

extends "res://scripts/campaign/casting_surface.gd"
## The service guide runs over the yard at the loaded case's original
## gradient. Raising the rail leaves the walking lane clear at both ends.
const DROP=1.36
const HULL=Color("897f68")
const RED=Color("bc4c27")

func carriage():
	# In the block's own frame the original guide pulley is centred at the origin.
	# Cheeks, bearings and sweeper brush straddle the cable.
	for side in [-1.,1.]:
		var out=Vector3.RIGHT*side
		var cheek=Vector3(.054*side,-.05,0)
		soft(cheek,Vector3(.213,.024,.166),.022,Color.WHITE,ORANGE,AXLE)
		box(cheek+out*.012,Vector3(.009,.02,.143),INK)
		for z in [-.064,.064]:
			var hub=Vector3(0,0,z)
			rod(hub+out*.025,hub+out*.075,.031,Color.WHITE,ZINC,16)
			rod(hub+out*.072,hub+out*.083,.021,Color.WHITE,IRON,6)
			rod(hub+out*.082,hub+out*.084,.009,Color.WHITE,COPPER,12)
		rod(out*.016,out*.072,.027,Color.WHITE,ZINC,16)
		rod(out*.07,out*.082,.017,Color.WHITE,COPPER,6)
		for i in 3:
			box(cheek+out*.013+Vector3(0,-.052,(i-1)*.052),Vector3(.003,.036,.017),INK,PAINT,Basis(Vector3.RIGHT,.53))
	soft(Vector3(0,-.13,0),Vector3(.14,.032,.167),.016,Color.WHITE,IRON)
	for z in [-.058,.058]:
		rod(Vector3(-.05,-.144,z),Vector3(.05,-.144,z),.016,Color.WHITE,ZINC)
	soft(Vector3(0,-.16,0),Vector3(.071,.044,.055),.009,Color.WHITE,COPPER)

func straps():
	# The load rests on a yoke under the rollers, not on the cable itself.
	var pin=Vector3(0,DROP-.16,0)
	rod(pin,pin-Vector3.UP*.241,.011,Color.WHITE,ZINC,12)
	for i in 6:
		rod(pin-Vector3.UP*(.026+i*.031),pin-Vector3.UP*(.036+i*.031),.013,Color.WHITE,RUBBER)
	var spreader=pin-Vector3.UP*.228
	soft(spreader,Vector3(.127,.045,.197),.017,Color.WHITE,IRON)
	soft(spreader,Vector3(.128,.011,.198),.017,Color.WHITE,ORANGE)
	for side in [-1.,1.]:
		for sign_z in [-1.,1.]:
			var seat=Vector3(.116*side,.141,.167*sign_z)
			soft(seat,Vector3(.058,.011,.066),.009,Color.WHITE,ZINC)
			for z in [-.021,.021]:
				stud(seat+Vector3(0,.006,z),.51,Basis.IDENTITY)
			var bolt=seat+Vector3.UP*.024
			rod(seat,bolt,.011,Color.WHITE,COPPER,14)
			var anchor=spreader+Vector3(side*.046,0,sign_z*.08)
			var pull=(anchor-bolt).normalized()
			rod(bolt,anchor,.0065,Color.WHITE,ZINC)
			rod(bolt,bolt+pull*.113,.012,Color.WHITE,RUBBER)
			rod(bolt+pull*.091,bolt+pull*.12,.013,BELT)
			rod(anchor-pull*.117,anchor,.01,Color.WHITE,ORANGE)
			rod(anchor-pull*.028,anchor,.013,Color.WHITE,ZINC)

func girder(length: float):
	# The left side of the sloping frame is the house. The zinc hooks
	# stop at the existing cladding, 1.463 m inside the pulley line.
	var middle=Vector3(0,.107,length*.5)
	var span=length+.52
	box(middle,Vector3(.038,.117,span),Color.WHITE,JADE)
	for sign_y in [-1.,1.]:
		box(middle+Vector3.UP*sign_y*.053,Vector3(.104,.023,span),Color.WHITE,ZINC)
		box(middle+Vector3.UP*sign_y*.053,Vector3(.111,.014,span),Color.WHITE,IRON)
	var a=Vector3(0,-.054,-.246)
	rod(a,a+Vector3.BACK*span,.011,Color.WHITE,ZINC,12)
	box(middle-Vector3.UP*.11,Vector3(.021,.097,span),HULL,IRON)
	for at in [0.,length]:
		var cap=Vector3(0,.044,at+(-.181 if at==0. else .181))
		soft(cap,Vector3(.152,.224,.113),.019,Color.WHITE,ORANGE)
		for d in [-1.,1.]:
			var outer=cap+Vector3.RIGHT*.066*d
			rod(outer,outer+Vector3.RIGHT*.021*d,.064,Color.WHITE,IRON,22)
			rod(outer,outer+Vector3.RIGHT*.025*d,.033,Color.WHITE,ZINC,8)
			rod(outer,outer+Vector3.RIGHT*.032*d,.02,Color.WHITE,COPPER,6)
		rod(cap+Vector3.UP*.111,cap+Vector3.UP*.132,.034,Color.WHITE,ZINC,12)
	for z in [2.04,4.97,length-.37]:
		var foot=Vector3(-1.44,.171,z)
		soft(foot,Vector3(.56,.103,.207),.021,Color.WHITE,JADE,AXLE)
		for sign_y in [-1,1]:
			for sign_z in [-1,1]:
				stud(foot+Vector3(.048,.201*sign_y,.063*sign_z),1.48,AXLE)
		box(foot+Vector3(.743,.044,0),Vector3(1.592,.082,.101),Color.WHITE,IRON)
		box(foot+Vector3(.743,.083,0),Vector3(1.592,.02,.136),Color.WHITE,ZINC)
		var brace=Vector3(.043,-.232,0)
		rod(foot+brace,foot+Vector3(.796,.011,0),.037,Color.WHITE,JADE)
		for d in [-1.,1.]:
			var bolt=Vector3(.058*d,.062,z)
			rod(bolt,bolt+Vector3.UP*.221,.011,Color.WHITE,ZINC)
			rod(bolt,bolt+Vector3.UP*.033,.019,Color.WHITE,COPPER,6)
			rod(bolt+Vector3.UP*.188,bolt+Vector3.UP*.222,.017,Color.WHITE,ZINC,6)

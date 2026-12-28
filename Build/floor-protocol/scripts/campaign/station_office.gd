extends "res://scripts/campaign/station_masonry.gd"
## The duty room is a recess on the public side of a full-height wall.
## Local +Z faces the queue. Keep the actual CRT, register, pass and
## telephone attached to their measured counter fittings.
const Signs=preload("res://scripts/campaign/station_signs.gd")
const Hardware=preload("res://scripts/campaign/field_hardware.gd")
const RED=Color("b44128")
const VITREOUS=Color("205852")

static func install(root: Node3D):
	var shell=new()
	shell.casework()
	shell.mount(root,"DutyRoom",1,0.)
	var detail=new()
	detail.cabinet()
	detail.clock()
	detail.mount(root,"DutyFittings",1,27.)
	var signs=Hardware.new()
	root.add_child(signs)
	signs.name="DutyLettering"
	Signs.fit(root,Signs.DESK,Vector3(0,2.984,.302),Vector2(2.333,.768))
	Signs.fit(root,Signs.CREST,Vector3(0,.399,.094),Vector2(.921,.307))
	Signs.fit(root,Signs.FIRST_AID,Vector3(1.238,1.571,-1.445),Vector2(.557,.184))
	var number=signs.print_on(root,Vector3(-1.61,2.991,.326),"07",.39,GREEN)
	number.font_size=92; number.pixel_size=.39/92.
	signs.light(root,Vector3(.548,1.702,-1.167),Color("ffe3ac"),.19,2.86).light_specular=.04
	signs.light(root,Vector3(-.194,3.018,1.34),Color("fff1bf"),.71,3.815).light_specular=.43
	# Key the worktop and hands locally; let the side lanterns be fills.
	var key=SpotLight3D.new()
	root.add_child(key); key.name="CounterPendant"
	key.position=Vector3(-.651,2.352,.332)
	key.rotation.x=-1.13
	key.light_color=Color("ffe1ac"); key.light_energy=1.024
	key.light_specular=.24; key.spot_range=3.17; key.spot_angle=61.
	key.shadow_enabled=true; key.shadow_bias=.052
	key.distance_fade_enabled=true; key.distance_fade_begin=10.
	key.distance_fade_shadow=8.; key.distance_fade_length=6.

func casework():
	# Flush brass shoes at the ends of the yellow line. The walking
	# lane from the medic to the carriage crosses this corner.
	for side in [-1.,1.]:
		var inset=Vector3(side*2.13,0.,2.21)
		soft(inset,Vector3(.218,.014,.387),.023,DARK,IRON)
		soft(inset+Vector3.UP*.006,Vector3(.178,.011,.344),.018,STRAW,COPPER)
		for i in range(-1,2):
			box(inset+Vector3(0,.012,i*.094),Vector3(.094,.006,.058),Color("ffd376"),OPAL)
	# Staff side: solid back, glazed wall panels, header and return piers.
	box(Vector3(0,2.353,-1.696),Vector3(5.289,4.714,.161),LIMESTONE,STONE)
	for i in 9:
		var at=Vector3((i-4)*.538,1.322,-1.591)
		box(at,Vector3(.532,2.591,.093),Color("c5c0a6") if i%2 else Color("cfcbb8"),GLAZE)
		box(at+Vector3.UP*.072,Vector3(.536,.061,.114),VITREOUS)
	box(Vector3(0,2.509,-.78),Vector3(5.151,.201,1.789),GREEN,IRON)
	for side in [-1.,1.]:
		var pier=Vector3(side*2.329,2.354,-.801)
		soft(pier,Vector3(.633,4.719,1.915),.084,LIMESTONE,STONE)
		# Continuous pilaster, kick plate and a ribbed opal lantern in a
		# copper socket. No freestanding desk legs or unsupported roof.
		var upright=Vector3(side*2.336,1.791,.132)
		soft(upright,Vector3(.447,3.577,.159),.058,DARK,IRON)
		for j in [-1.,1.]:
			box(upright+Vector3(j*.182,0,.081),Vector3(.023,3.583,.037),STRAW,COPPER)
		var globe=Vector3(side*2.336,1.768,.218)
		turn(globe,[Vector2(.098,-.613),Vector2(.138,-.54),Vector2(.138,.537),Vector2(.098,.594)],Color("ffdf9e"),OPAL,16)
		for y in [-.573,.573]:
			soft(globe+Vector3.UP*y,Vector3(.36,.127,.325),.064,MINT,IRON)
			soft(globe+Vector3.UP*(y+.022),Vector3(.377,.046,.339),.064,STRAW,COPPER)
		for j in [-1.,0.,1.]:
			var bar=globe+Vector3(j*.102,-.548,.147-.035*absf(j))
			rod(bar,bar+Vector3.UP*1.083,.009,GREEN,METAL,7)
		for y in [.127,.878,2.526,3.541]:
			soft(Vector3(side*2.331,y,-.754),Vector3(.715,.169,1.978),.092,GREEN,IRON)
			soft(Vector3(side*2.331,y+.08,-.754),Vector3(.739,.021,1.998),.079,STRAW)
		# Returns read from the foot of the stairs, before the text does.
		var side_wall=Vector3(side*2.644,1.715,-.723)
		box(side_wall,Vector3(.051,1.262,1.045),GREEN)
		box(side_wall+Vector3(side*.028,0,0),Vector3(.026,1.163,.94),IVORY)
		for size in [Vector3(.021,.179,.614),Vector3(.021,.614,.179)]:
			box(side_wall+Vector3(side*.047,0,0),size,RED)
	# A continuous stone sill between the two original desks. Brass and
	# timber wrap the ends so the public side never looks through to shoes.
	soft(Vector3(0,.36,-.066),Vector3(4.226,.713,.149),.048,GREEN)
	soft(Vector3(0,.366,.025),Vector3(1.112,.713,.124),.039,VITREOUS,GLAZE)
	for x in [-.523,.523]:
		box(Vector3(x,.393,.09),Vector3(.041,.653,.054),STRAW,COPPER)
	for y in [.073,.709]:
		box(Vector3(0,y,.081),Vector3(4.194,.065,.067),DARK)
		box(Vector3(0,y+.03,.118),Vector3(4.201,.015,.017),STRAW)
	soft(Vector3(0,.743,.108),Vector3(4.191,.069,.157),.038,Color("d6b889"),WOOD)
	soft(Vector3(0,.74,-.19),Vector3(1.038,.076,.472),.041,Color("d6b889"),WOOD)
	# Pressed enamel marquee below the louvred ventilation box.
	soft(Vector3(0,3.98,-.765),Vector3(4.563,1.447,1.725),.069,DARK,IRON)
	for i in 10:
		box(Vector3(0,3.594+i*.098,.118),Vector3(4.162,.047,.132),MINT,IRON,Basis(Vector3.RIGHT,-.32))
	soft(Vector3(0,2.983,-.528),Vector3(4.579,.98,1.618),.129,GREEN)
	for y in [2.516,3.45]:
		soft(Vector3(0,y,-.53),Vector3(4.672,.082,1.742),.112,STRAW,COPPER)
		soft(Vector3(0,y-.027,-.53),Vector3(4.708,.021,1.784),.112,STRAW)
	casting(Vector3(0,2.984,.279),Vector3(2.378,.811,.034),.038,COPPER)
	for side in [-1.,1.]:
		box(Vector3(side*.991,2.459,.179),Vector3(1.841,.021,.099),Color("ffeac1"),OPAL)
	turn(Vector3(-1.61,2.986,.273),[Vector2(.364,0.),Vector2(.364,.034),Vector2(.332,.045),Vector2(0.,.045)],STRAW,PAINT,48,FACE)

func cabinet():
	for side in [-1.,1.]:
		var at=Vector3(side*1.343,1.014,-1.385)
		soft(at+Vector3.DOWN*.52,Vector3(1.378,1.007,.492),.028,DARK,IRON)
		box(at,Vector3(1.414,.055,.527),LIMESTONE)
		for y in [-.187,-.52,-.843]:
			for j in [-.332,.332]:
				soft(at+Vector3(j,y,.251),Vector3(.637,.311,.042),.012,VITREOUS)
				box(at+Vector3(j,y+.077,.288),Vector3(.19,.026,.037),STRAW,METAL)
	var case_at=Vector3(1.238,1.658,-1.52)
	soft(case_at,Vector3(.944,.75,.139),.019,IVORY,GLAZE)
	for size in [Vector3(.227,.077,.016),Vector3(.077,.227,.016)]:
		box(case_at+Vector3(.0,.169,.073),size,RED)
	box(Vector3(-1.368,1.901,-1.525),Vector3(1.107,.738,.189),DARK,IRON)
	for i in 12:
		var at=Vector3(-1.754+(i%4)*.26,1.674+floori(i/4.)*.231,-1.413)
		box(at,Vector3(.24,.207,.089),MINT)
		box(at+Vector3.UP*.021+Vector3.BACK*.046,Vector3(.13,.056,.007),IVORY)
		rod(at+Vector3(0,-.052,.039),at+Vector3(0,-.052,.078),.017,STRAW,METAL,9)

func clock():
	var center=Vector3(1.61,2.986,.277)
	turn(center,[Vector2(.353,0),Vector2(.365,.028),Vector2(.365,.076),Vector2(.349,.089),Vector2(.329,.089),Vector2(.321,.082)],STRAW,COPPER,48,FACE)
	turn(center,[Vector2(.325,.087),Vector2(.325,.092),Vector2(0.,.092)],IVORY,OPAL,48,FACE)
	for i in 60:
		var rot=Basis(Vector3.BACK,-i*TAU/60.)
		var major=i%5==0
		box(center+rot*Vector3(0,.268 if major else .289,.097),Vector3(.02 if major else .008,.077 if major else .032,.007),DARK,PAINT,rot)
	# The half-hour hand is between six and seven, not on six.
	for hand in [[6.5/12.,.177,.033],[.5,.263,.019]]:
		var rot=Basis(Vector3.BACK,-hand[0]*TAU)
		box(center+rot*Vector3(0,hand[1]*.39,.105),Vector3(hand[2],hand[1]*1.18,.012),GREEN,PAINT,rot)
	rod(center+Vector3.BACK*.108,center+Vector3.BACK*.123,.029,RED,GLAZE,12)

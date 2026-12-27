extends "res://dev/registry_fascia.gd"
## Build both halves of the handoff on the same 86 cm cabinet. The two
## desktops have the same receiving height and a free 41×28 cm landing.
const WALNUT=Color("945e44")
const EDGE=Color("563d31")
const HANDLE=Color("e2ac62")
const VERDIGRIS=Color("44877a")
const CARD=Color("e6c892")
const RED=Color("9f301e")
const LOW=Color("162622")
const BED=.837

func joinery():
	for x in [-.371,.371]:
		for z in [-.219,.219]:
			box(Vector3(x,.389,z),Vector3(.06,.749,.06),EDGE,WOOD)
			box(Vector3(x,.063,z),Vector3(.064,.10,.064),HANDLE,COPPER)
			box(Vector3(x,.013,z),Vector3(.063,.025,.063),INK,IRON)
			box(Vector3(x,.131,z),Vector3(.067,.014,.067),WALNUT,WOOD)
		box(Vector3(x,.377,0),Vector3(.038,.389,.412),WALNUT,WOOD)
		for y in [.165,.59,.715]:
			box(Vector3(x,y,0),Vector3(.061,.053,.413),EDGE,WOOD)
	soft(Vector3(0,.755,0),Vector3(.864,.062,.562),.031,WALNUT,WOOD,Basis.IDENTITY,.011)
	soft(Vector3(0,.741,0),Vector3(.866,.008,.565),.031,HANDLE,COPPER)
	for z in [-.222,.219]: box(Vector3(0,.434,z),Vector3(.721,.538,.038),EDGE,WOOD)
	for i in 4:
		var at=Vector3(0,.252+.132*i,.249)
		casting(at,Vector3(.676,.125,.032),.006,WOOD,WALNUT.lightened(.034*(i%2)))
		casting(at+Vector3(0,0,.018),Vector3(.643,.096,.018),.006,WOOD,EDGE)
		casting(at+Vector3(0,0,.024),Vector3(.635,.088,.018),.005,WOOD,WALNUT)
		casting(at+Vector3(0,0,.034),Vector3(.116,.054,.005),.008,COPPER,HANDLE)
		box(at+Vector3(0,0,.037),Vector3(.096,.033,.002),CARD,IRON)
		metal_text(at+Vector3(0,0,.0385),"0%d — 0%d"%[7-2*i,8-2*i],.077,.019,.001,LOW,Narrow)
		for sign_x in [-.193,.193]:
			var pull=at+Vector3(sign_x,0,.037)
			for offset in [-.048,.048]:
				var a=pull+Vector3.RIGHT*offset
				rod(a,a+Vector3.BACK*.01,.017,HANDLE,COPPER)
				rod(a,a+Vector3.BACK*.026,.006,HANDLE,COPPER)
			rod(pull+Vector3(-.054,0,.026),pull+Vector3(.054,0,.026),.008,HANDLE,COPPER)
	# Raised lip. Room for fingers at the front.
	soft(Vector3(0,.801,0),Vector3(.612,.031,.412),.036,VERDIGRIS,IRON)
	soft(Vector3(0,.822,0),Vector3(.582,.018,.391),.027,LOW,IRON)
	soft(Vector3(0,.8315,0),Vector3(.55,.011,.357),.018,CARD,IRON)
	for x in [-1,1]:
		box(Vector3(x*.28,.844,0),Vector3(.025,.038,.29),HANDLE,COPPER)
		for z in [-.109,.109]: rod(Vector3(x*.28,.86,z),Vector3(x*.28,.868,z),.007,LOW,IRON)
	for z in [-.148,.148]:
		box(Vector3(0,.8373,z),Vector3(.39,.001,.002),RED,IRON)
		for x in [-.195,.195]:
			box(Vector3(x,.8373,z*.913),Vector3(.002,.001,.028),RED,IRON)

func safelight():
	var pole=Vector3(-.353,.786,-.193)
	turn(pole,[Vector2(0,0),Vector2(.064,0),Vector2(.064,.027),Vector2(.041,.04),Vector2(.021,.044),Vector2(.017,.293),Vector2(.05,.317),Vector2(0,.317)],HANDLE,COPPER)
	var at=pole+Vector3.UP*.316
	turn(at,[Vector2(0,0),Vector2(.077,0),Vector2(.076,.029),Vector2(.056,.047),Vector2(0,.047)],LOW,IRON)
	turn(at,[Vector2(0,.205),Vector2(.089,.205),Vector2(.092,.22),Vector2(.052,.258),Vector2(.012,.264),Vector2(.012,.277),Vector2(0,.277)],VERDIGRIS,IRON)
	for i in 6:
		var p=at+Basis(Vector3.UP,i*PI/3.)*Vector3.RIGHT*.066
		rod(p+Vector3.UP*.024,p+Vector3.UP*.208,.003,HANDLE,COPPER,6)
	for h in [.048,.193]:
		rod(at+Vector3.UP*(h-.003),at+Vector3.UP*(h+.003),.068,HANDLE,COPPER,20)
	var cable=PackedVector3Array([pole,pole+Vector3(.002,.012,-.105)])
	for i in 9: cable.append(pole+Vector3(-.026*absf(sin(i*1.7)),.001-.095*i,-.11-.01*cos(i*1.76)))
	sweep(cable,.006,INK,IRON,7)

func negative_tin(at: Vector3,hue: Color):
	turn(at,[Vector2(0,0),Vector2(.055,0),Vector2(.055,.045),Vector2(.061,.046),Vector2(.061,.063),Vector2(.056,.068),Vector2(0,.068)],hue,IRON,18)
	rod(at+Vector3.UP*.016,at+Vector3.UP*.035,.056,CARD,IRON,18)
	rod(at+Vector3.UP*.066,at+Vector3.UP*.069,.047,CARD,IRON,18)
	rod(at+Vector3.UP*.069,at+Vector3.UP*.07,.012,hue,IRON,14)

func dressing(inside: bool):
	var rack=Vector3(.35,.786,-.003)
	negative_tin(rack+Vector3.FORWARD*.104,VERDIGRIS)
	negative_tin(rack+Vector3(0,.07,-.104),LOW)
	negative_tin(rack+Vector3(0,.14,-.104),RED)
	negative_tin(rack+Vector3(-.013,0,.036),Color("cfa53d"))
	negative_tin(rack+Vector3(.004,.07,.036),VERDIGRIS)
	if inside:
		safelight()
		# A 35 mm spool, not a loose pickup.
		var reel=Vector3(-.355,.788,.078)
		for h in [0.,.145]:
			var start=reel+Vector3.UP*h
			rod(start,start+Vector3.UP*.009,.064,HANDLE,COPPER,18)
			for i in 6:
				var slot=start+Basis(Vector3.UP,i*PI/3.)*Vector3(.041,.007,0)
				rod(slot,slot+Vector3.UP*.0035,.012,LOW,IRON,9)
		rod(reel,reel+Vector3.UP*.15,.05,INK,IRON,18)
		rod(reel,reel+Vector3.UP*.169,.018,VERDIGRIS,IRON,12)
	else:
		var stamp=Vector3(-.361,.787,.033)
		soft(stamp+Vector3.UP*.01,Vector3(.102,.021,.171),.008,LOW,IRON)
		soft(stamp+Vector3.UP*.026,Vector3(.089,.012,.162),.007,RED,IRON)
		turn(stamp,[Vector2(0,.031),Vector2(.041,.031),Vector2(.04,.054),Vector2(.014,.062),Vector2(.011,.104),Vector2(.026,.132),Vector2(.022,.151),Vector2(0,.153)],EDGE,WOOD)
		rod(stamp+Vector3.UP*.071,stamp+Vector3.UP*.085,.014,HANDLE,COPPER)

func cabinet(inside: bool) -> ArrayMesh:
	joinery()
	dressing(inside)
	return bake()

func marquee() -> ArrayMesh:
	# Above the open leaf, on the porch. Cropped letters would obscure
	# which of the identical houses is the darkroom.
	var at=Vector3(0,0,.042)
	casting(at,Vector3(1.736,.365,.073),.039,PAINT,SIGN)
	for s in [-1.,1.]:
		box(at+Vector3(0,.153*s,.038),Vector3(1.63,.008,.006),MILK,LETTERS)
		for x in [-.825,.825]:
			var screw=at+Vector3(x,.106*s,.034)
			rod(screw,screw+Vector3.BACK*.011,.012,HANDLE,COPPER)
	metal_text(at+Vector3(-.167,0,.064),"底 片 交 接",1.094,.205,.031,MILK)
	casting(at+Vector3(.576,0,.043),Vector3(.406,.259,.018),.025,PAINT,RED)
	metal_text(at+Vector3(.576,0,.062),"A04",.324,.17,.01,MILK,Narrow)
	return bake()

func alley() -> ArrayMesh:
	# Follow the wall. Address the player entering from the park.
	var at=Vector3(9.475,1.974,.044)
	casting(at,Vector3(4.16,.898,.088),.077,PAINT,OLD)
	casting(at+Vector3.BACK*.049,Vector3(4.035,.78,.031),.047,PAINT,SIGN)
	metal_text(at+Vector3(-.372,.021,.09),"照相馆",2.42,.561,.043,MILK)
	var dot=at+Vector3(1.469,0,.06)
	rod(dot,dot+Vector3.BACK*.035,.334,CRIMSON,PAINT,28)
	box(dot+Vector3(0,0,.04),Vector3(.418,.057,.012),MILK,LETTERS)
	for s in [-1.,1.]:
		box(dot+Vector3(.109,s*.088,.04),Vector3(.281,.061,.012),MILK,LETTERS,Basis(Vector3.BACK,-s*.717))
	# Long service conduit with two old porcelain junctions.
	for line in 2:
		var cord=PackedVector3Array()
		for i in 65:
			var t=i/64.
			cord.append(Vector3(.39+12.25*t,3.37+.071*line-absf(sin(t*PI*3))*(.311-line*.075),.062+line*.04))
		sweep(cord,.018,INK,IRON,7)
	for i in 4:
		var p=Vector3(.39+4.081*i,3.406,.046)
		casting(p,Vector3(.34,.368,.142),.047,ZINC,CERAMIC)
		casting(p+Vector3.BACK*.081,Vector3(.302,.309,.037),.027,IRON,JADELITE)
		for s in [-1.,1.]:
			rod(p+Vector3(0,s*.118,.091),p+Vector3(0,s*.118,.109),.019,RUST,COPPER)
	for i in 3:
		var p=Vector3(1.846+1.98*i,1.871,.04)
		box(p,Vector3(1.442,1.743,.111),EDGE,WOOD)
		for k in 8:
			box(p+Vector3(0,(k-3.5)*.194,.074),Vector3(1.331,.181,.054),WALNUT.lerp(EDGE,.71*sin(.794*k+i)),WOOD)
		for s in [-1.,1.]:
			box(p+Vector3(.717*s,0,.076),Vector3(.091,1.732,.078),EDGE,WOOD)
			box(p+Vector3(0,.842*s,.095),Vector3(1.512,.104,.125),CERAMIC,ZINC)
			box(p+Vector3(0,.459*s,.13),Vector3(1.362,.057,.044),RUST,ZINC)
			for j in 5:
				var stud_at=p+Vector3((j-2)*.306,s*.459,.157)
				rod(stud_at,stud_at+Vector3.BACK*.01,.017,OLD,ZINC)
	return bake()

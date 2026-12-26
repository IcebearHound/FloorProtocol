extends "res://scripts/campaign/route_objects.gd"
## Original municipal dispatch bike for the open-source build. This source
## has no model dependency: frames, rims, tyres and tank are lofted in metres.
const Kit=preload("res://scripts/campaign/route_objects.gd")
const Detail=preload("res://dev/watch_round_fittings.gd")
const OXIDE=Color("9b3325")
const DARK=Color("242c2d")
const AXIS=Basis(Vector3.BACK,-PI*.5)
const NOSE=Basis(Vector3.RIGHT,-PI*.5)

static func build(root_set):
	var bike=Detail.part(root_set,"Motorcycle",Vector3.ZERO)
	var fork=Detail.part(bike,"Steering",Detail.PIVOT)
	var frame=Kit.new()
	var bars=Kit.new()
	var lamp=Kit.new()
	var tail=Kit.new()
	for i in 2:
		var wheel=Kit.new()
		var hub=Vector3(0,.33 if i==0 else .32,-.825 if i==0 else .825)
		var radius=hub.y
		wheel.turn(Vector3.ZERO,[Vector2(.225,-.05),Vector2(.267,-.072),Vector2(radius-.026,-.065),Vector2(radius,-.033),Vector2(radius,.033),Vector2(radius-.026,.065),Vector2(.267,.072),Vector2(.225,.05),Vector2(.225,-.05)],Color("1f2121"),PAINT,48,AXIS)
		wheel.turn(Vector3.ZERO,[Vector2(.189,-.044),Vector2(.205,-.057),Vector2(.242,-.055),Vector2(.242,.055),Vector2(.205,.057),Vector2(.189,.044),Vector2(.189,-.044)],DARK,METAL,40,AXIS)
		wheel.rod(Vector3.LEFT*.115,Vector3.RIGHT*.115,.059,STEEL,METAL,20)
		for s in [-1.,1.]:
			var lip=Vector3.RIGHT*s*.057
			wheel.turn(lip,[Vector2(.21,-.001),Vector2(.222,-.001),Vector2(.222,.001),Vector2(.21,.001)],BRASS,METAL,40,AXIS)
			wheel.rod(lip,lip*1.12,.126,STEEL,METAL,32)
			for j in 12:
				var spoke=Vector3.UP.rotated(Vector3.RIGHT,TAU*j/12.)
				wheel.rod(lip*1.1+spoke*.095,lip*1.15+spoke*.095,.012,INK,PAINT)
		for j in 8:
			var spoke=Vector3.UP.rotated(Vector3.RIGHT,TAU*j/8.)
			wheel.rod(spoke*.04,spoke.rotated(Vector3.RIGHT,.24)*.215,.016,INK,METAL,8)
		for j in 40:
			var basis=Basis(Vector3.RIGHT,TAU*j/40.)
			wheel.box(basis.y*radius,Vector3(.069,.003,.017),RUBBER,PAINT,basis*Basis(Vector3.UP,.26))
		wheel.mount(fork if not i else bike,"Front" if not i else "Rear",1,65.).position=hub-(Detail.PIVOT if not i else Vector3.ZERO)
		var panel=bars if not i else frame
		panel.pose.origin=-Detail.PIVOT if not i else Vector3.ZERO
		for j in range(-14,12):
			var basis=Basis(Vector3.RIGHT,j*.087)
			panel.box(hub+basis.y*(radius+.044),Vector3(.168 if not i else .23,.014,.034),OXIDE,GLAZE,basis)
			panel.box(hub+basis.y*(radius+.052),Vector3(.028,.003,.034),IVORY,GLAZE,basis)
	for s in [-1.,1.]:
		bars.rod(Vector3(s*.096,.326,-.824),Vector3(s*.096,.967,-.46),.023,STEEL,METAL,16)
		bars.rod(Vector3(s*.096,.346,-.814),Vector3(s*.096,.649,-.642),.032,OXIDE,GLAZE,16)
		frame.tube([Vector3(s*.136,.317,.824),Vector3(s*.136,.303,.286),Vector3(s*.131,.184,.147),Vector3(s*.132,.184,-.244),Vector3(s*.124,.427,-.316),Vector3(s*.103,.893,-.434)],.028,DARK)
		frame.rod(Vector3(s*.116,.74,.47),Vector3(s*.14,.835,-.346),.02,DARK)
		frame.rod(Vector3(s*.138,.334,.81),Vector3(s*.142,.723,.488),.034,DARK)
		frame.rod(Vector3(s*.13,.318,.286),Vector3(s*.115,.742,.286),.02,DARK)
		frame.soft(Vector3(s*.134,.594,.304),Vector3(.044,.186,.271),.019,OXIDE,GLAZE,Basis(Vector3.RIGHT,.12),.013)
		frame.soft(Vector3(s*.155,.609,.308),Vector3(.004,.046,.196),.001,IVORY,GLAZE,Basis(Vector3.RIGHT,.12))
		for n in 8:
			var mid=Vector3(s*.14,.433+.03*n,.747-.024*n)
			frame.rod(mid,mid+Vector3(0,.012,-.009),.047,BRASS,METAL,12)
	for n in 9:
		frame.soft(Vector3(0,.433+.035*n,-.052),Vector3(.229,.016,.327),.028,Color("7c807e"),METAL)
	bars.rod(Vector3(-.123,.961,-.46),Vector3(.123,.961,-.46),.024,DARK)
	bars.turn(Vector3(0,.78,-.685),[Vector2(0,-.103),Vector2(.093,-.069),Vector2(.103,-.022),Vector2(.096,.012),Vector2(.07,.014)],OXIDE,GLAZE,32,NOSE)
	lamp.pose.origin=-Detail.PIVOT
	lamp.rod(Vector3(0,.78,-.687),Vector3(0,.78,-.7),.076,Color("fff4c4"),GLAZE,32)
	frame.soft(Vector3(0,.407,-.055),Vector3(.302,.258,.413),.096,DARK,METAL,Basis.IDENTITY,.037)
	frame.soft(Vector3(0,.873,-.183),Vector3(.382,.241,.492),.151,OXIDE,GLAZE,Basis.IDENTITY,.084)
	frame.soft(Vector3(0,.883,-.183),Vector3(.39,.066,.496),.153,IVORY,GLAZE,Basis.IDENTITY,.019)
	frame.rod(Vector3(0,.857,-.392),Vector3(0,.944,-.43),.055,DARK)
	Detail.fit_cruiser(bike,fork,frame,bars,lamp,tail)

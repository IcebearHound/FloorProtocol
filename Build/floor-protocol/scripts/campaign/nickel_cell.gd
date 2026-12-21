extends "res://scripts/campaign/casting_surface.gd"
## Single pressed cell — the copper/nickel shoulders and blue ferrule match
## the counter's original till ribbon. Same mesh on the palm and in the tray.
static var die: ArrayMesh

static func cell(length:=.078) -> MeshInstance3D:
	if not die:
		var swage=new(); swage.ferrule(); die=swage.bake()
	var cylinder=MeshInstance3D.new(); cylinder.mesh=die
	cylinder.name="DryCell"
	cylinder.scale=Vector3.ONE*(length/.078)
	cylinder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cylinder

func ferrule():
	var blue=Color("9cb9ed")
	var rose=Color("e38663")
	var black=Color("141822")
	# Closed steel cup and negative contact ring.
	turn(Vector3.ZERO,[Vector2(0,-.039),Vector2(.0074,-.039),Vector2(.0083,-.0387),Vector2(.0096,-.0387),Vector2(.0106,-.0383),Vector2(.01096,-.0372),Vector2(.01096,-.035),Vector2(.0108,-.0343)],LIGHT,ZINC,36)
	turn(Vector3.ZERO,[Vector2(.01081,-.0367),Vector2(.0111,-.0359),Vector2(.01123,-.0349),Vector2(.01123,.0122)],blue,IRON,36)
	turn(Vector3.ZERO,[Vector2(.011225,.012),Vector2(.011235,.0135)],Color("eddaac"),PAINT,36)
	turn(Vector3.ZERO,[Vector2(.01123,.0134),Vector2(.01124,.0327),Vector2(.01105,.0342),Vector2(.01069,.035),Vector2(.0103,.0353),Vector2(.0092,.0353),Vector2(.009,.0346)],rose,COPPER,40)
	turn(Vector3.ZERO,[Vector2(.0092,.034),Vector2(.0092,.0349),Vector2(.0085,.0355),Vector2(.0073,.0355),Vector2(.007,.034)],Color.WHITE,RUBBER,36)
	turn(Vector3.ZERO,[Vector2(.0074,.034),Vector2(.0074,.035),Vector2(.006,.0358),Vector2(.0039,.036),Vector2(.0036,.0364),Vector2(.00355,.0385),Vector2(.0033,.039),Vector2(0,.039)],Color.WHITE,ZINC,36)
	# Printed polarity, ink registration ticks and the seam on the back.
	for n in 4:
		var a=Basis(Vector3.UP,n*PI*.5)
		var tip=a.z*.01127
		for cross in [Vector3(.0049,.0011,.00013),Vector3(.0011,.0049,.00013)]:
			box(tip+Vector3.UP*.0238,cross,black,PAINT,a)
		box(tip+Vector3.DOWN*.0298,Vector3(.0047,.001,.00013),LIGHT,PAINT,a)
		if n%2==0:
			for i in 11:
				var tick=Vector3.UP*(.008-.00075*i)
				box(tip+tick,Vector3(.005,.00032 if i%3!=0 else .00059,.00012),Color("bdc0a7"),PAINT,a)
		else:
			for i in [-1.,1.]:
				box(tip+Vector3.UP*.006+a.x*i*.001,Vector3(.00048,.0036,.00014),IVORY,PAINT,a*Basis(Vector3.BACK,i*.556))
	box(Vector3(.008,-.01,-.008),Vector3(.00035,.044,.00022),Color("414e5d"),PAINT,Basis(Vector3.UP,-.785))

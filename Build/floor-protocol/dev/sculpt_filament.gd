extends "res://dev/sculpt_airless.gd"
## No textures of organs: the old ceramic lampholder has grown knuckles,
## the wires branch into capillaries just beneath an opal light bulb.
const COPPER=Color("78362a")
const ENAMEL=Color("b9aa86")
const VEIN=Color("3a1623")

func braid():
	for i in 4:
		var path=PackedVector3Array()
		for j in 87:
			var t=j/86.
			var a=TAU*(4.71*t+i*.25)+.37*sin(15.*t)
			var r=.009+.019*pow(sin(3.*PI*t),8.)*(.5+.5*cos(i*4.+t*6.))
			path.append(Vector3(cos(a)*r,-t,sin(a)*r))
		sweep(path,.008 if i<2 else .005,[INK,COPPER,WOUND,ENAMEL][i],LASH)
	for i in 8:
		var h=Vector3.DOWN*(.09+i*.106)
		turn(h,[Vector2(.016,-.002),Vector2(.021,0),Vector2(.016,.008)],BRASS.darkened(.38),METAL,12)

func socket():
	turn(Vector3.ZERO,[Vector2(0,-.142),Vector2(.097,-.14),Vector2(.103,-.132),Vector2(.104,-.115),Vector2(.083,-.106),Vector2(.073,-.045),Vector2(.055,-.037),Vector2(.036,-.012),Vector2(.026,.016),Vector2(0,.016)],ENAMEL,GLAZE,36)
	for i in 5:
		var h=-.116+i*.017
		var r=.098 if i==0 else .091-.004*i
		turn(Vector3.UP*h,[Vector2(r-.014,-.005),Vector2(r,-.006),Vector2(r+.003,.002),Vector2(r-.014,.005)],BRASS.darkened(float(i%2)*.59),METAL,36)
	for i in 12:
		var basis=Basis(Vector3.UP,i*TAU/12.)
		var a=basis*Vector3(0,-.143,.084)
		egg(a,Vector3(.024,.031,.021),COPPER if i%2 else WET,LASH,basis,10)
		egg(a*1.11,Vector3(.016,.018,.017),BONE,SKIN,basis,10)
		var path=PackedVector3Array()
		for j in 14:
			var t=j/13.
			path.append(basis*Vector3(.012*sin(t*3.),.038-.158*t,.017+.079*sqrt(t)))
		sweep(path,.005,GUM,LASH,6)

# Local +Z is the outside of the knuckle, origin at the porcelain rim.
func tine():
	var a=Vector3.ZERO
	var b=Vector3(.012,-.081,.073)
	var c=Vector3(.009,-.169,.079)
	var d=Vector3(-.004,-.219,.043)
	for pair in [[a,b,.014],[b,c,.012],[c,d,.009]]:
		rod(pair[0],pair[1],pair[2],WAX,SKIN)
		egg(pair[0],Vector3.ONE*pair[2]*1.55,Color("7c5140"),SKIN)
		egg(pair[0]+Vector3.BACK*pair[2],Vector3.ONE*pair[2]*.71,BRASS,METAL)
	sweep(PackedVector3Array([a+Vector3.BACK*.013,b+Vector3.BACK*.013,c+Vector3.BACK*.011,d+Vector3.BACK*.006]),.004,VEIN,LASH,7)
	egg(d+Vector3(0,-.005,.002),Vector3(.012,.028,.006),ENAMEL,GLAZE,Basis(Vector3.RIGHT,.56))

func bulb_point(a: float,h: float) -> Vector3:
	var r=(.136+.013*cos(3.*a+h*1.71)+.003*cos(7.*a-h*4.))*(1.-.27*sin(h))*cos(h)
	return Vector3(cos(a)*r,sin(h)*.179+.009*cos(a*2.)*cos(h),sin(a)*r)

func opal():
	var grid=[]; var dyes=[]
	for j in 31:
		var row=[]; var tint=[]
		var h=lerpf(-1.569,1.569,j/30.)
		for i in 48:
			var a=TAU*i/48.
			row.append(bulb_point(a,h))
			var shade=smoothstep(.18,1.19,h)+.26*smoothstep(-.96,-1.32,h)+.115*cos(a*6.+h)
			tint.append(Color("ffe6c5").lerp(Color("95322a"),clampf(shade,0.,1.)))
		grid.append(row)
		dyes.append(tint)
	skin(grid,dyes,EYE)
	for i in 11:
		var start=TAU*(i+rng.randf_range(-.4,.4))/11.
		for j in 5:
			var path=PackedVector3Array()
			var begin=.1+j*.124
			var end=rng.randf_range(.76,.96) if j==0 else begin+rng.randf_range(.144,.29)
			var branch=(1. if j%2 else -1.)*rng.randf_range(.2,.48)
			for k in 28:
				var t=k/27.
				var along=lerpf(begin,end,t)
				var a=start+.12*sin(along*8.+i)+.048*sin(along*31.)
				if j: a+=t*branch+.03*sin(12.*t)
				path.append(bulb_point(a,1.53-3.02*along)*1.003)
			sweep(path,.0041 if j==0 else .0018,VEIN if (j+i)%2 else WOUND,LASH,6)

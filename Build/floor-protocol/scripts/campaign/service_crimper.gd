extends Node3D
## The loose cabinet tool and Zhou's grip use one articulated casting.
## +X runs from the handles to the cutting edges, with the pivot at zero.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const GRIP=Vector3(-.071,0,0)
const CUT=Vector3(.059,0,0)
const DIE=Vector3(.03,0,0)
const Bench=preload("res://scripts/campaign/bench_tools.gd")
const BLACK=Color("282327")
var arms=[]
var closure=-1.

func build():
	for sign_ in [-1,1]:
		var b=Cast.new()
		# The two forgings cross at the rivet. The notches behind the
		# ground teeth are the die for the new modular connector.
		var s=float(sign_)
		b.pose=Transform3D(Basis(Vector3.BACK,-.125*s),Vector3(0,0,s*.004))
		b.soft(Vector3(-.032,s*.003,0),Vector3(.069,.008,.017),.004,Color.WHITE,b.ZINC)
		b.pose=Transform3D(Basis(Vector3.BACK,-.052*s),Vector3(-.08,s*.015,0))
		# Match the orange dipped grips, collar and eyelet of the
		# pocket/first-person snips while each lever moves independently.
		b.casting(Vector3.ZERO,Vector3(.103,.021,.021),.01,b.ORANGE)
		b.casting(Vector3(.046,0,0),Vector3(.009,.027,.025),.0038,b.PAINT,Bench.STAIN)
		b.casting(Vector3(.041,0,0),Vector3(.004,.028,.026),.0018,b.PAINT,Bench.THREAD)
		b.casting(Vector3(-.005,0,0),Vector3(.069,.016,.022),.007,b.RUBBER)
		b.casting(Vector3(-.043,0,0),Vector3(.018,.022,.022),.008,b.PAINT,Bench.TAR)
		for i in 8:
			b.box(Vector3(.022-i*.0078,0,0),Vector3(.0024,.014,.023),Color("566869"),b.PAINT,Basis(Vector3.BACK,.29*s))
		for d in [-1.,1.]:
			var cap=Vector3(-.043,0,.011*d)
			b.rod(cap,cap+Vector3.BACK*.001*d,.004,Color.WHITE,b.COPPER,12)
			b.rod(cap,cap+Vector3.BACK*.0015*d,.0029,Bench.TAR,b.PAINT,10)
		b.pose=Transform3D.IDENTITY
		b.casting(Vector3(.012,-s*.007,s*.003),Vector3(.025,.014,.014),.005,b.ZINC)
		b.casting(Vector3(.035,-s*.012,0),Vector3(.038,.009,.016),.002,b.ZINC)
		b.casting(Vector3(.03,-s*.007,0),Vector3(.016,.004,.018),.001,b.RUBBER)
		b.casting(Vector3(.055,-s*.006,0),Vector3(.021,.011,.015),.004,b.ZINC)
		b.box(Vector3(.059,-s*.0015,0),Vector3(.013,.002,.013),Color("f5faff"),b.METAL)
		for i in range(4):
			b.box(Vector3(.05+i*.003,-s*.004,.0076),Vector3(.001,.007,.0006),BLACK)
		arms.append(b.attach(self,"DropForged"+str(sign_)))
	var pin=Cast.new()
	pin.turn(Vector3.ZERO,[Vector2(0,-.012),Vector2(.015,-.012),Vector2(.017,-.01),Vector2(.017,.01),Vector2(.015,.012),Vector2(0,.012)],Color.WHITE,pin.ZINC,24,Cast.FACE)
	for s in [-1.,1.]:
		pin.rod(Vector3(0,0,.012*s),Vector3(0,0,.014*s),.008,Color.WHITE,pin.RUBBER,14)
		pin.rod(Vector3(0,0,.014*s),Vector3(0,0,.015*s),.006,Color.WHITE,pin.COPPER,6)
	pin.attach(self,"Hinge")
	squeeze(1.)

func squeeze(amount: float):
	if is_equal_approx(amount,closure): return
	closure=amount
	arms[0].rotation.z=(1.-closure)*.146
	arms[1].rotation.z=-arms[0].rotation.z

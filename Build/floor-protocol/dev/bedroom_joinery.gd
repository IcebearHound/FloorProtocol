extends "res://scripts/campaign/residential_mesh.gd"
## Section through the rails in millimetres: depth off the plaster,
## height from the strike. Right-hand ends return into the reveals.
const BACK=Color("3f2b23")
const EDGE=Color("bf895c")
const COAT=Color("875839")
const OAK_SHOE=[
	[-3,-7,BACK],[19,-7,BACK],[23,2,COAT],[23,22,COAT],[21,25,EDGE],
	[17,25,BACK],[17,80,COAT],[15,82,EDGE],[15,89,BACK],[19,91,COAT],
	[19,96,EDGE],[17,99,COAT],[10,101,EDGE],[8,108,COAT],[-3,108,BACK]]
const WAIST=[
	[-4,-32,BACK],[11,-32,COAT],[14,-29,EDGE],[14,-24,COAT],[20,-17,BACK],
	[20,-14,EDGE],[24,-12,COAT],[26,-9,EDGE],[26,9,COAT],[23,13,EDGE],
	[16,15,COAT],[16,18,BACK],[18,20,EDGE],[18,23,COAT],[15,26,EDGE],[-3,26,BACK]]
const FLOOR_Y=3.796

func ribbon(length: float,section: Array,y: float,slope: float=0.):
	use(WOOD)
	for i in range(1,section.size()):
		var a=section[i-1]
		var b=section[i]
		var low=Vector3(0,y+a[1]*.001,a[0]*.001+slope*(y+a[1]*.001))
		var high=Vector3(0,y+b[1]*.001,b[0]*.001+slope*(y+b[1]*.001))
		var out=Vector3.RIGHT.cross(high-low).normalized()
		var u=Vector3.RIGHT*length
		var k=count
		point(low,out,b[2]); point(high,out,b[2])
		point(high+u,out,b[2]); point(low+u,out,b[2])
		tri(k,k+1,k+2); tri(k,k+2,k+3)
		# End grain is visible at several shortened door jambs.
		for side in [0,1]:
			var end=u*side
			var normal=Vector3.RIGHT*(2*side-1)
			k=count
			point(low+end,normal,BACK); point(high+end,normal,BACK)
			point(end+Vector3(0,high.y,slope*high.y-.004),normal,BACK)
			point(end+Vector3(0,low.y,slope*low.y-.004),normal,BACK)
			if side==1: tri(k,k+1,k+2); tri(k,k+2,k+3)
			else: tri(k,k+2,k+1); tri(k,k+3,k+2)

func run(x: float,z: float,dx: float,dz: float,landing:=false,slope:=0.,foot:=true,rail:=true):
	var u=Vector3(dx,0,dz)
	var along=u.normalized()
	pose=Transform3D(Basis(along,Vector3.UP,along.cross(Vector3.UP)),Vector3(x,FLOOR_Y,z))
	if foot: ribbon(u.length(),OAK_SHOE,0.,slope)
	if rail: ribbon(u.length(),WAIST,.753 if landing else .769,slope)

func west():
	# At the west window the plaster leans 35 mm inward per metre.
	run(-7.477,2.697,0,-4.526,false,.035)
	run(-7.432,-1.832,.247,0.)
	run(-6.116,-1.832,3.409,0.)
	run(-1.692,-1.832,.803,0.)
	run(-.907,-.643,-1.638,0.)
	run(-2.545,-.643,0,3.356)
	run(-2.544,2.713,-1.671,0.)
	run(-4.216,2.711,0,2.239)
	run(-4.214,4.951,-2.202,0.)
	run(-6.415,4.951,0,-2.239)
	run(-6.418,2.7128,-.238,0.)
	run(-6.656,2.7126,-.816,0.,false,0.,true,false)
	run(-6.656,2.7126,-.793,0.,false,.0029,false)

func north():
	run(-.392,7.289,0,-5.043)
	run(-.394,2.248,1.556,0.)
	run(2.214,2.249,.066,0.)
	run(2.277,2.248,0,.531)
	run(2.277,2.777,1.734,0.)
	run(4.007,2.777,0,4.512)
	run(4.009,7.288,-4.402,0.)

func south():
	# The south gable twists by almost 7 mm under the last section
	# of waist moulding. The foot of the same wall runs straight.
	run(-.722,-2.118,0,-4.626,false,0.,true,false)
	run(-.722,-2.118,0,-3.938,false,0.,false)
	run(-.722,-6.056,.0076,-.689,false,0.,false)
	run(-.723,-6.745,4.709,0.)
	run(3.986,-6.745,0,4.198)
	run(3.986,-2.547,-.489,0.)
	run(2.445,-2.547,-.041,0.)
	run(2.404,-2.552,-.127,0.)
	run(2.277,-2.552,0,.433)
	run(2.299,-2.119,-.208,0.)
	run(1.05,-2.119,-1.772,0.)

func passage():
	# The photograph covers the centre of this wall. The open stairwell
	# gets a handrail, not a second strip of wood spanning empty air.
	run(-2.395,2.084,0,-.311,true,0.,false)
	run(-2.395,.586,0,-1.084,true,0.,false)
	run(-2.395,-.498,1.501,0.,true,0.,false)
	run(-.722,-1.982,1.781,0.,true)
	run(2.278,-1.062,0,1.17,true)
	run(2.278,1.158,0,.935,true)
	run(1.184,2.089,-1.809,0.,true)
	run(-.791,2.087,-1.603,0.,true)

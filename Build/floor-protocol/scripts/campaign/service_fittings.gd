extends "res://scripts/campaign/prop_surface.gd"
## Small relief on the original story props. One indexed surface per type,
## in the authored pivots, so shelf, hand and inspection cannot drift apart.
static var meshes={}
const CHARCOAL=Color("20282a")
const IRON=Color("526064")
const STEEL=Color("899793")
const SILVER=Color("cfdbd5")
const RUBY=Color("aa3823")
const OCHRE=Color("fba846")

static func dress(key: String,model: Node3D):
	if key=="pliers":
		for part in ["Jaw1","Jaw-1","Grip1","Grip-1"]:
			model.get_node(part).free()
	if not meshes.has(key):
		var builder=new()
		match key:
			"pliers": builder.pliers()
			"power_tester": builder.tester()
			"bypass_module": builder.module_case()
			"door_wedge": builder.tread()
			"parts": builder.tin()
		meshes[key]=builder.finish()
	var relief=MeshInstance3D.new()
	relief.name="Detail"
	relief.mesh=meshes[key]
	model.add_child(relief)

func pliers():
	for side in [-1,1]:
		# Flat jaws, a darker inlaid face and twin ribbed sleeves.
		slab([Vector2(0,12),Vector2(16*side,3),Vector2(14*side,-27),Vector2(9*side,-75),Vector2(1*side,-77),Vector2(1*side,-25)],6,24,STEEL)
		strip(Vector2(11*side,-16),Vector2(6*side,-72),4,5.6,24.4,IRON)
		for i in 7:
			strip(Vector2(side,-71+4*i),Vector2(4*side,-71+4*i),1.3,5.5,24.6,CHARCOAL)
		strip(Vector2.ZERO,Vector2(side*19,54),16,7,23,IRON)
		slab([Vector2(side*7,28),Vector2(side*30,25),Vector2(side*32,32),Vector2(side*29,36),Vector2(side*42,104),Vector2(side*42,117),Vector2(side*36,122),Vector2(side*26,119),Vector2(side*12,48)],4,26,RUBY)
		strip(Vector2(side*18,42),Vector2(side*33,115),10,3.8,26.2,CHARCOAL)
		for i in 9:
			var point=Vector2(side*(20+i*1.5),50+i*7)
			strip(point-Vector2(6,-side),point+Vector2(6,-side),2,3.4,26.6,IRON)
		strip(Vector2(7*side,31),Vector2(31*side,28),4,3.4,26.6,OCHRE)
	disc(Vector2.ZERO,17,4,26,IRON)
	disc(Vector2.ZERO,13,3,27,STEEL)
	disc(Vector2.ZERO,7,2,28,CHARCOAL)
	disc(Vector2.ZERO,5.3,1.5,28.5,SILVER,6)
	strip(Vector2(-3,0),Vector2(3,0),1,1.3,28.7,IRON)

func tester():
	for x in [-57,57]:
		strip(Vector2(x,-102),Vector2(x,102),11,-3,84,CHARCOAL)
		for z in range(-8,79,9): strip(Vector2(x-7,z),Vector2(x+7,z),3,1,78,IRON)
	strip(Vector2(-47,-38),Vector2(47,-38),70,80,81,CHARCOAL)
	for x in [-23,0,23]:
		for z in [-52,-38,-24]:
			strip(Vector2(x-7,z),Vector2(x+7,z),2,84,85,Color("416151"))
		for at in [x-8,x+8]:
			strip(Vector2(at,-50),Vector2(at,-26),2,84,85,Color("506d5e"))
	var dial=Vector2(0,29)
	for i in 15:
		var dir=Vector2.UP.rotated((i-7)*.35)
		strip(dial+dir*28,dial+dir*35,2,80,81,CHARCOAL)
	strip(dial+Vector2(-11,15),dial+Vector2(11,-15),8,92,97,IRON)
	strip(dial+Vector2(8,-10),dial+Vector2(12,-15),3,96,98,SILVER)
	for x in [-35,35]:
		disc(Vector2(x,78),10,80,84,CHARCOAL)
		disc(Vector2(x,78),6,83,85,RUBY if x>0 else IRON)

func module_case():
	for x in [-55,55]:
		strip(Vector2(x,-79),Vector2(x,79),3,37,42,IRON)
		strip(Vector2(x,-84),Vector2(x,54),7,87,93,CHARCOAL)
		for z in [-76,47]: disc(Vector2(x,z),3,93,94,SILVER)
	for z in range(-66,19,10):
		strip(Vector2(-34,z),Vector2(34,z),5,89,91,CHARCOAL)
	for x in [-28,-16,-4]: strip(Vector2(x,29),Vector2(x+10,49),5,89,91,OCHRE)

func tread():
	for z in range(-44,68,8):
		var y=(z+70)*32./140.
		strip(Vector2(-22,z),Vector2(22,z),4,y-1,y+1.6,IRON if z<48 else OCHRE)

func tin():
	strip(Vector2(-80,0),Vector2(80,0),109,-19,3,IRON)
	for z in [-54,54]:
		strip(Vector2(-81,z),Vector2(81,z),4,-15,18,STEEL)
	for x in [-80,80,-20]:
		strip(Vector2(x,-54),Vector2(x,54),3,-15,18,STEEL)
	for z in [-35,-12,11,34]:
		strip(Vector2(0,z),Vector2(61,z),9,4,12,STEEL)
		disc(Vector2(0,z),9,2,16,SILVER,6)
		disc(Vector2(0,z),4,14,17,CHARCOAL,6)
		for x in range(41,61,3): strip(Vector2(x,z-5),Vector2(x,z+5),1.3,11,13,IRON)
	for z in [-23,22]:
		disc(Vector2(-49,z),20,3,15,CHARCOAL)
		disc(Vector2(-49,z),18,14,17,OCHRE if z<0 else STEEL,12)
		disc(Vector2(-49,z),9,16,18,CHARCOAL)

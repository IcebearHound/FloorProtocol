extends "res://scripts/campaign/casting_surface.gd"
## The glass faces are the indexed faces from the house. Removable corner
## shoes grip the arris in transit; they never enter the glazing bead.
const EDGE=Color("507f75")
const FOAM=Color("efe4c6")

func shoe(x: float,y: float):
	for side in [-1.,1.]:
		var center=Vector3(.16*x,.11*y,.0062*side)
		casting(center+Vector3(-.025*x,-.007*y,0),Vector3(.064,.023,.006),.005,RUBBER)
		casting(center+Vector3(-.007*x,-.024*y,0),Vector3(.023,.062,.006),.005,RUBBER)
		casting(center+Vector3(-.027*x,-.005*y,.0032*side),Vector3(.054,.011,.002),.005,ORANGE)
		for j in 4:
			rod(center+Vector3(-.012*x,-(.025+.006*j)*y,.0029*side),center+Vector3(.001*x,-(.024+.006*j)*y,.0029*side),.001,Color.WHITE,IRON,6)
	soft(Vector3(.163*x,.086*y,0),Vector3(.007,.06,.017),.003,Color.WHITE,RUBBER)
	soft(Vector3(.133*x,.113*y,0),Vector3(.062,.007,.017),.003,Color.WHITE,RUBBER)
	for i in [-1.,1.]:
		box(Vector3(.163*x,.069*y,.004*i),Vector3(.008,.012,.003),Color.WHITE,ORANGE)

func pack(root: Node3D,bounds: AABB):
	for x in [-1.,1.]:
		for y in [-1.,1.]: shoe(x,y)
		box(Vector3(.1598*x,0,0),Vector3(.0012,.214,.007),EDGE,GLAZE)
		box(Vector3(0,.1098*x,0),Vector3(.32,.0012,.007),EDGE,GLAZE)
	# Adhesive handling tab. The narrow arrow identifies the top edge.
	var strip=Vector3(-.067,.077,.0048)
	casting(strip,Vector3(.074,.038,.002),.002,PAINT,FOAM)
	for i in 15:
		box(strip+Vector3(-.031+.0024*i,-.011,.0014),Vector3(.00075+(i%3)*.00042,.008,.0006),INK)
	casting(strip+Vector3(.025,0,.0013),Vector3(.022,.032,.001),.002,ORANGE)
	for x in [-.004,.004]:
		box(strip+Vector3(.025+x,.005,.002),Vector3(.003,.013,.001),INK,PAINT,Basis(Vector3.BACK,signf(x)*.77))
	box(strip+Vector3(.025,-.001,.002),Vector3(.004,.022,.001),INK)
	var jig=attach(root,"TransitShoes")
	jig.scale=bounds.size/Vector3(.32,.22,.006)
	jig.position=bounds.get_center()
	var label=Label3D.new(); label.name="Bay"
	label.text="A02"; label.font_size=48; label.pixel_size=.00039
	label.modulate=INK; label.outline_size=0
	jig.add_child(label)
	label.position=strip+Vector3(-.015,.005,.002)

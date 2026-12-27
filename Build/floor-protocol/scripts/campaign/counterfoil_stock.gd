extends "res://scripts/campaign/residential_mesh.gd"
## Two physical leaves. Ink, edge wear and the dog-ear share one surface;
## variable text and the custody icons remain the station's own nodes.
const CARD=Color("dfdcc4")
const RULE=Color("7b9182")
const HALF=.0008
const CARBON=.0005

# Clockwise winding as seen from the printed (+Z) side.
func face(loop: Array,normal: Vector3,dye: Color):
	var start=count
	for v in loop: point(v,normal,dye)
	for i in range(1,loop.size()-1): tri(start,start+i,start+i+1)

func leaf(loop: Array,dye: Color):
	var normal=(loop[2]-loop[0]).cross(loop[1]-loop[0]).normalized()
	var back=[]
	for v in loop: back.push_front(v-normal*HALF*2.)
	face(loop,normal,dye)
	face(back,-normal,dye.darkened(.13))
	for i in loop.size():
		var a=loop[i-1]; var b=loop[i]
		var depth=normal*HALF*2.
		face([a,a-depth,b-depth,b],normal.cross(b-a).normalized(),dye.darkened(.32))

func build(size: Vector2,blue: Color):
	var x=size.x*.5; var y=size.y*.5
	# The carbon extends on the free edges; the two sheets are flush
	# at the grip so both rest on the very same finger.
	box(Vector3(-.004,-.0025,-HALF-CARBON*.5),Vector3(size.x+.008,size.y+.005,CARBON),Color("668399"))
	for i in 10:
		box(Vector3(-x-.004,.063-.014*i,-HALF+.00012),Vector3(.0028,.005,.00024),Color("344d5b"))
	box(Vector3(-.006,-y-.0024,-HALF+.00012),Vector3(.236,.0008,.00024),Color("b7bfd0"))
	var a=Vector3(-x,-y+.025,HALF)
	var b=Vector3(-x+.025,-y,HALF)
	leaf([a,Vector3(-x,y,HALF),Vector3(x,y,HALF),Vector3(x,-y,HALF),b],CARD)
	var curl=Vector3(-x+.0235,-y+.0235,.0092)
	var shade=Vector3.BACK*.00022
	face([a+shade,Vector3(-x+.026,-y+.026,HALF)+shade,b+shade],Vector3.BACK,Color("b7ae93"))
	leaf([a,curl,b],Color("f0e7c9"))
	box(Vector3(0,.05,.001),Vector3(.237,.035,.0007),blue)
	for side in [-1.,1.]: box(Vector3(.038*side,.003,.001),Vector3(.001,.041,.0006),RULE)
	for i in 17: box(Vector3(-.112+.014*i,-.027,.001),Vector3(.009,.0015,.0005),blue)

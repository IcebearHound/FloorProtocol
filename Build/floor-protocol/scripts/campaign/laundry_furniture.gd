extends "res://scripts/campaign/residential_mesh.gd"
## Replace only the non-interactive shelf blocks. Keep the washer lid mesh
## and its exact top plane: first the radio, then the treatment mat sits here.
const LOAD=preload("res://assets/fieldwork/inside_spin.png")
const POWDER=preload("res://assets/fieldwork/flock_powder.png")
const SCREEN=Basis(Vector3.RIGHT,PI*.5)
const PEWTER=Color("a5a495")
const LACQUER=Color("304744")
const ROSE=Color("9e4635")
const BISCUIT=Color("dec093")
const BLUE=Color("4a7184")

func build(room):
	drums(room)
	shelf(room)
	hamper()
	mount(room,"Domestic",1,10.)

func drums(room):
	var glass=SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hatch=Vector3(1.4906,1.198,.6581)
	room.sheet(glass,hatch,Vector3.RIGHT,Vector3.FORWARD,Vector2(.588,.588),Rect2(0,0,1,1),1.)
	# Retain the original square lid. A worn grab and two hinge pins sit
	# outboard of the sterile area, below the folded surface.
	for side in [-1,1]:
		box(hatch+Vector3(.295*side,0,0),Vector3(.005,.004,.587),PEWTER,METAL)
		box(hatch+Vector3(0,0,.295*side),Vector3(.591,.004,.005),PEWTER,METAL)
	for dx in [-.232,.232]:
		var hinge=hatch+Vector3(dx,-.003,-.31)
		rod(hinge-Vector3.RIGHT*.036,hinge+Vector3.RIGHT*.036,.009,PEWTER)
	box(hatch+Vector3(0,-.002,.308),Vector3(.256,.01,.034),INK)
	box(hatch+Vector3(0,.002,.319),Vector3(.24,.005,.009),PEWTER,METAL)
	var door=Vector3(.514,.59,.943)
	turn(door,[Vector2(.337,-.025),Vector2(.355,.004),Vector2(.355,.022),Vector2(.345,.027),Vector2(.318,.028)],INK,PAINT,48,SCREEN)
	turn(door,[Vector2(.347,.025),Vector2(.343,.04),Vector2(.327,.05),Vector2(.268,.055),Vector2(.254,.048),Vector2(.243,.013)],PEWTER,METAL,48,SCREEN)
	turn(door,[Vector2(.254,.04),Vector2(.228,.008),Vector2(.213,.002)],LACQUER,GLAZE,48,SCREEN)
	soft(door+Vector3(.293,0,.055),Vector3(.053,.034,.16),.018,INK,GLAZE,SCREEN)
	# Convex porthole; clamp the tint, not the incoming flashlight.
	const SECTIONS=48
	var start=room.offsets[glass]
	for i in SECTIONS:
		var angle=i*TAU/SECTIONS
		var n=Vector3(cos(angle),sin(angle),0)
		for j in 4:
			var t=float(j)/3.
			glass.set_uv(Vector2(.46,.52)+.43*t*Vector2(-n.x,-n.y))
			glass.set_normal((Vector3.BACK+n*t*.48).normalized())
			glass.set_color(Color.WHITE)
			glass.add_vertex(door+n*t*.24+Vector3.BACK*(.043-.036*t*t))
		for j in 3:
			var a=start+i*4+j
			var b=start+((i+1)%SECTIONS)*4+j
			for k in [a,b+1,a+1,a,b,b+1]: glass.add_index(k)
	var tint=room.finish(glass,"SightGlass",LOAD,.22,9.)
	tint.albedo_color=Color(1.92,1.56,1.91)
	tint.metallic_specular=.34

func shelf(room):
	var labels=SurfaceTool.new()
	labels.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 2:
		var at=Vector3(1.411-.213*i,1.636,2.771)
		var angle=-.081 if i else .024
		var face=Basis(Vector3.UP,angle)
		var pos=at+Vector3.UP*.137
		soft(pos,Vector3(.188,.274,.091),.004,BLUE if i==0 else BISCUIT,PAINT,face)
		room.sheet(labels,pos-face.z*.046,-face.x,Vector3.UP,Vector2(.186,.271),Rect2(i*.25+.002,0,.246,1),1.)
		box(pos+face*Vector3(0,.137,.018),Vector3(.163,.001,.014),IVORY,PAINT,face)
	for i in 3:
		var at=Vector3(1.63+i*.118,1.635,2.736+.04*(i%2))
		var color=IVORY if i!=1 else Color("f2d0bf")
		turn(at,[Vector2(.05,0),Vector2(.054,.005),Vector2(.054,.184),Vector2(.05,.205),Vector2(.021,.237),Vector2(.021,.244)],color,GLAZE,20)
		turn(at,[Vector2(.026,.236),Vector2(.026,.27),Vector2(.024,.273),Vector2(0,.273)],BLUE if i!=1 else ROSE,PAINT,16)
		for s in 10:
			var side=(s-4.5)*.174
			var n=Basis(Vector3.UP,side)
			var origin=at-n.z*.055+Vector3.UP*.109
			room.sheet(labels,origin,-n.x,Vector3.UP,Vector2(.00962,.149),Rect2(.503+.25*(i%2)+s*.0243,0,.0243,1),1.)
	room.finish(labels,"Soap",POWDER,.58,8.)
	for i in 3:
		var at=Vector3(.327+.196*i,1.63,2.761)
		roll(at)
		if i in [0,1]: roll(at+Vector3.UP*.148)
	for i in 4:
		var level=Vector3(.964,1.657+i*.059,2.753)
		var face=Basis(Vector3.UP,.12*sin(i*1.3))
		soft(level,Vector3(.23,.059,.196),.016,[IVORY,LACQUER,BISCUIT,IVORY][i],CLOTH,face,.015)
		for side in [-1,1]:
			soft(level+face.x*side*.074,Vector3(.007,.061,.197),.003,ROSE if i!=1 else IVORY,CLOTH,face)
	for i in 4:
		roll(Vector3(.225+.194*i,2.174,2.756))

func roll(at: Vector3):
	turn(at,[Vector2(.086,0),Vector2(.088,.004),Vector2(.088,.144),Vector2(.086,.147),Vector2(.024,.147),Vector2(.021,.14),Vector2(.021,0)],IVORY,CLOTH,18)
	turn(at,[Vector2(.021,.144),Vector2(.021,0)],BISCUIT,PAINT,16)
	box(at+Vector3(.036,.052,-.087),Vector3(.073,.106,.003),Color("c5b89c"),CLOTH)

func hamper():
	var base=Vector3(.534,0,2.535)
	soft(base+Vector3.UP*.423,Vector3(.738,.846,.699),.096,Color("807858"),CLOTH,Basis.IDENTITY,.023)
	for h in [.042,.723,.825]:
		soft(base+Vector3.UP*h,Vector3(.751,.041,.716),.085,Color("865c38"),WOOD)
	for dx in [-.24,.24]:
		box(base+Vector3(dx,.425,-.349),Vector3(.045,.783,.007),LACQUER,CLOTH)
		for sign_x in [-1,1]:
			box(base+Vector3(dx+.017*sign_x,.425,-.354),Vector3(.002,.773,.002),BISCUIT,CLOTH)
	soft(base+Vector3.UP*.86,Vector3(.754,.052,.719),.094,LACQUER,CLOTH,Basis.IDENTITY,.014)
	soft(base+Vector3.UP*.87,Vector3(.761,.012,.725),.094,BISCUIT,WOOD)
	for i in [-1,1]:
		var x=i*.081
		box(base+Vector3(x,.68,-.352),Vector3(.034,.084,.01),Color("663f26"))
		rod(base+Vector3(x,.666,-.351),base+Vector3(x,.666,-.361),.007,BRASS)
		rod(base+Vector3(x,.704,-.354),base+Vector3(x,.704,-.405),.012,BRASS)
	rod(base+Vector3(-.086,.704,-.406),base+Vector3(.086,.704,-.406),.016,Color("613a27"),WOOD)
	for i in 2:
		soft(base+Vector3(-.105,.909+.055*i,.027),Vector3(.441,.055,.302),.02,IVORY if i==1 else BLUE,CLOTH,Basis(Vector3.UP,.27-i*.16),.017)

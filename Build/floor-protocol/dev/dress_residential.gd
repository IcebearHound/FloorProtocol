extends RefCounted
## Authored domestic fittings, service routes and grounded exterior details.
var b
var m
func build(builder):
	b=builder; m=b.mats
	var tile=ShaderMaterial.new(); tile.shader=load("res://assets/materials/residential_tile.gdshader")
	tile.set_shader_parameter("detail_map",load("res://assets/library/residential_surfaces/T_Concrete_BaseColor.png"))
	# Bathroom: tiled wet walls, with the original observation opening unobstructed.
	for x in [2.11,7.89]:
		b.box(Vector3(x,.71,-5),Vector3(.035,1.42,5.8),tile,false)
		b.box(Vector3(x,1.43,-5),Vector3(.055,.04,5.8),m.trim,false)
	b.box(Vector3(5,.71,-7.89),Vector3(5.8,1.42,.035),tile,false)
	for item in [[3.3,2.4],[6.8,2.1]]:
		b.box(Vector3(item[0],.71,-2.11),Vector3(item[1],1.42,.035),tile,false)
	# Kitchen splashback and a continuous run of worktops.
	b.box(Vector3(.4,1.2,-7.89),Vector3(2.8,.55,.035),tile,false)
	b.box(Vector3(1.89,1.2,-5.65),Vector3(.035,.55,3.5),tile,false)
	for z in [-5.43,-3.94]:
		b.furniture("Structure_Kitchen_Cabinet_Base_Full",Vector3(1.45,0,z),.86,1,-PI/2)
	b.furniture("Structure_Kitchen_Cabinet_Base_Full",Vector3(-.24,0,-7.45),.86)
	b.furniture("Structure_Kitchen_Cabinet_Base_Full",Vector3(1.24,0,-7.45),.86)
	b.furniture("Structure_Kitchen_Cabinet_Wall_Full",Vector3(-.1,1.65,-7.72),.65)
	b.furniture("Structure_Kitchen_Cabinet_Wall_Full",Vector3(1.1,1.65,-7.72),.65)
	# Pantry is physically indicated on the cabinet reached by its existing target.
	b.box(Vector3(1.12,.52,-4.55),Vector3(.025,.13,.38),m.paper,false)
	b.sign_text("口粮 / 应急物资",Vector3(1.10,.52,-4.55),-PI/2,13)
	b.prop("office/mug",Vector3(.05,.88,-7.22),.1,-1,0,false)
	b.prop("office/glass",Vector3(.18,.88,-7.25),.12,-1,0,false)
	# Wall fixtures sit against the wall instead of floating text-only markers.
	b.box(Vector3(7.79,1.51,3.7),Vector3(.07,.72,.56),m.trim,false)
	b.box(Vector3(7.74,1.51,3.7),Vector3(.012,.66,.50),m.paper,false)
	b.box(Vector3(-1.65,2.3,6.12),Vector3(.92,.23,.035),m.black,false)
	# Lower green paint belongs to the common corridor.
	for item in [[-4.275,7.45],[4.275,7.45]]:
		b.box(Vector3(item[0],.65,6.105),Vector3(item[1],1.3,.025),m.paint,false)
		b.box(Vector3(item[0],1.31,6.12),Vector3(item[1],.045,.04),m.trim,false)
	var cursor=-7.9
	for x in [-6.5,-4,-1.5,1,3.5,8.45]:
		var end=minf(x-.59,7.9)
		if end>cursor:
			b.box(Vector3((cursor+end)*.5,.65,9.89),Vector3(end-cursor,1.3,.03),m.paint,false)
			b.box(Vector3((cursor+end)*.5,1.31,9.87),Vector3(end-cursor,.045,.04),m.trim,false)
		cursor=x+.59
	for x in [-6.5,-4,-1.5,1,3.5]:
		b.box(Vector3(x,.008,9.15),Vector3(.82,.016,.42),m.rug,false)
		b.box(Vector3(x+.72,1.24,9.77),Vector3(.11,.17,.045),m.paper,false)
	# Room details use the existing library meshes with physically grounded tops.
	b.furniture("Prop_Living_Room_Side_Table",Vector3(-6.85,0,2.7),.6,1)
	b.prop("residential/circular_desklamp",Vector3(-6.85,.61,2.7),.35,1,0,false)
	b.prop("residential/books",Vector3(-6.85,.61,2.85),.25,-1,0,false)
	b.furniture("Prop_Bedroom_Dresser_Double",Vector3(-3.5,0,-6),.85,1,-PI/2)
	b.furniture("Prop_Curtains_Double",Vector3(-7.75,1.05,1),1.9,1,PI/2,false)
	# Framed cork-board, switch plates and conduits establish actual service fittings.
	for pos in [Vector3(-.8,1.3,5.88),Vector3(4.25,1.3,-1.89),Vector3(-1.3,1.3,-1.89)]:
		b.box(pos,Vector3(.085,.13,.015),m.paper,false)
		b.box(pos+Vector3(0,0,-.01),Vector3(.032,.055,.014),m.trim,false)
	b.box(Vector3(-6.3,1.65,5.88),Vector3(1.25,.82,.06),m.wood,false)
	b.box(Vector3(-6.3,1.65,5.84),Vector3(1.13,.70,.016),m.rug,false)
	b.sign_text("松安住户公约\n记下号码 · 先回拨再开门\n\n值守台  032—304",Vector3(-6.3,1.64,5.82),PI,19)

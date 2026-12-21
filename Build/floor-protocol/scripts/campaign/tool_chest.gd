extends "res://scripts/campaign/casting_surface.gd"
## Hammered red side plates over the actual tool chest. The drawer
## nodes retain their original hinges, collision and saved positions.
const RED=Color("b43d2d")
const DARK=Color("772923")
const CARBON=Color("343736")
const META=Color("afb6b5")
const TRIM=Color("deb968")
const LIP=.2105

static func fit(rig: Node3D,visual: Node3D,layer: int):
	if not rig or rig.drawers.size()!=3 or rig.has_node("SidePressings"): return
	var b=load("res://scripts/campaign/tool_chest.gd").new()
	var home=visual.get_parent().get_node("HouseA")
	var deck=preload("res://scripts/campaign/garden_rack.gd").DECK
	var low=rig.to_local(home.to_global(Vector3.UP*deck)).y
	b.carcass(rig.size,low)
	b.mount(rig,"SidePressings",layer)
	visual.get_node("Tool_Cabinet").hide()
	for i in 3:
		var slide=rig.drawers[i]
		var panel=load("res://scripts/campaign/tool_chest.gd").new()
		panel.pull(rig.size,i,low)
		var rest=Transform3D(slide.node.transform.basis,slide.rest)
		# Model against the closed face; the original cut has its own
		# authoring origin and comes out by the same distance as its file.
		var face=panel.mount(slide.node,"TicketRail",layer)
		face.transform=rest.affine_inverse()

func carcass(s: Vector3,low: float):
	var h=s.y; var w=s.x; var d=s.z
	for side in [-1,1]:
		var leg=side*(w*.5-.026)
		soft(Vector3(leg,(low+h-.036)*.5,-d*.5),Vector3(.052,h-low-.062,d),.014,RED,GLAZE)
		for z in [-d+.075,-.061]:
			soft(Vector3(leg-side*.042,low+.014,z),Vector3(.117,.028,.116),.008,Color.WHITE,RUBBER)
		for z in [-d+.041,-.044]:
			box(Vector3(leg+side*.026,(low+h-.068)*.5,z),Vector3(.006,h-low-.169,.045),DARK,GLAZE)
		for y in [low+.063,h-.103]: stud(Vector3(leg,y,0),.81)
	casting(Vector3(0,low+.022,-d*.5),Vector3(w-.05,.026,d-.014),.009,GLAZE,DARK)
	casting(Vector3(0,h-.074,-d*.5),Vector3(w-.058,.073,d-.014),.016,GLAZE,DARK)
	soft(Vector3(0,h-.027,-d*.5),Vector3(w,.054,d),.021,RED,GLAZE)
	soft(Vector3(0,h+.003,-d*.5),Vector3(w-.039,.009,d-.047),.013,Color.WHITE,RUBBER)
	for i in 15:
		box(Vector3(0,h+.008,-.064-.026*i),Vector3(w-.098,.004,.003),CARBON)
	# The release cylinder and the slots along the kick plate stay on the frame.
	turn(Vector3(w*.37,h-.071,-.01),[Vector2(.02,0),Vector2(.017,.025),Vector2(0,.025)],TRIM,METAL,20,FACE)
	box(Vector3(w*.37,h-.071,.016),Vector3(.004,.023,.002),INK)
	for i in 13: box(Vector3(-.305+.051*i,low+.02,-.005),Vector3(.034,.009,.006),INK)
	for i in range(1,4):
		box(Vector3(0,h*(.1+.83*i/3.),-.212),Vector3(w-.063,.014,.411),CARBON)

func pull(s: Vector3,index: int,low: float):
	var h=s.y*.83/3.-.012; var w=s.x-.067
	var y=s.y*(.1+.83*(index+.5)/3.)
	var trim=low+.037-y+h*.5 if index==0 else 0.
	casting(Vector3(0,y+.5*trim,.001),Vector3(w,h-trim,.021),.012,GLAZE,RED)
	casting(Vector3(0,y-.035+.5*trim,.011),Vector3(w-.057,h-.114-trim,.011),.026,GLAZE,DARK)
	casting(Vector3(0,y-.035+.5*trim,.015),Vector3(w-.079,h-.136-trim,.013),.022,GLAZE,RED)
	# Full-width folded channel, shadow behind the grip and the silver return.
	casting(Vector3(0,y+.126,.016),Vector3(w-.026,.087,.017),.01,RUBBER)
	for side in [-1,1]:
		soft(Vector3(side*(w*.5-.049),y+.139,.038),Vector3(.049,.048,.054),.008,META,METAL)
		stud(Vector3(side*(w*.5-.049),y+.14,.064),.87)
	soft(Vector3(0,y+.154,.042),Vector3(w-.089,.014,.058),.006,META,METAL)
	soft(Vector3(0,y+.137,.064),Vector3(w-.116,.039,.016),.006,Color.WHITE,ZINC)
	box(Vector3(0,y+.15,.073),Vector3(w-.137,.002,.003),LIGHT)
	# Riveted pull tickets. Bottom drawer carries the same blue as the file.
	var at=Vector3(-.292,y+.011,.024)
	box(at,Vector3(.201,.075,.008),TRIM,METAL)
	box(at+Vector3.BACK*.006,Vector3(.158,.056,.006),IVORY)
	for i in 2:
		stud(at+Vector3(.091*(1 if i else -1),0,.004),.48)
		box(at+Vector3(.021,.012-.017*i,.01),Vector3(.082 if i==0 else .059,.004,.001),INK)
	box(at+Vector3(-.046,0,.01),Vector3(.04,.041,.002),[Color("1c5179"),DARK,TRIM][index])
	if index!=0: return
	# 7 mm of felt below the binder. The physical file's rear cover is
	# centred at .214 and is .007 thick.
	soft(Vector3(0,LIP-.014,-.212),Vector3(.842,.025,.392),.015,DARK,GLAZE)
	soft(Vector3(0,LIP-.0035,-.213),Vector3(.81,.007,.375),.018,Color("34453e"),CLOTH)
	for side in [-1,1]:
		box(Vector3(.17*side,.234,-.207),Vector3(.012,.06,.352),META,METAL)
		box(Vector3(.427*side,.262,-.212),Vector3(.017,.144,.391),RED,GLAZE)
		box(Vector3(.431*side,.323,-.207),Vector3(.012,.009,.382),Color.WHITE,ZINC)
	for i in 5:
		var x=.219+i*.036
		var at2=Vector3(x,LIP,-.169)
		turn(at2,[Vector2(.013,0),Vector2(.014,.028+i*.002),Vector2(.009,.034+i*.002),Vector2(.007,.034+i*.002),Vector2(.007,.018)],META,METAL,12)
		box(Vector3(x,LIP+.009,-.278),Vector3(.019,.017,.105-.008*i),META,METAL)
	for i in 3:
		var a=Vector3(-.22-.067*i,LIP,-.289)
		turn(a,[Vector2(.028,0),Vector2(.028,.028),Vector2(.012,.028),Vector2(.012,0)],Color.WHITE,ZINC,22)
	for i in 2: rod(Vector3(-.37,LIP+.007,-.105-i*.021),Vector3(-.193,LIP+.007,-.114-i*.021),.006,TRIM,WOOD,6)

# Folded cloth on the binder and a real sprung spine over the plan;
# keep FolderFront, tab, pickup volume and animation in the same frame.
static func bind_folder(folder: Node3D,front: MeshInstance3D):
	var b=load("res://scripts/campaign/tool_chest.gd").new()
	b.soft(Vector3(-.108,.145,.011),Vector3(.016,.288,.025),.007,Color("346798"),CLOTH)
	b.box(Vector3(-.102,.006,.005),Vector3(.017,.007,.016),TRIM,METAL)
	for row in 3:
		var at=Vector3(-.093,.047+row*.093,.022)
		b.rod(at-Vector3.UP*.011,at+Vector3.UP*.011,.006,Color.WHITE,COPPER)
		for side in [-1,1]:
			var end=at+Vector3.UP*(.01*side)
			b.tube([end,end+Vector3(0,0,.008),end+Vector3(-.018,0,.009),end+Vector3(-.027,0,-.004),end+Vector3(-.024,0,-.018)],.0019,META)
	for i in 2:
		var tab=Vector3(.105,.226-.039*i,.006)
		b.box(tab,Vector3(.039,.032,.001),TRIM if i else Color("9cbdb3"))
	for row in 4:
		b.box(Vector3(.009,.15+.001*row,.005+.001*row),Vector3(.2+.0015*row,.256+.004*row,.0008),Color("f2e3c8") if row%2 else Color("cbbfa4"))
	b.mount(folder,"Fold",1,0)
	var cloth=b.surface(CLOTH)
	cloth.albedo_color*=Color("1f5991")
	front.material_override=cloth
	folder.get_node("FolderBack").material_override=cloth

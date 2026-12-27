extends "res://scripts/campaign/apartment_print.gd"
## Common room of A01. Keep the directory in its authored sign holder and
## hang all the shallow fittings above the existing walking surface.
const Type=preload("res://scripts/campaign/apartment_joinery.gd")
const WALNUT=Color("8b573a")
const HONEY=Color("ad8056")
const MILK=Color("f2e4c8")
const TEAL=Color("203f3a")
const OXBLOOD=Color("98362a")
const STOCK=Rect2(.15,.034,.807,.689)

static func vestibule(block: Node3D):
	var b=new()
	b.soft(Vector3(6.08,.026,12.474),Vector3(2.34,.011,1.22),.049,Color.WHITE,RUBBER)
	b.soft(Vector3(6.08,.033,12.474),Vector3(2.295,.009,1.181),.031,Color("8b6a48"),CLOTH)
	for s in [-1.,1.]:
		for i in 3:
			b.box(Vector3(6.08+s*(.914+.057*i),.038,12.474),
				Vector3(.031 if i==1 else .016,.002,1.171),Color("493932"),CLOTH)
	for j in 26:
		b.box(Vector3(6.08,.0382,11.923+.044*j),Vector3(2.25,.002,.013),Color("ad8962"),CLOTH)
	b.mount(block,"CoirRunner",1,24.)
	# The July cover is pinned to the board. June is still on the
	# left seat, with a strip of red paper marking the reader's place.
	var issue=new()
	var turn=Basis(Vector3.UP,-.327)
	var at=Vector3(8.169,.466,9.788)
	issue.box(at-Vector3.UP*.005,Vector3(.223,.002,.297),TEAL,PAINT,turn)
	issue.box(at,Vector3(.217,.009,.293),MILK,PAINT,turn)
	issue.box(at-turn.x*.109,Vector3(.005,.011,.296),TEAL,PAINT,turn)
	issue.box(at+turn*Vector3(.043,0,.163),Vector3(.024,.001,.045),OXBLOOD,PAINT,turn)
	issue.panel(at+Vector3.UP*.006,Vector2(.223,.297),STAMP,turn*FACE.inverse(),Rect2(.004,.005,.493,.99))
	issue.mount(block,"JuneIssue",1,9.)
	for n in block.get_node("Floor1").get_children():
		if n.has_meta("architectural_sign") and n.get_node("Lettering").text.begins_with("楼层索引"):
			var cabinet=new()
			cabinet.directory(n)
			cabinet.mount(n,"Cabinet",1,32.)
			break

func directory(holder: Node3D):
	# Different weight and colour for the house numbers and each legend.
	# The old directory was one centred paragraph behind a street icon.
	var title=holder.get_node("Lettering")
	Type.typeset(title,Type.BRUSH,.232,MILK)
	title.position=Vector3(0,.64,.129)
	title.text="楼层索引"
	casting(Vector3(0,0,.025),Vector3(1.881,1.931,.144),.026,WOOD,WALNUT)
	casting(Vector3(0,0,.098),Vector3(1.812,1.858,.02),.017,IRON)
	casting(Vector3(0,.639,.112),Vector3(1.688,.393,.021),.021,JADE)
	for s in [-1.,1.]:
		box(Vector3(s*.604,.638,.125),Vector3(.162,.011,.004),MILK)
		box(Vector3(0,s*.895,.112),Vector3(1.794,.076,.058),HONEY,WOOD)
		box(Vector3(s*.867,0,.112),Vector3(.062,1.751,.058),HONEY,WOOD)
		box(Vector3(s*.829,0,.137),Vector3(.014,1.708,.018),LIGHT,COPPER)
		for y in [-.89,.89]: stud(Vector3(s*.867,y,.144),.891)
		casting(Vector3(-.866,.522*s,.149),Vector3(.101,.088,.013),.012,COPPER)
		rod(Vector3(-.879,.519*s-.058,.156),Vector3(-.879,.519*s+.058,.156),.013,LIGHT,COPPER,12)
		for dy in [-.025,.025]: stud(Vector3(-.836,.522*s+dy,.156),.57)
	rod(Vector3(.867,-.029,.147),Vector3(.867,-.029,.179),.039,LIGHT,COPPER,18)
	box(Vector3(.867,-.029,.18),Vector3(.008,.047,.002),SHADE,RUBBER)
	for j in 3:
		var y=.285-j*.313
		casting(Vector3(0,y,.109),Vector3(1.638,.295,.045),.013,GLAZE,MILK)
		box(Vector3(-.239,y,.132),Vector3(.011,.211,.003),TEAL)
		Type.print_on(holder,["一 层","二 层","三至七层"][j],Vector3(-.536,y,.137),.113 if j==2 else .156,
			TEAL,Type.SANS,21.)
		Type.print_on(holder,["101 — 104","201 — 204","预留楼层"][j],Vector3(.279,y,.137),.141 if j==2 else .208,
			TEAL,Type.SANS if j==2 else Type.TYPE,21.)
	Type.print_on(holder,"电梯 · 楼梯",Vector3(-.295,-.666,.126),.111,MILK,Type.SANS)
	Type.print_on(holder,"饮水点",Vector3(.403,-.666,.126),.111,MILK,Type.SANS)
	for s in [-1.,1.]:
		var p=Vector3(.702*s,-.666,.116)
		for dy in [-1.,1.]:
			box(p+Vector3(0,.034*dy,0),Vector3(.117,.024,.008),MILK,PAINT,Basis(Vector3.BACK,-.688*s*dy))
		box(p-Vector3.RIGHT*s*.018,Vector3(.116,.024,.009),MILK)

static func notices(block: Node3D):
	var b=new()
	var board=Node3D.new()
	board.name="NoticeBoard"
	board.position=Vector3(6.963,1.918,9.031)
	block.add_child(board)
	b.cork(board)
	b.mount(board,"Pinboard",1,24.)
	# A single twin flex feeds the bracket between the two cases.
	var lamp=preload("res://scripts/campaign/swallow_landing.gd").new()
	var at=Vector3(-1.246,3.142-board.position.y,.416)
	for dx in [-.011,.011]:
		lamp.rod(Vector3(at.x+dx,at.y,.012),Vector3(at.x+dx,1.855,.012),.008,Color("736755"),PAINT,8)
	for y in [1.44,1.79]: lamp.casting(Vector3(at.x,y,.014),Vector3(.083,.035,.022),.006,IRON)
	lamp.opal(board,at,.004)
	lamp.mount(board,"ReadingLight",1,20.)

func cork(board: Node3D):
	box(Vector3(0,0,.038),Vector3(2.114,1.251,.081),WALNUT,WOOD)
	box(Vector3(0,0,.078),Vector3(2.012,1.138,.027),Color("385348"),CLOTH)
	for s in [-1.,1.]:
		box(Vector3(0,s*.592,.092),Vector3(2.122,.07,.061),HONEY,WOOD)
		box(Vector3(s*1.026,0,.092),Vector3(.067,1.123,.061),HONEY,WOOD)
		for y in [-.593,.593]: stud(Vector3(s*1.027,y,.123),.898)
	# Curl and fade of old pin-ups, with just two legible printed pieces
	# from the shops and local print runs that really exist in the game.
	for scrap in [[-.506,-.098,-.122],[.595,-.059,.114]]:
		panel(Vector3(scrap[0],scrap[1],.093),Vector2(.563,.767),LABEL,Basis(Vector3.BACK,scrap[2]),STOCK,Color("b2a491"))
	panel(Vector3(-.643,.044,.095),Vector2(.511,.773),FLYER,Basis(Vector3.BACK,.053),Rect2(.673,.009,.318,.482))
	panel(Vector3(.628,.121,.096),Vector2(.527,.701),STAMP,Basis(Vector3.BACK,-.068),Rect2(.502,.008,.493,.983))
	var note=Basis(Vector3.BACK,-.022)
	var p=Vector3(-.051,-.015,.101)
	panel(p,Vector2(.636,.896),LABEL,note,Rect2(.14,.074,.843,.678))
	var heading=Type.print_on(board,"通　知",p+note*Vector3(0,.278,.004),.087,OXBLOOD,Type.BRUSH)
	heading.basis=note
	var copy=Type.print_on(board,"各位住户：\n　请把自行车停在院内，\n别堵住楼梯口。",p+note*Vector3(-.265,-.018,.004),.051,INK,Type.SANS)
	copy.basis=note; copy.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT; copy.line_spacing=27.
	var signature=Type.print_on(board,"槐荫公寓管理处",p+note*Vector3(.085,-.29,.004),.047,INK,Type.BRUSH)
	signature.basis=note
	box(p+note*Vector3(0,.17,.002),Vector3(.549,.006,.001),OXBLOOD,PAINT,note)
	for tack in [Vector2(-.66,.414),Vector2(.452,.457),Vector2(.825,.439),Vector2(-.289,.395),Vector2(.198,.392),Vector2(.724,-.384),Vector2(-.307,-.393)]:
		var pin=Vector3(tack.x,tack.y,.104)
		rod(pin,pin+Vector3.BACK*.012,.015,OXBLOOD if pin.x<.6 else MILK,GLAZE,12)
	# The ledge is just wide enough for a pencil.
	box(Vector3(0,-.629,.106),Vector3(2.133,.027,.213),WALNUT,WOOD)
	rod(Vector3(.202,-.609,.139),Vector3(.409,-.609,.173),.006,Color("ba6127"),PAINT,6)

static func post(block: Node3D):
	var b=new()
	b.casting(Vector3(0,0,-.112),Vector3(2.024,.841,.259),.027,IRON)
	b.soft(Vector3(0,.43,-.098),Vector3(2.091,.038,.34),.029,LIGHT,JADE)
	b.rod(Vector3(-1.026,.409,.064),Vector3(1.026,.409,.064),.011,SHADE,ZINC)
	for s in [-1.,1.]:
		b.casting(Vector3(s*.991,0,.021),Vector3(.044,.853,.028),.008,JADE)
		for y in [-.346,.346]: b.stud(Vector3(s*.991,y,.035))
	for col in 4:
		for row in 2: b.flap(col,row)
	var bank=b.mount(block,"PostBoxes",1,21.)
	bank.position=Vector3(3.02,1.24,13.04)
	bank.rotation.y=PI
	for col in 4:
		for row in 2:
			var id=(row+1)*100+col+1
			var tag=Type.print_on(bank,str(id),Vector3((col-1.5)*.48-.036,(row-.5)*.38-.073,.077),.072,TEAL,Type.TYPE,9.)
			tag.name="Room"+str(id)

func flap(col: int,row: int):
	var p=Vector3((col-1.5)*.48,(row-.5)*.38,.026)
	var dye=[Color("fff7e0"),Color("c6c9bf"),Color("d5e5dd")][(col*2+row)%3]
	casting(p,Vector3(.464,.359,.032),.015,JADE,dye)
	for y in [-.097,.103]:
		var pin=p+Vector3(-.219,y,.017)
		rod(pin-Vector3.UP*.039,pin+Vector3.UP*.039,.009,SHADE,ZINC,10)
	var slot=p+Vector3(0,.061,.019)
	casting(slot,Vector3(.361,.071,.012),.018,IRON)
	casting(slot+Vector3.BACK*.006,Vector3(.332,.048,.009),.015,RUBBER)
	box(slot+Vector3(0,.033,.023),Vector3(.359,.011,.061),Color.WHITE,JADE,Basis(Vector3.RIGHT,.275))
	rod(slot+Vector3(-.178,.024,.05),slot+Vector3(.178,.024,.05),.006,LIGHT,ZINC,8)
	var card=p+Vector3(-.036,-.073,.024)
	casting(card,Vector3(.231,.114,.024),.011,COPPER)
	casting(card+Vector3.BACK*.012,Vector3(.175,.093,.006),.007,IRON)
	panel(card+Vector3.BACK*.017,Vector2(.162,.077),LABEL,Basis.IDENTITY,Rect2(.204,.393,.441,.238))
	for s in [-1.,1.]: stud(card+Vector3(s*.101,0,.013),.481)
	var lock=p+Vector3(.159,-.075,.022)
	turn(lock,[Vector2(.034,0),Vector2(.034,.005),Vector2(.028,.011),Vector2(.023,.012),
		Vector2(.023,.016),Vector2(.018,.018),Vector2(0,.018)],LIGHT,COPPER,16,FACE)
	box(lock+Vector3.BACK*.019,Vector3(.006,.022,.002),SHADE,RUBBER,Basis(Vector3.BACK,.25*col))
	if (row==0 and col==0) or (row==1 and col==2):
		var paper=Basis(Vector3.RIGHT,-.82)*Basis(Vector3.BACK,.08 if row==0 else -.14)
		var where=slot+Vector3(.023 if row==0 else -.032,-.024,.033)
		panel(where,Vector2(.213,.107 if row==0 else .094),LABEL,paper,Rect2(.345,.421,.651,.575))

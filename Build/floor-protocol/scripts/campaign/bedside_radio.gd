extends "res://scripts/campaign/river_imprint.gd"
## Room scale in metres. The clock uses the same HUD minute and the same
## bedroom power feed; the snooze key never creates a phantom use target.
const FACE=Basis(Vector3.RIGHT,PI*.5)
const OXIDE=Color("952c1c")
const BAKELITE=Color("302d28")
const DEEP=Color("170f10")
const HONEY=Color("aa7344")
const MOSS=Color("476764")

func radio(flat: bool):
	var ledge=MOSS if flat else HONEY
	soft(Vector3(0,.071,0),Vector3(.265,.123,.144),.022,ledge,PAINT if flat else WOOD,Basis.IDENTITY,.014)
	soft(Vector3(0,.071,.064),Vector3(.257,.025,.114),.018,BAKELITE,PAINT,FACE)
	soft(Vector3(0,.071,.076),Vector3(.237,.005,.098),.015,BRASS,METAL,FACE)
	soft(Vector3(0,.071,.079),Vector3(.232,.006,.093),.014,DEEP,GLAZE,FACE)
	# Tuning ticks, two recessed speaker rows and a worn ivory snooze key.
	for i in 21:
		box(Vector3((i-10)*.0092,.034,.0826),Vector3(.001,.004 if i%5 else .007,.001),BRASS,METAL)
	for z in [-.052,-.042,-.032]:
		for j in 10:
			box(Vector3((j-4.5)*.014,.133,z),Vector3(.009,.0015,.003),BAKELITE)
	soft(Vector3(-.014,.135,.022),Vector3(.111,.014,.03),.008,BAKELITE)
	soft(Vector3(-.014,.144,.022),Vector3(.103,.01,.027),.006,IVORY)
	for j in 3:
		var key=Vector3(-.038+j*.022,.149,.022)
		box(key,Vector3(.016,.001,.0025),HONEY)
	for side in [-1,1]:
		for z in [-1,1]:
			var at=Vector3(side*.094,0,z*.046)
			rod(at,at+Vector3.UP*.014,.012,BAKELITE,PAINT)
		var knob=Vector3(.095*side,.13,.022)
		turn(knob,[Vector2(.015,0),Vector2(.015,.006),Vector2(.013,.007),Vector2(.013,.018),Vector2(.011,.02),Vector2(0,.02)],BRASS,METAL)
		box(knob+Vector3.UP*.0205,Vector3(.002,.001,.012),OXIDE,PAINT,Basis(Vector3.UP,.54*side))
		for i in 13:
			box(Vector3(.1326*side,.048+.0045*i,-.015),Vector3(.0012,.002,.046),BAKELITE)

static func set_on_table(face: Node3D,body: MeshInstance3D,layer: int,flat: bool):
	# Measure the footprint rather than treating the export pivot as a foot.
	var bounds=face.get_parent().global_transform.affine_inverse()*body.global_transform*body.mesh.get_aabb()
	face.position=bounds.get_center()
	face.position.y=bounds.position.y
	var normal=face.basis.z; normal.y=0; normal=normal.normalized()
	face.basis=Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
	var b=new()
	b.radio(flat)
	b.mount(face,"SleepTimer",layer,15.)
	body.hide()

func edition(tint: Color,pages: float,number: int):
	var bone=Color("f4d8ae")
	var silk=tint.lightened(.12)
	for i in 2:
		soft(Vector3(0,.002+pages*i,0),Vector3(.209,.004,.264),.007,tint,CLOTH)
	var spine=Vector3(-.101,.002+.5*pages,0)
	soft(spine,Vector3(.013,pages+.005,.264),.005,tint,CLOTH)
	box(spine+Vector3(.01,0,0),Vector3(.003,pages+.006,.259),silk)
	for i in 6:
		var k=.002+pages*(i+.5)/6.
		var size=.256+(i%3)*.0012
		box(Vector3(.001,k,0),Vector3(.199,pages/6.,size),bone.darkened(.027*(i%3)))
	for z in [-.104,-.092,.092,.104]:
		soft(spine+Vector3(0,0,z),Vector3(.015,pages+.006,.004),.001,BRASS,METAL)
	# A short piece of cotton tape marks the same chapter in each copy.
	var tag=Vector3(.036,.002+.48*pages,.135)
	box(tag,Vector3(.014,.001,.043),OXIDE,CLOTH,Basis(Vector3.UP,-.124))
	var face=Vector3(0,pages+.004,0)
	for side in [-1.,1.]:
		box(face+Vector3(.004+.081*side,.0004,0),Vector3(.0015,.0007,.224),BRASS,METAL)
		box(face+Vector3(.004,.0004,.111*side),Vector3(.163,.0007,.0015),BRASS,METAL)
	if tint!=BAKELITE:
		issue(face+Vector3(.004,.00065,0),Vector2(.159,.219),tint==OXIDE)
		return
	# The older black albums have a gilt stamp instead of a dust jacket.
	turn(face+Vector3(.039,0,-.038),[Vector2(.033,0),Vector2(.033,.001),Vector2(0,.001)],BRASS,METAL,28)
	for i in 5:
		var width=.122-.008*i
		var line=face+Vector3(.008+.004*cos(i+number),.001,.014+i*.009)
		box(line,Vector3(width,.0008,.002),IVORY)
	for profile in [[-.036,.043],[.014,.031],[.049,.068]]:
		var peak=face+Vector3(profile[0],.002,0)
		box(peak+Vector3(0,0,-profile[1]*.5),Vector3(.018,.0008,profile[1]),silk)
	for i in number+1:
		box(face+Vector3(.03+.009*i,.0008,.082),Vector3(.005,.001,.012),BRASS,METAL)

static func shelves(home: Node3D,visual: Node3D,layer: int):
	var stack=new()
	var pile=0.
	for spec in [["Book_02",1.24,MOSS],["Book_06",.37,OXIDE],["Book_07",1.13,BAKELITE],
			["Books_002",-.05,BAKELITE],["Books_003",.132,MOSS],["Books_005",1.75-PI,OXIDE],["Books_006",.487-PI,MOSS]]:
		var old=visual.get_node(spec[0])
		var bounds: AABB=home.global_transform.affine_inverse()*old.global_transform*old.mesh.get_aabb()
		var foot=bounds.get_center()
		foot.y=pile if spec[0]=="Books_003" else bounds.position.y
		var pages=bounds.size.y-.005
		pile=foot.y+pages+.005
		# Keep the west pair away from the adjacent television standard.
		if spec[0]=="Books_005": foot.z=1.216
		stack.pose=Transform3D(Basis(Vector3.UP,spec[1]),foot)
		stack.edition(spec[2],pages,spec[0].right(1).to_int()%3)
		old.hide()
	stack.mount(home,"RiverEditions",layer,10.)

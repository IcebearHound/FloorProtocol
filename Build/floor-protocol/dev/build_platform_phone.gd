extends SceneTree
## Model the station's desk set in metres; pack it once for both renderers.
const Parts=preload("res://scripts/campaign/residential_mesh.gd")
const FACE=Color("cfc3a1")
const PORCELAIN=Color("f1e6c9")
const BLACK=Color("141b1e")
const BAKELITE=Color("273236")
const OXIDE=Color("af4326")
var stand=Node3D.new()
var work=Parts.new()

func lettering(node: Node3D,at: Vector3,value: String,h: float,ink: Color):
	var l=Label3D.new()
	node.add_child(l)
	l.position=at
	l.rotation.x=-PI*.5
	l.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	l.font_size=52; l.pixel_size=h/52.; l.outline_size=0; l.text=value
	l.modulate=ink; l.double_sided=false

func build():
	stand.name="Exchange07"
	work.soft(Vector3(0,.013,0),Vector3(.289,.025,.33),.018,BLACK)
	work.soft(Vector3(0,.037,0),Vector3(.3,.041,.34),.019,FACE)
	work.soft(Vector3(0,.055,0),Vector3(.295,.014,.337),.016,BLACK)
	work.mount(stand,"Foot")
	var face=Node3D.new()
	stand.add_child(face); face.name="Keyboard"; face.position.y=.074; face.rotation.x=.135
	work=Parts.new()
	work.soft(Vector3.ZERO,Vector3(.3,.06,.341),.02,FACE,Parts.PAINT,Basis.IDENTITY,.01)
	work.soft(Vector3(-.084,.032,0),Vector3(.112,.009,.315),.019,Color("796e5b"))
	work.soft(Vector3(.058,.032,.048),Vector3(.151,.008,.208),.009,BAKELITE)
	for i in 12:
		var at=Vector3(.013+i%3*.045,.044,-.015+floorf(i/3.)*.043)
		work.soft(at,Vector3(.039,.017,.036),.006,OXIDE if i==11 else PORCELAIN)
		lettering(face,at+Vector3.UP*.009,"123456789*0#"[i],.021,PORCELAIN if i==11 else BLACK)
	work.soft(Vector3(.058,.033,-.119),Vector3(.151,.012,.062),.008,BLACK)
	work.soft(Vector3(.058,.04,-.119),Vector3(.14,.006,.05),.004,Color("253d36"),Parts.GLAZE)
	lettering(face,Vector3(.057,.044,-.119),"LINE    07",.026,Color("ecbc64"))
	for i in 3:
		var key=Vector3(.012+i*.046,.037,-.072)
		work.soft(key,Vector3(.039,.011,.017),.005,OXIDE if i==2 else BAKELITE)
	for i in 11:
		work.soft(Vector3(-.086,.039,(i-5)*.009),Vector3(.049,.005,.004),.002,BLACK)
	for end in [-1,1]:
		var at=Vector3(-.084,.05,.103*end)
		work.soft(at,Vector3(.107,.033,.084),.015,BLACK)
		work.soft(at+Vector3.UP*.02,Vector3(.099,.02,.076),.015,Color("3c4545"))
	work.mount(face,"Console")
	work=Parts.new()
	for end in [-1,1]:
		var at=Vector3(-.084,.094,.111*end)
		work.soft(at-Vector3.UP*.01,Vector3(.092,.027,.081),.024,BLACK,Parts.GLAZE)
		work.soft(at+Vector3.UP*.009,Vector3(.093,.045,.082),.024,BAKELITE,Parts.GLAZE,Basis.IDENTITY,.015)
		for i in 3: work.soft(at+Vector3(0,.031,end*(.006+.006*i)),Vector3(.047,.002,.003),.001,BLACK)
	work.soft(Vector3(-.084,.109,0),Vector3(.055,.039,.194),.022,BAKELITE,Parts.GLAZE,Basis.IDENTITY,.015)
	work.soft(Vector3(-.084,.129,0),Vector3(.034,.002,.055),.004,BLACK)
	lettering(face,Vector3(-.084,.131,0),"07",.016,FACE)
	work.mount(face,"Receiver")
	work=Parts.new()
	var cord=[Vector3(-.084,.086,.132),Vector3(-.086,.079,.167),Vector3(-.114,.058,.192),Vector3(-.169,.035,.19),Vector3(-.185,.018,.159)]
	for i in 193:
		var a=TAU*i/8.
		cord.append(Vector3(-.193+.01*cos(a)-.012*sin(i*PI/192.),.015+.01*sin(a),.144-.0014*i))
	cord.append_array([Vector3(-.18,.019,-.136),Vector3(-.157,.03,-.143),Vector3(-.14,.032,-.143)])
	work.tube(cord,.0036,BLACK,Parts.GLAZE)
	work.mount(stand,"Coil")

func _initialize():
	build()
	for item in stand.find_children("*","",true,false): item.owner=stand
	var scene=PackedScene.new()
	var err=scene.pack(stand)
	if err==OK: err=ResourceSaver.save(scene,"res://assets/five-day/authored/platform_phone.scn",ResourceSaver.FLAG_COMPRESS)
	stand.free()
	print("Baked station telephone ",error_string(err))
	quit(err)
